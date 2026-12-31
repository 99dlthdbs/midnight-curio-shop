-- Executes the legacy server selected by three-day.project.json with an in-memory per-key store.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Rules = require("../src/shared/CurioRules")
local Envelope = require("../src/server/CurioProgressEnvelope")
local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {} for k, x in pairs(v) do out[k] = copy(x) end return out
end
local data, mode, clock = {}, "normal", 0
local store = {}
function store:GetAsync(key) return copy(data[key]) end
function store:UpdateAsync(key, callback)
    if mode == "fail" then error("failure before write") end
    local result = callback(copy(data[key]))
    if result ~= nil then data[key] = copy(result) end
    if mode == "uncertain" then error("response lost") end
    return copy(data[key])
end
local function server(path, old)
    local added, removed, remote
    local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function(_, fn) removed = fn end}, GetPlayers = function() return {} end}
    local part = {Position = setmetatable({}, {__sub = function() return {Magnitude = 0} end}), IsA = function(_, kind) return kind == "BasePart" end}
    local services = {Players = players, DataStoreService = {GetDataStore = function() return store end}, RunService = {IsStudio = function() return false end}, ReplicatedStorage = {WaitForChild = function(_, name) return name end}, HttpService = {GenerateGUID = function() return "token" end}}
    local env = {game = {GetService = function(_, name) return services[name] end}, workspace = {FindFirstChild = function() return {FindFirstChild = function() return part end} end}, Instance = {new = function(kind) if kind == "RemoteEvent" then return {OnServerEvent = {Connect = function() end}, FireClient = function() end} end remote = {} return remote end}, require = function(name) return name == "CurioProgressEnvelope" and Envelope or Rules end, os = {clock = function() return clock end}, task = {spawn = function(fn, ...) fn(...) end}}
    luau.load(fs.readFile(path), {environment = env})()
    local function player(id) return {UserId = id, Character = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return {Health = 100} end}} end
    return {join = function(id) local p = player(id) added(p) return p end, leave = function(p) removed(p) end, call = function(p, action, value, version) clock += 3 return remote.OnServerInvoke(p, action, value, version) end}
end
local app = server("src/server/CurioThreeDayServer.server.luau")
local a, b = app.join(1), app.join(2)
local version = 0
local function step(action, value)
    local r = app.call(a, action, value, version)
    assert(r.ok, r.message)
    version = r.state.version
    return r
end
assert(app.call(b, "get").trial.customers == 0)
for n = 1, 9 do
    step("start")
    local closed = step("decline")
    assert(closed.trial.customers == ((n - 1) % 3) + 1 and closed.trial.day == math.floor((n - 1) / 3) + 1)
    assert(closed.trial.status == (n == 9 and "complete" or "active"))
    assert(not app.call(a, "decline", nil, version - 1).ok)
    app.leave(a) a = app.join(1)
    local restored = app.call(a, "get")
    assert(restored.state.version == version and restored.trial.customers == closed.trial.customers and restored.trial.status == closed.trial.status)
    assert(app.call(b, "get").trial.customers == 0)
    if n < 9 then step("next") end
