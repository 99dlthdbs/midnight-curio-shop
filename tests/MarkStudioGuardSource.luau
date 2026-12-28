-- Guarded sources are generated in a disposable directory, not production scripts.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Rules = require("../src/shared/CurioRules")
local serverSource = fs.readFile(assert(process.args[1]))
local clientSource = fs.readFile(assert(process.args[2]))
local scenario = assert(process.args[3])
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
    Instance = {new = function(kind) if kind == "RemoteEvent" then return {OnServerEvent = {Connect = function() end}, FireClient = function() end} end remote = {} return remote end}, require = function() return Rules end,
    os = {clock = function() now += 3 return now end}, task = {spawn = function(fn, ...) fn(...) end}}
luau.load(serverSource, {environment = env})()
local p = {UserId = 123}
added(p)
local result = remote.OnServerInvoke(p, "get")
assert(result.ok and result.state.phase == "inspect" and result.state.itemId == (scenario:find("watch", 1, true) and "pocketWatch" or "musicBox"))
local answer = scenario == "watch" and "star" or "dot-diamond-dot"
local found = remote.OnServerInvoke(p, "answer", {clue = "mark", answer = answer}, result.state.version)
assert(found.ok and found.state.discovered.mark)
local disclosed = remote.OnServerInvoke(p, "disclose", "mark", found.state.version)
assert(disclosed.ok and disclosed.state.disclosed.mark)
assert(remote.OnServerInvoke(p, "negotiate", nil, disclosed.state.version).ok)
for _, name in servicesUsed do assert(name ~= "DataStoreService") end
print("CurioStudioGuard: non-Studio stopped, DataStore unavailable, synthetic scenario valid")
