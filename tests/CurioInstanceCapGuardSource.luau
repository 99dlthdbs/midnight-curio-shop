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
 for _,p in playersList do
  added(p)
  local state=remote.OnServerInvoke(p,"get")
  assert(state.ok and state.state.phase==phase and state.state.owned and state.trial.sales==2)
  assert(state.state.itemId==(p.UserId==1 and "musicBox" or "pocketWatch"))
  if phase=="night" then
   state=remote.OnServerInvoke(p,"observe",nil,state.state.version) assert(state.ok)
   state=remote.OnServerInvoke(p,"store",nil,state.state.version) assert(state.ok)
  end
  local version, money=state.state.version,state.state.money
  local refused=remote.OnServerInvoke(p,"display",nil,version)
  assert(not refused.ok and refused.message=="전시 기록이 가득 찼고 오늘 판매 기회도 다 썼어요.")
  assert(not remote.OnServerInvoke(p,"sell","general",version).ok)
  assert(not remote.OnServerInvoke(p,"sell","collector",version).ok)
  local restored=remote.OnServerInvoke(p,"get")
  assert(restored.ok and restored.state.owned and restored.state.money==money and restored.state.version==version)
  handler(p,"view") assert(#messages[p].mine==40)
  local held=remote.OnServerInvoke(p,"hold",nil,version)
  assert(held.ok and held.state.result=="held" and #held.pending==1)
  local nextDay=remote.OnServerInvoke(p,"next",nil,held.state.version)
  assert(nextDay.ok and nextDay.trial.day==2 and nextDay.trial.customers==0 and nextDay.pending[1].ready)
  local pendingId=nextDay.pending[1].id
  if nextDay.pending[1].trade.phase=="night" then
   nextDay=remote.OnServerInvoke(p,"pendingPrepare",pendingId,nextDay.state.version) assert(nextDay.ok)
  end
  local sold=remote.OnServerInvoke(p,"pendingSellGeneral",pendingId,nextDay.state.version)
  assert(sold.ok and sold.state.money==1000 and sold.trial.sales==1 and sold.trial.customers==0 and #sold.pending==0)
 end
end
boot(false) boot(true)
print("Cap fixture: non-Studio guard and two synthetic held items processed")