end
assert(not app.call(a, "next", nil, version).ok)
app.leave(a)
data.player_1.futureEnvelope = {note = "keep"}
data.player_1.progress.futureProgress = {note = "keep"}
data.player_1.trade.futureTrade = {note = "keep"}
a = app.join(1)
local previousMoney = app.call(a, "get").state.money
mode = "uncertain"
assert(not app.call(a, "restart", nil, version).ok)
assert(not app.call(a, "get").ok)
mode = "normal" app.leave(a) a = app.join(1)
local restarted = app.call(a, "get")
assert(restarted.trial.status == "active" and restarted.trial.day == 1 and restarted.trial.customers == 0)
assert(restarted.state.phase == "waiting" and restarted.state.money == previousMoney and restarted.state.version == version + 1)
assert(not app.call(a, "restart", nil, version).ok)
assert(data.player_1.futureEnvelope.note == "keep" and data.player_1.progress.futureProgress.note == "keep" and data.player_1.trade.futureTrade.note == "keep")
app.leave(a) app.leave(b)
-- Legacy already-owned night/sell transactions finish before the new counter begins.
for _, phase in {"night", "sell"} do
  for _, item in {"musicBox", "pocketWatch"} do
   for _, outcome in {"display", "sell"} do
    local legacy = Rules.newState()
    legacy.itemId = item
    legacy.displayed = nil legacy.unknown = {keep = "yes"}
    assert(Rules.apply(legacy, "negotiate"))
    assert(Rules.apply(legacy, "offer", 350))
    if phase == "sell" then assert(Rules.apply(legacy, "observe")); assert(Rules.apply(legacy, "store")) end
    data.player_3 = legacy
    local p = app.join(3)
    local current = app.call(p, "get")
    assert(current.trial.status == "legacy" and current.state.money == 650)
    local v = current.state.version
    if phase == "night" then
        assert(app.call(p, "observe", nil, v).ok) v += 1
        assert(app.call(p, "store", nil, v).ok) v += 1
    end
    local done = app.call(p, outcome, outcome == "sell" and "collector" or nil, v) v += 1
    assert(done.ok and done.trial.status == "legacy" and done.state.displayed == nil and done.state.money == (outcome == "sell" and 1150 or 650))
    app.leave(p) p = app.join(3)
    assert(app.call(p, "get").trial.status == "legacy")
    local nextTrade = app.call(p, "next", nil, v)
    assert(nextTrade.ok and nextTrade.trial.day == 1 and nextTrade.trial.customers == 0 and nextTrade.state.unknown.keep == "yes")
    assert(not app.call(p, "next", nil, v).ok)
    app.leave(p)
   end
  end
end
-- Whole-snapshot conflict and rollback compatibility are fail-closed in these doubles.
data.player_4 = nil
local x = app.join(4)
assert(app.call(x, "start", nil, 0).ok)
local old = server("src/server/CurioServer.server.luau", true)
local oldPlayer = old.join(4)
assert(not old.call(oldPlayer, "get").ok)
old.leave(oldPlayer)
local y = app.join(4)
assert(app.call(x, "decline", nil, 1).ok)
assert(not app.call(y, "decline", nil, 1).ok)
assert(not app.call(y, "get").ok)
app.leave(x) app.leave(y)
-- Failure before write and ambiguous close preserve the last confirmed result.
data.player_5 = nil
local z = app.join(5)
assert(app.call(z, "start", nil, 0).ok)
mode = "fail"
assert(not app.call(z, "decline", nil, 1).ok)
mode = "normal" app.leave(z) z = app.join(5)
local before = app.call(z, "get")
assert(before.state.phase == "inspect" and before.state.version == 1 and before.trial.customers == 0)
mode = "uncertain"
assert(not app.call(z, "decline", nil, 1).ok)
mode = "normal" app.leave(z) z = app.join(5)
local after = app.call(z, "get")
assert(after.state.phase == "closed" and after.state.version == 2 and after.trial.customers == 1)
assert(not app.call(z, "decline", nil, 1).ok)
app.leave(z)
-- Both versions load a raw old record: a new write fences this checked old server.
data.player_6 = Rules.newState()
local legacyFirst = old.join(6)
local currentFirst = app.join(6)
assert(app.call(currentFirst, "negotiate", nil, 0).ok)
assert(not old.call(legacyFirst, "negotiate", nil, 0).ok)
old.leave(legacyFirst) app.leave(currentFirst)
-- Old-first writes remain possible before conversion; the newer session detects a conflict.
data.player_7 = Rules.newState()
legacyFirst = old.join(7) currentFirst = app.join(7)
assert(old.call(legacyFirst, "negotiate", nil, 0).ok)
assert(not app.call(currentFirst, "negotiate", nil, 0).ok)
old.leave(legacyFirst) app.leave(currentFirst)
print("CurioThreeDayServer: persistence, legacy, replay and restart passed in memory")
