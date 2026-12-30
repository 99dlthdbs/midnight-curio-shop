-- Synthetic server source only; no Studio or DataStore access.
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
local source, phase = fs.readFile(process.args[1]), process.args[2]
assert(not source:find("DataStoreService", 1, true) and not source:find("GetAsync", 1, true) and not source:find("UpdateAsync", 1, true))
local function boot(studio)
 local added, remote, handler, now = nil, nil, nil, 0
 local messages = {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function() end},GetPlayers=function() return {} end}
 local services={Players=players,RunService={IsStudio=function() return studio end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() return "token" end}}
 local env={game={GetService=function(_, n) assert(services[n], "unexpected service "..n) return services[n] end},workspace={},require=function(n) return n=="CurioIssuedEnvelope" and issuedCodec or n=="CurioDeletionEnvelope" and deletionCodec or n=="CurioLosslessEnvelope" and losslessCodec or n=="CurioStoryEnvelope" and storyCodec or n=="CurioRetainedEnvelope" and retainedCodec or n=="CurioEarlyCloseEnvelope" and earlyCodec or n=="CurioCarryEnvelope" and carryCodec or (n=="CurioPendingEnvelope" and pendingCodec) or (n=="CurioPendingActions" and PendingActions) or (n=="CurioInstanceEnvelope" and instance) or (n=="CurioPersistentEnvelope" and persistent or (n=="CurioProgressEnvelope" and base or (n=="CurioRecoveryProgress" and recovery or rules))) end,os={clock=function() now+=3 return now end},task={spawn=function(f,...) f(...) end},Instance={new=function(k)
  if k=="RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_,f) handler=f end},FireClient=function(_,p,items,own,unknown,mine) messages[p]={mine=mine} end}
 end}}
 luau.load(source,{environment=env})()
 if not studio then assert(not remote and not handler) return end
 local playersList={{UserId=1,DisplayName="A"},{UserId=2,DisplayName="B"}}
 local day=tonumber(process.args[3])
 local customers=tonumber(process.args[4])
 for _,p in playersList do
  added(p)
  local state=remote.OnServerInvoke(p,"get")
  assert(state.ok and state.canCarry and state.state.phase==phase and state.state.owned and state.trial.sales==2 and #state.pending==40)
  assert(state.state.itemId==(p.UserId==1 and "musicBox" or "pocketWatch"))
  assert(not remote.OnServerInvoke(p,"compactLossless","confirm",state.state.version).ok, "Studio fixture must not claim persisted compaction")
  assert(not remote.OnServerInvoke(p,"carryDay",nil,state.state.version).ok)
  local carried=remote.OnServerInvoke(p,"carryDay","confirm-close",state.state.version)
  assert(carried.ok and carried.state.owned and carried.state.money==650 and carried.state.phase==phase and carried.carryActive and #carried.pending==40)
  if day==3 then
   assert(carried.carryFinal and carried.trial.status=="complete" and carried.trial.customers==customers and carried.trial.completedTotal==6+customers)
   carried=remote.OnServerInvoke(p,"restart",nil,carried.state.version)
   assert(carried.ok and carried.state.owned and not carried.carryFinal and carried.trial.day==1)
  else
   assert(not carried.carryFinal and carried.trial.day==2)
  end
  assert(not remote.OnServerInvoke(p,"start",nil,carried.state.version).ok)
  assert(not remote.OnServerInvoke(p,"hold",nil,carried.state.version).ok)
  if phase=="night" then
   carried=remote.OnServerInvoke(p,"observe",nil,carried.state.version) assert(carried.ok)
   carried=remote.OnServerInvoke(p,"store",nil,carried.state.version) assert(carried.ok)
  end
  local sold=remote.OnServerInvoke(p,"sell","general",carried.state.version)
  assert(sold.ok and not sold.carryActive and sold.state.money==1000 and sold.trial.sales==1 and sold.trial.customers==0 and #sold.pending==40)
  handler(p,"view") assert(#messages[p].mine==40)
 end
end
boot(false) boot(true)
print("Carry fixture: non-Studio stopped, original trade carried and settled")
