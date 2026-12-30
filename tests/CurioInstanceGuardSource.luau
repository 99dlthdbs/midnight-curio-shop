local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local baseRules = require("../src/shared/CurioRules")
local rules = luau.load(fs.readFile("src/server/CurioPendingRules.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end},require=function() return baseRules end}})()
local base = require("../src/server/CurioProgressEnvelope")
local recovery = require("../src/server/CurioRecoveryProgress")
local persistent = luau.load(fs.readFile("src/server/CurioPersistentEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end},require=function() return base end}})()
local instance = luau.load(fs.readFile("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end},require=function() return persistent end}})()
local PendingActions = require("../src/server/CurioPendingActions")
local pendingCodec = luau.load(fs.readFile("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "instance" end} end},require=function() return instance end}})()
local carryCodec = luau.load(fs.readFile("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "pending" end} end},require=function() return pendingCodec end}})()
local earlyCodec = luau.load(fs.readFile("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "carry" end} end},require=function() return carryCodec end}})()
local retainedCodec = luau.load(fs.readFile("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "early" end} end},require=function() return earlyCodec end}})()
local storyCodec = luau.load(fs.readFile("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "retained" end} end},require=function() return retainedCodec end}})()
local losslessCodec = luau.load(fs.readFile("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "story" end} end},require=function() return storyCodec end}})()
local deletionCodec = luau.load(fs.readFile("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "lossless" end} end},require=function() return losslessCodec end}})()
local issuedCodec = luau.load(fs.readFile("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "deletion" end} end},require=function() return deletionCodec end}})()
local source = fs.readFile(process.args[1])
local function boot(studio)
 local added, removed, remote, handler, messages = nil, nil, nil, nil, {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function(_, f) removed=f end},GetPlayers=function() return {} end}
 local services={Players=players,RunService={IsStudio=function() return studio end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() return "token" end}}
 local env={game={GetService=function(_, n) assert(services[n],"unexpected service "..n) return services[n] end},workspace={},require=function(n) return n=="CurioIssuedEnvelope" and issuedCodec or n=="CurioDeletionEnvelope" and deletionCodec or n=="CurioLosslessEnvelope" and losslessCodec or n=="CurioStoryEnvelope" and storyCodec or n=="CurioRetainedEnvelope" and retainedCodec or n=="CurioEarlyCloseEnvelope" and earlyCodec or n=="CurioCarryEnvelope" and carryCodec or (n=="CurioPendingEnvelope" and pendingCodec) or (n=="CurioPendingActions" and PendingActions) or (n=="CurioInstanceEnvelope" and instance) or (n=="CurioPersistentEnvelope" and persistent or (n=="CurioProgressEnvelope" and base or (n=="CurioRecoveryProgress" and recovery or rules))) end,os={clock=function() return 100 end},task={spawn=function(f,...) f(...) end},Instance={new=function(k)
  if k=="RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_,f) handler=f end},FireClient=function(_,p,items,own,unknown) messages[p]={items=items,own=own,unknown=unknown} end}
 end}}
 luau.load(source,{environment=env})()
 if not studio then assert(not remote and not handler) return end
 local a,b={UserId=1,DisplayName="A"},{UserId=2,DisplayName="B"}
 added(a) added(b)
 local x,y=remote.OnServerInvoke(a,"get"),remote.OnServerInvoke(b,"get")
 assert(x.ok and y.ok and x.state.itemId=="musicBox" and y.state.itemId=="pocketWatch")
 assert(x.state.phase==(process.args[2]=="context" and "waiting" or ((process.args[2]=="inspection" or process.args[2]=="prefound") and "inspect" or "closed")))
 if process.args[2]=="context" or process.args[2]=="prefound" then assert(x.trial.day==tonumber(process.args[3]) and y.trial.day==tonumber(process.args[3])) end
 handler(a,"show",0) assert(#messages[b].items==2 and messages[b].items[1].item=="musicBox" and messages[b].items[1].quantity==2 and messages[b].items[2].ordinal==2)
 assert(messages[b].unknown == (process.args[4] ~= "known"), "synthetic history flag must match fixture")
 handler(b,"show",0) assert(#messages[a].items==2 and messages[a].items[1].item=="pocketWatch")
 handler(a,"hide") assert(#messages[b].items==0 and #messages[a].items==2)
 if process.args[2]=="prefound" then
  local clue=tonumber(process.args[3])==2 and "mark" or "repair"
  assert(x.state.discovered[clue] and x.trial.request.token=="fixture-1" and not x.trial.request.done)
  local confirmed=remote.OnServerInvoke(a,"reconfirmRequest",{clue=clue,token=x.trial.request.token},x.state.version)
  assert(confirmed.ok and confirmed.trial.request.done and confirmed.state.money==x.state.money)
  local other=remote.OnServerInvoke(b,"get") assert(not other.trial.request.done and other.trial.request.token=="fixture-2")
 end
 if process.args[2]=="display" then
  handler(a,"show",0) assert(remote.OnServerInvoke(a,"next",nil,0).ok and #messages[b].items==0)
  handler(a,"show",1) assert(#messages[b].items==2) -- persisted items, new consent
 end
 removed(b) assert(#messages[a].items==0)
end
boot(false) boot(true)
print("Persistent guard: non-Studio stopped, synthetic records and consent passed")
