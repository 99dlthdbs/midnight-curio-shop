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
 local added,remote,handler=nil,nil,nil
 local players={PlayerAdded={Connect=function(_,f) added=f end},PlayerRemoving={Connect=function() end},GetPlayers=function() return {} end}
 local services={Players=players,RunService={IsStudio=function() return studio end},ReplicatedStorage={WaitForChild=function(_,n) return n end},HttpService={GenerateGUID=function() return "fixture" end}}
 local env={game={GetService=function(_,n) assert(services[n],"unexpected service "..n) return services[n] end},workspace={},
  require=function(n) return n=="CurioIssuedEnvelope" and issuedCodec or n=="CurioDeletionEnvelope" and deletionCodec or n=="CurioLosslessEnvelope" and losslessCodec or n=="CurioPendingActions" and PendingActions or n=="CurioRecoveryProgress" and recovery or rules end,
  os={clock=function() return 100 end},task={spawn=function(f,...) f(...) end},Instance={new=function(k)
   if k=="RemoteFunction" then remote={} return remote end
   return {OnServerEvent={Connect=function(_,f) handler=f end},FireClient=function() end}
  end}}
 luau.load(source,{environment=env})()
 if not studio then assert(not remote and not handler) return end
 local broken={UserId=2,DisplayName="synthetic-broken"} local healthy={UserId=1,DisplayName="synthetic-healthy"}
 added(broken) added(healthy)
 local got=remote.OnServerInvoke(broken,"get")
 assert(not got.ok and got.message=="저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요.")
 local again=remote.OnServerInvoke(broken,"start",nil,0) assert(not again.ok and again.message==got.message)
 local other=remote.OnServerInvoke(healthy,"get") assert(other.ok and other.state.phase=="waiting")
end
boot(false) boot(true)
print("Malformed fixture: Studio-only, failed synthetic load is not busy, other player unaffected")
