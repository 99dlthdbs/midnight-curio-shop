local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local rules = require("../src/shared/CurioRules")
local envelope = require("../src/server/CurioProgressEnvelope")
local recovery = require("../src/server/CurioRecoveryProgress")
local source = fs.readFile(process.args[1])
local function boot(studio)
    local added, removed, remote, event, handler, messages = nil, nil, nil, nil, nil, {}
    local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function(_, fn) removed = fn end}, GetPlayers = function() return {} end}
    local services = {Players = players, RunService = {IsStudio = function() return studio end}, ReplicatedStorage = {WaitForChild = function(_, name) return name end}, HttpService = {GenerateGUID = function() return "token" end}}
    local env = {game = {GetService = function(_, name) assert(services[name], "unexpected service " .. name) return services[name] end}, workspace = {}, require = function(name) return name == "CurioProgressEnvelope" and envelope or (name == "CurioRecoveryProgress" and recovery or rules) end, os = {clock = function() return 100 end}, task = {spawn = function(fn, ...) fn(...) end}, Instance = {new = function(kind)
        if kind == "RemoteFunction" then remote = {} return remote end
        event = {OnServerEvent = {Connect = function(_, fn) handler = fn end}, FireClient = function(_, p, items, own) messages[p] = {items = items, own = own} end} return event
    end}}
    luau.load(source, {environment = env})()
    if not studio then assert(remote == nil and handler == nil) return end
    local a, b = {UserId = 1, DisplayName = "A"}, {UserId = 2, DisplayName = "B"}
    added(a) added(b)
    local x, y = remote.OnServerInvoke(a, "get"), remote.OnServerInvoke(b, "get")
    assert(x.state.itemId == "musicBox" and y.state.itemId == "pocketWatch")
    handler(a, "show", 0) assert(#messages[b].items == 1 and messages[b].items[1].item == "musicBox")
    handler(b, "show", 0) assert(#messages[a].items == 1 and messages[a].items[1].item == "pocketWatch")
    handler(a, "hide") assert(#messages[b].items == 0)
    handler(a, "show", 0) assert(#messages[b].items == 1)
    assert(remote.OnServerInvoke(a, "next", nil, 0).ok and #messages[b].items == 0)
    removed(b) assert(#messages[a].items == 0)
end
boot(false) boot(true)
print("Exhibition guard stopped outside Studio and two synthetic players passed")
