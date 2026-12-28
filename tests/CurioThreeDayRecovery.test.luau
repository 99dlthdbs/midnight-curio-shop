-- Shared in-memory single-key store; active and independent recovery servers.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ActiveRules = require("../src/shared/CurioRules")
local ActiveEnvelope = require("../src/server/CurioProgressEnvelope")
local RecoveryProgress = require("../src/server/CurioRecoveryProgress")
local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {} for k, x in pairs(v) do out[k] = copy(x) end return out
end
local saved, mode, now = nil, "normal", 0
local store = {GetAsync = function() return copy(saved) end}
function store:UpdateAsync(_, callback)
    if mode == "before" then error("before commit") end
    local nextValue = callback(copy(saved))
    if mode == "retry-conflict" then
        saved.future.nested.keep = 3
        nextValue = callback(copy(saved))
    elseif mode == "retry-same" then
        nextValue = callback(copy(saved))
    end
    if nextValue ~= nil then saved = copy(nextValue) end
    if mode == "after" then error("response lost") end
    return copy(saved)
end
local function makeServer(path, rules, envelope)
    local added, removed, remote
    local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function(_, fn) removed = fn end}, GetPlayers = function() return {} end}
    local part = {Position = setmetatable({}, {__sub = function() return {Magnitude = 0} end}), IsA = function(_, name) return name == "BasePart" end}
    local services = {Players = players, DataStoreService = {GetDataStore = function() return store end}, RunService = {IsStudio = function() return false end}, ReplicatedStorage = {WaitForChild = function(_, name) return name end}, HttpService = {GenerateGUID = function() return "token" end}}
    local env = {game = {GetService = function(_, name) return services[name] end}, workspace = {FindFirstChild = function() return {FindFirstChild = function() return part end} end}, Instance = {new = function() remote = {} return remote end}, require = function(name) return name == "CurioRecoveryProgress" and RecoveryProgress or (name == "CurioProgressEnvelope" and envelope or rules) end, os = {clock = function() return now end}, task = {spawn = function(fn, ...) fn(...) end}}
    luau.load(fs.readFile(path), {environment = env})()
    local p = {UserId = 1, Character = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return {Health = 100} end}}
    return {join = function() added(p) end, leave = function() removed(p) end, call = function(action, value, version) now += 3 return remote.OnServerInvoke(p, action, value, version) end}
end
local active = makeServer("src/server/CurioThreeDayServer.server.luau", ActiveRules, ActiveEnvelope)
local recovery = makeServer("src/server/CurioRecoveryServer.server.luau", ActiveRules, ActiveEnvelope)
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
-- Recovery starts from both already-owned legacy phases and both outcomes.
for _, phase in {"night", "sell"} do
    for _, item in {"musicBox", "pocketWatch"} do
        for _, outcome in {"sell", "display"} do
            local legacy = ActiveRules.newState()
            legacy.itemId, legacy.displayed = item, nil
            legacy.unknown = {nested = {value = "keep"}}
            assert(ActiveRules.apply(legacy, "negotiate"))
            assert(ActiveRules.apply(legacy, "offer", 350))
            if phase == "sell" then assert(ActiveRules.apply(legacy, "observe")); assert(ActiveRules.apply(legacy, "store")) end
            saved = legacy
            recovery.join()
            local r = recovery.call("get")
            assert(r.ok and r.trial.status == "legacy" and r.state.phase == phase)
            local v = r.state.version
            if phase == "night" then
                assert(recovery.call("observe", nil, v).ok) v += 1
                assert(recovery.call("store", nil, v).ok) v += 1
            end
            local closed = recovery.call(outcome, outcome == "sell" and "general" or nil, v) v += 1
            assert(closed.ok and closed.trial.status == "legacy" and closed.state.money == (outcome == "sell" and 1000 or 650))
            recovery.leave() active.join()
            local read = active.call("get")
            assert(read.state.displayed == nil and read.state.unknown.nested.value == "keep")
            local advanced = active.call("next", nil, v)
            assert(advanced.ok and advanced.trial.status == "active" and advanced.trial.customers == 0)
            active.leave()
        end
    end
end
-- Same-version changes to unknown nested fields must conflict rather than overwrite.
saved = ActiveEnvelope.encode(ActiveRules.newState(true), ActiveEnvelope.fresh(), ActiveRules)
saved.future = {nested = {keep = 1}}
recovery.join()
saved.future.nested.keep = 2
assert(not recovery.call("start", nil, 0).ok and not recovery.call("get").ok)
assert(saved.future.nested.keep == 2)
recovery.leave()
-- A callback retry must re-evaluate the latest nested snapshot, never overwrite a competitor.
saved = ActiveEnvelope.encode(ActiveRules.newState(true), ActiveEnvelope.fresh(), ActiveRules)
saved.future = {nested = {keep = 1}}
recovery.join()
mode = "retry-conflict"
assert(not recovery.call("start", nil, 0).ok and saved.future.nested.keep == 3 and saved.trade.version == 0)
mode = "normal" recovery.leave()
saved = ActiveEnvelope.encode(ActiveRules.newState(true), ActiveEnvelope.fresh(), ActiveRules)
recovery.join() mode = "retry-same"
assert(recovery.call("start", nil, 0).ok and saved.trade.version == 1)
mode = "normal" recovery.leave()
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
print("CurioThreeDayRecovery: independent recovery candidate, conflicts and uncertain writes passed in memory")
