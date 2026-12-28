-- Shared in-memory single-key store; candidate files are fixed at 8dbb720.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ActiveRules = require("../src/shared/CurioRules")
local ActiveEnvelope = require("../src/server/CurioProgressEnvelope")
local RecoveryRules = require("./fixtures/ThreeDayRecoveryRules")
local RecoveryEnvelope = require("./fixtures/ThreeDayRecoveryEnvelope")
assert(fs.readFile("src/server/CurioThreeDayServer.server.luau") == fs.readFile("tests/fixtures/ThreeDayRecoveryServer.luau"))
assert(fs.readFile("src/server/CurioProgressEnvelope.luau") == fs.readFile("tests/fixtures/ThreeDayRecoveryEnvelope.luau"))
assert(fs.readFile("src/shared/CurioRules.luau") == fs.readFile("tests/fixtures/ThreeDayRecoveryRules.luau"))
local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {} for k, x in pairs(v) do out[k] = copy(x) end return out
end
local saved, mode, now = nil, "normal", 0
local store = {GetAsync = function() return copy(saved) end}
function store:UpdateAsync(_, callback)
    if mode == "before" then error("before commit") end
    local nextValue = callback(copy(saved))
    if nextValue ~= nil then saved = copy(nextValue) end
    if mode == "after" then error("response lost") end
    return copy(saved)
end
local function makeServer(path, rules, envelope)
    local added, removed, remote
    local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function(_, fn) removed = fn end}, GetPlayers = function() return {} end}
    local part = {Position = setmetatable({}, {__sub = function() return {Magnitude = 0} end}), IsA = function(_, name) return name == "BasePart" end}
    local services = {Players = players, DataStoreService = {GetDataStore = function() return store end}, RunService = {IsStudio = function() return false end}, ReplicatedStorage = {WaitForChild = function(_, name) return name end}, HttpService = {GenerateGUID = function() return "token" end}}
    local env = {game = {GetService = function(_, name) return services[name] end}, workspace = {FindFirstChild = function() return {FindFirstChild = function() return part end} end}, Instance = {new = function() remote = {} return remote end}, require = function(name) return name == "CurioProgressEnvelope" and envelope or rules end, os = {clock = function() return now end}, task = {spawn = function(fn, ...) fn(...) end}}
    luau.load(fs.readFile(path), {environment = env})()
    local p = {UserId = 1, Character = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return {Health = 100} end}}
    return {join = function() added(p) end, leave = function() removed(p) end, call = function(action, value, version) now += 3 return remote.OnServerInvoke(p, action, value, version) end}
end
local active = makeServer("src/server/CurioThreeDayServer.server.luau", ActiveRules, ActiveEnvelope)
local recovery = makeServer("tests/fixtures/ThreeDayRecoveryServer.luau", RecoveryRules, RecoveryEnvelope)
local wrong = makeServer("src/server/CurioServer.server.luau", ActiveRules, ActiveEnvelope)
-- Each item starts with an untagged legacy trade; no historical count is inferred.
for _, item in {"musicBox", "pocketWatch"} do
    saved = ActiveRules.newState()
    saved.itemId, saved.displayed = item, nil
    saved.unknown = {nested = "keep"}
    active.join()
    assert(active.call("negotiate", nil, 0).ok)
    local purchase = active.call("offer", 350, 1)
    assert(purchase.ok and purchase.state.money == 650 and purchase.trial.status == "legacy")
    active.leave()
    recovery.join()
    local loaded = recovery.call("get")
    assert(loaded.ok and loaded.state.itemId == item and loaded.state.phase == "night" and loaded.state.money == 650 and loaded.state.displayed == nil)
    assert(recovery.call("observe", nil, 2).ok)
    assert(recovery.call("store", nil, 3).ok)
    mode = "after"
    assert(not recovery.call("sell", "collector", 4).ok)
    assert(not recovery.call("get").ok)
    mode = "normal" recovery.leave()
    active.join()
    local after = active.call("get")
    assert(after.state.phase == "closed" and after.state.money == 1150 and after.state.version == 5 and after.state.unknown.nested == "keep")
    assert(not active.call("sell", "collector", 4).ok)
    local nextTrade = active.call("next", nil, 5)
    assert(nextTrade.ok and nextTrade.trial.status == "active" and nextTrade.trial.day == 1 and nextTrade.trial.customers == 0)
    active.leave()
    recovery.join()
    local resumed = recovery.call("get")
    assert(resumed.ok and resumed.state.money == 1150 and resumed.state.displayed == nil and resumed.trial.day == 1)
    recovery.leave()
end
-- An active and recovery session race from the same full snapshot.
saved = nil active.join() recovery.join()
assert(active.call("start", nil, 0).ok)
assert(not recovery.call("start", nil, 0).ok and not recovery.call("get").ok)
active.leave() recovery.leave()
recovery.join()
mode = "before"
assert(not recovery.call("decline", nil, 1).ok)
mode = "normal" recovery.leave() active.join()
assert(active.call("get").state.phase == "inspect")
local finished = active.call("decline", nil, 1)
assert(finished.ok and finished.trial.customers == 1 and finished.state.version == 2)
assert(not active.call("decline", nil, 1).ok)
active.leave()
wrong.join() assert(not wrong.call("get").ok) wrong.leave()
recovery.join() assert(recovery.call("get").trial.customers == 1) recovery.leave()
-- Full result and restart remain compatible when control alternates per customer.
saved = nil
local version = 0
for customer = 1, 9 do
    local current = customer % 2 == 1 and active or recovery
    current.join()
    assert(current.call("start", nil, version).ok) version += 1
    local closed = current.call("decline", nil, version) version += 1
    assert(closed.ok and closed.trial.customers == (customer - 1) % 3 + 1)
    assert(closed.trial.status == (customer == 9 and "complete" or "active"))
    if customer < 9 then assert(current.call("next", nil, version).ok) version += 1 end
    current.leave()
end
recovery.join()
mode = "after"
assert(not recovery.call("restart", nil, version).ok)
mode = "normal" recovery.leave() active.join()
local restarted = active.call("get")
assert(restarted.trial.status == "active" and restarted.trial.day == 1 and restarted.trial.customers == 0 and restarted.state.version == version + 1)
assert(not active.call("restart", nil, version).ok)
active.leave()
-- Wrong build can write a raw record first; a later read cannot prove provenance.
saved = ActiveRules.newState()
wrong.join() active.join()
assert(wrong.call("negotiate", nil, 0).ok)
assert(not active.call("negotiate", nil, 0).ok)
wrong.leave() active.leave() active.join()
local oldFirst = active.call("get")
assert(oldFirst.ok and oldFirst.state.phase == "negotiate" and oldFirst.trial.status == "legacy")
active.leave()
-- Unknown or damaged envelope cannot be silently treated as a legacy record.
saved = ActiveEnvelope.encode(ActiveRules.newState(), ActiveEnvelope.fresh(), ActiveRules)

saved.progress.status = "future-format"
recovery.join() assert(not recovery.call("get").ok) recovery.leave()
print("CurioThreeDayRecovery: pinned compatible candidate, conflicts and uncertain writes passed in memory")
