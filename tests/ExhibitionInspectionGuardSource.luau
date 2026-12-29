local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local rules = require("../src/shared/CurioRules")
local envelope = fs.isFile("src/server/CurioProgressEnvelope.luau") and require("../src/server/CurioProgressEnvelope") or nil
local recovery = fs.isFile("src/server/CurioRecoveryProgress.luau") and require("../src/server/CurioRecoveryProgress") or nil
local source = fs.readFile(process.args[1])
local function boot(studio)
    local added, remote, handler, messages = nil, nil, nil, {}
    local players = {PlayerAdded = {Connect = function(_, fn) added = fn end}, PlayerRemoving = {Connect = function() end}, GetPlayers = function() return {} end}
    local services = {Players=players, RunService={IsStudio=function() return studio end}, ReplicatedStorage={WaitForChild=function(_, name) return name end}, HttpService={GenerateGUID=function() return "token" end}}
    local env = {game={GetService=function(_, name) assert(services[name], "unexpected service " .. name) return services[name] end}, workspace={}, require=function(name) return name == "CurioProgressEnvelope" and envelope or (name == "CurioRecoveryProgress" and recovery or rules) end, os={clock=function() return 100 end}, task={spawn=function(fn, ...) fn(...) end}, Instance={new=function(kind)
        if kind == "RemoteFunction" then remote = {} return remote end
        return {OnServerEvent={Connect=function(_, fn) handler=fn end}, FireClient=function(_, p, items, own) messages[p]={items=items,own=own} end}
    end}}
    luau.load(source, {environment=env})()
    if not studio then assert(not remote and not handler) return end
    local a,b={UserId=1,DisplayName="A"},{UserId=2,DisplayName="B"}
    added(a) added(b)
    local x,y=remote.OnServerInvoke(a,"get"),remote.OnServerInvoke(b,"get")
    assert(x.ok and y.ok and x.state.phase=="inspect" and y.state.phase=="inspect")
    assert(x.state.itemId=="musicBox" and y.state.itemId=="pocketWatch" and x.state.money==650 and x.state.displayed==1)
    handler(a,"show",0) assert(#messages[b].items==0 and not messages[a].own)
end
boot(false) boot(true)
print("Inspection guard: non-Studio stopped, two synthetic items and private state passed")
