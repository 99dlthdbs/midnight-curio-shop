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


local source=fs.readFile(process.args[1])
assert(not source:find("DataStoreService",1,true) and not source:find("GetAsync",1,true) and not source:find("UpdateAsync",1,true))
local function boot(studio)
 local added,remote,handler,now,guid=nil,nil,nil,0,0
 local players={PlayerAdded={Connect=function(_,f) added=f end},PlayerRemoving={Connect=function() end},GetPlayers=function() return {} end}
 local services={Players=players,RunService={IsStudio=function() return studio end},ReplicatedStorage={WaitForChild=function(_,n) return n end},HttpService={GenerateGUID=function() guid+=1 return "fixture-"..guid end}}
 local env={game={GetService=function(_,n) assert(services[n],"unexpected service "..n) return services[n] end},workspace={},
  require=function(n) return n=="CurioIssuedEnvelope" and issuedCodec or n=="CurioDeletionEnvelope" and deletionCodec or n=="CurioPendingActions" and PendingActions or n=="CurioRecoveryProgress" and recovery or rules end,
  os={clock=function() now+=4 return now end},task={spawn=function(f,...) f(...) end},Instance={new=function(k)
   if k=="RemoteFunction" then remote={} return remote end
   return {OnServerEvent={Connect=function(_,f) handler=f end},FireClient=function() end}
  end}}
 luau.load(source,{environment=env})()
 if not studio then assert(not remote and not handler) return end
 local p={UserId=1,DisplayName="synthetic-owner"} local q={UserId=2,DisplayName="synthetic-other"}
 added(p) added(q)
 local first=remote.OnServerInvoke(p,"get") local second=remote.OnServerInvoke(q,"get")
 assert(first.ok and second.ok and first.state.displayed==2 and second.state.displayed==2)
 local list=remote.OnServerInvoke(p,"deleteList",nil,first.state.version)
 assert(list.ok and #list.deleteRecords==2)
 local no=remote.OnServerInvoke(p,"deleteConfirm",{id="fixture-first",nonce="forged",requestId="forged"},first.state.version)
 assert(not no.ok and remote.OnServerInvoke(p,"get").state.displayed==2)
 local prepared=remote.OnServerInvoke(p,"deletePrepare","fixture-first",first.state.version) assert(prepared.ok)
 local proposal=prepared.deleteProposal
 local yes=remote.OnServerInvoke(p,"deleteConfirm",{id=proposal.id,nonce=proposal.nonce,requestId=proposal.requestId},first.state.version)
 assert(yes.ok and yes.state.displayed==1)
 local after=remote.OnServerInvoke(p,"get") assert(after.ok and #after.deleted==1 and after.deleted[1].id=="fixture-first")
 assert(remote.OnServerInvoke(q,"get").state.displayed==2)
 assert(not remote.OnServerInvoke(p,"deleteConfirm",{id=proposal.id,nonce=proposal.nonce,requestId=proposal.requestId},after.state.version).ok)
end
boot(false) boot(true)
print("Deletion fixture: outside Studio stopped, synthetic confirmation and user isolation passed")
