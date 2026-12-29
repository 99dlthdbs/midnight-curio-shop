-- Guarded sources are generated in a disposable directory, not production scripts.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Rules = require("../src/shared/CurioRules")
local Envelope = require("../src/server/CurioProgressEnvelope")
local RecoveryProgress = require("../src/server/CurioRecoveryProgress")
local serverSource = fs.readFile(assert(process.args[1]))
local clientSource = fs.readFile(assert(process.args[2]))
local scenario = assert(process.args[3])
local displayed = process.args[4] or "zero"
for _, source in {serverSource, clientSource} do
    local calls = {}
    local env = {game = {GetService = function(_, name)
        table.insert(calls, name)
        assert(name == "RunService", "non-Studio accessed service " .. name)
        return {IsStudio = function() return false end}
    end}}
    luau.load(source, {environment = env})()
    assert(#calls == 1 and calls[1] == "RunService", "script did not stop before other services")
end
assert(not serverSource:find("DataStoreService", 1, true) and not serverSource:find("GetAsync", 1, true) and not serverSource:find("UpdateAsync", 1, true))
local added, remote, servicesUsed, now = nil, nil, {}, 0
local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function() end}, GetPlayers = function() return {} end}
local services = {RunService = {IsStudio = function() return true end}, Players = players,
    HttpService = {GenerateGUID = function() return "synthetic" end}, ReplicatedStorage = {WaitForChild = function(_, name) return name end}}
local env = {game = {GetService = function(_, name) table.insert(servicesUsed, name); assert(services[name], "unexpected service " .. name); return services[name] end},
    Instance = {new = function(kind) if kind == "RemoteEvent" then return {OnServerEvent = {Connect = function() end}, FireClient = function() end} end remote = {} return remote end}, require = function(name) return name == "CurioProgressEnvelope" and Envelope or (name == "CurioRecoveryProgress" and RecoveryProgress or Rules) end,
    os = {clock = function() now += 3 return now end}, task = {spawn = function(fn, ...) fn(...) end}}
luau.load(serverSource, {environment = env})()
local p = {UserId = 123}
added(p)
local result = remote.OnServerInvoke(p, "get")
local complete = scenario:find("result-", 1, true) ~= nil
assert(result.ok and result.state.phase == (complete and "closed" or "inspect") and result.state.itemId == (scenario:find("watch", 1, true) and "pocketWatch" or "musicBox"))
if displayed == "unknown" then
    assert(result.state.displayed == nil)
else
    assert(result.state.displayed == (displayed == "one" and 1 or (displayed == "max" and 1000000000 or 0)))
end
if complete then
    assert(result.trial.status == "complete" and result.state.money == 0)
    local restarted = remote.OnServerInvoke(p, "restart", nil, result.state.version)
    assert(restarted.ok and restarted.state.money == 0 and restarted.state.displayed == result.state.displayed and restarted.trial.day == 1)
else
    assert(result.trial.sales == (scenario:find("unknown", 1, true) and "unknown" or 2))
    assert(not remote.OnServerInvoke(p, "negotiate", nil, result.state.version).ok)
    assert(remote.OnServerInvoke(p, "decline", nil, result.state.version).ok)
end
for _, name in servicesUsed do assert(name ~= "DataStoreService") end
print("CurioStudioGuard: non-Studio stopped, DataStore unavailable, synthetic scenario valid")
