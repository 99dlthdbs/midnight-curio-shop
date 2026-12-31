-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/serde")

-- Test-only adaptations of existing sources; never loaded by a game project.
local function replace(source, old, new)
 local at=source:find(old, 1, true)
 assert(at, "fixture source anchor missing: "..old)
 return source:sub(1,at-1)..new..source:sub(at+#old)
end
local function fixture(path)
 local s=fs.readFile(path)
 if path:find("CurioRules.luau",1,true) then
  s=replace(s, 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch"', 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch" and s.itemId ~= "paperLantern"')
 elseif path:find("CurioPersistentEnvelope.luau",1,true) then
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'id == "musicBox" or id == "pocketWatch"', 'id == "musicBox" or id == "pocketWatch" or id == "paperLantern"')
 elseif path:find("CurioInstanceEnvelope.luau",1,true) then
  s=replace(s, 'r.item ~= "musicBox" and r.item ~= "pocketWatch"', 'r.item ~= "musicBox" and r.item ~= "pocketWatch" and r.item ~= "paperLantern"')
  s=replace(s, 'item ~= "musicBox" and item ~= "pocketWatch"', 'item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern"')
 elseif path:find("CurioPendingEnvelope.luau",1,true) then
  s=replace(s, 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch"', 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch" and r.origin.itemId ~= "paperLantern"')
 elseif path:find("CurioPendingActions.luau",1,true) then
  s=replace(s, 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch"', 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch" and state.itemId ~= "paperLantern"')
 elseif path:find("CurioStoryEnvelope.luau",1,true) then
  s=replace(s, 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch"', 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch" or trade.itemId=="paperLantern"')
 elseif path:find("CurioIssuedEnvelope.luau",1,true) then
  s=replace(s, 'e.item~="musicBox" and e.item~="pocketWatch"', 'e.item~="musicBox" and e.item~="pocketWatch" and e.item~="paperLantern"')
 elseif path:find("CurioInstanceActive.server.luau",1,true) or path:find("CurioInstanceRecovery.server.luau",1,true) then
  s=replace(s, '{musicBox = 0, pocketWatch = 0}, {musicBox = 0, pocketWatch = 0}', '{musicBox = 0, pocketWatch = 0, paperLantern = 0}, {musicBox = 0, pocketWatch = 0, paperLantern = 0}')
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'session.exhibitionLedger.types.pocketWatch or #session.exhibitionLedger.instances.records', 'session.exhibitionLedger.types.pocketWatch or session.exhibitionLedger.types.paperLantern or #session.exhibitionLedger.instances.records')
  s=replace(s, 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch"', 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern"')
 end
 return s
end

local BaseRules = luau.load(fixture("src/shared/CurioRules.luau"))()
local Rules = luau.load(fixture("src/server/CurioPendingRules.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "rules" end} end}, require=function() return BaseRules end}})()
local Base = require("../src/server/CurioProgressEnvelope")
local Recovery = require("../src/server/CurioRecoveryProgress")
local PendingActions = luau.load(fixture("src/server/CurioPendingActions.luau"))()
local Persistent = luau.load(fixture("src/server/CurioPersistentEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end}, require=function() return Base end}})()
local function clone(v) if type(v) ~= "table" then return v end local x={} for k,y in v do x[k]=clone(y) end return x end
local function sell(item)
 local s=Rules.newState() s.itemId=item s.displayed=nil s.future={nested={keep="trade"}}
 assert(Rules.apply(s,"negotiate")) assert(Rules.apply(s,"offer",350)) assert(Rules.apply(s,"observe")) assert(Rules.apply(s,"store")) return s
end
local records, mode, now, writes, during = {}, "normal", 0, 0, nil
local store={GetAsync=function(_, key) return clone(records[key]) end}
function store:UpdateAsync(key, callback)
 writes+=1
 if mode == "before" then error("before commit") end
 if mode == "during" then during() end
 local out=callback(clone(records[key]))
 if mode == "size" and out and #serde.encode("json",out) > 500 then error("synthetic capacity") end
 if mode == "retry" then out=callback(clone(records[key])) end
 if out then records[key]=clone(out) end
 if mode == "lost" then error("lost response") end
 return clone(records[key])
end
local selected, allow = nil, true
local function server(path, codec)
 local added, removed, remote, handler, messages = nil, nil, nil, nil, {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function(_,f) removed=f end},GetPlayers=function() return {} end}
 local guid = 0
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return false end},
  ServerStorage={WaitForChild=function(_, n) assert(n=="Sprint6Candidate") return {WaitForChild=function(_, child) assert(child=="ProductionPolicy") return child end} end},
  ReplicatedStorage={WaitForChild=function(_, n) if n=="Sprint6Modules" then return {WaitForChild=function(_, child) return child end} end return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end}}
 local position=setmetatable({}, {__sub=function() return {Magnitude=0} end})
 local part={Position=position,IsA=function(_,kind) return kind=="BasePart" end}
 local workspace={FindFirstChild=function() return {FindFirstChild=function() return part end} end}
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return name == "ProductionPolicy" and {allow=function() return allow end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end,nextItem=function() return selected end} or (name == "ReviewEnvelope" or name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 -- Synthetic fixture only: exercise the pre-existing adapter while the real barrier stays closed.
 local candidate=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")
 luau.load(candidate,{environment=env})()
 return {join=function(id) local p={UserId=id,DisplayName="P"..id,Character={FindFirstChild=function() return part end,FindFirstChildOfClass=function() return {Health=100} end}} added(p) return p end,leave=function(p) removed(p) end,
  call=function(p,a,v,version) now+=3 return remote.OnServerInvoke(p,a,v,version) end,
  send=function(p,a,version) now+=2 handler(p,a,version) end, messages=messages}
end
local InstanceCodec = luau.load(fixture("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end}, require=function() return Persistent end}})()
local V5Codec = luau.load(fixture("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "instance" end} end}, require=function() return InstanceCodec end}})()
local V6Codec = luau.load(fixture("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v5" end} end}, require=function() return V5Codec end}})()
local V7Codec = luau.load(fixture("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v6" end} end}, require=function() return V6Codec end}})()
local V8Codec = luau.load(fixture("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v7" end} end}, require=function() return V7Codec end}})()
local V9Codec = luau.load(fixture("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v8" end} end}, require=function() return V8Codec end}})()
local V10Codec = luau.load(fixture("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v9" end} end}, require=function() return V9Codec end}})()
local V11Codec = luau.load(fixture("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v10" end} end}, require=function() return V10Codec end}})()
local Codec = luau.load(fixture("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v11" end} end}, require=function() return V11Codec end}})()
local PreviousCodec = Codec
Codec = luau.load(fs.readFile("review/sprint6/ReviewEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "previous" end} end},require=function() return PreviousCodec end}})()

local active=server("src/server/sprint6/durable/ProductionActive.server.luau",Codec)
local recovery=server("src/server/sprint6/durable/ProductionRecovery.server.luau",Codec)
-- Both real storage calls are behind the release policy, before any access.
local policy=luau.load(fs.readFile("src/server/sprint6/ProductionPolicy.luau"))()
assert(policy.allow()==false and not policy.priceVersionReady() and not policy.writerExclusionReady() and policy.nextItem({}, {})==nil)
for _,path in {"src/server/sprint6/durable/ProductionActive.server.luau","src/server/sprint6/durable/ProductionRecovery.server.luau"} do
 local calls={}
 local env={game={GetService=function(_,name)
  table.insert(calls,name) assert(name=="ServerStorage","storage accessed before approval")
  return {WaitForChild=function() return {WaitForChild=function() return "policy" end} end}
 end},require=function(name) assert(name=="policy") return policy end}
 luau.load(fs.readFile(path),{environment=env})()
 assert(#calls==1 and calls[1]=="ServerStorage")
 -- Even forged permissive policy cannot pass the independent code barrier.
 table.clear(calls)
 env.require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end
 luau.load(fs.readFile(path),{environment=env})()
 assert(#calls==1 and calls[1]=="ServerStorage", "unimplemented contract must stop before storage")
 for _,gate in {{false,true},{true,false}} do
  table.clear(calls)
  env.require=function(name) assert(name=="policy") return {allow=function() return true end,priceVersionReady=function() return gate[1] end,writerExclusionReady=function() return gate[2] end} end
  local policyFixture=replace(fs.readFile(path), "local HISTORICAL_PRICE_CONTRACT_READY = false", "local HISTORICAL_PRICE_CONTRACT_READY = true")
  luau.load(policyFixture,{environment=env})()
  assert(#calls==1 and calls[1]=="ServerStorage", "price or writer gate must stop before storage")
 end
end
local id=900000
-- Both pre-existing kinds still write and reconnect under the synthetic
-- upgraded path, and no new customer is invented when the policy chooses nil.
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,item in {"musicBox","pocketWatch"} do
  id+=1 local key="player_"..id local original=Rules.newState(false)
  original.itemId=item original.future={retained=true} original.displayed=nil
  records[key]=assert(PreviousCodec.encode(original,{status="active",day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
  local p=first.join(id) local r=first.call(p,"get")
  r=first.call(p,"decline",nil,r.state.version) assert(r.ok)
  selected=nil r=first.call(p,"next",nil,r.state.version)
  assert(r.ok and r.state.itemId==(item=="musicBox" and "pocketWatch" or "musicBox"))
  first.leave(p) p=second.join(id) r=second.call(p,"get")
  assert(r.ok and r.state.future.retained and r.state.displayed==nil)
  assert(records[key].format=="curio-sprint6-review-v14", "upgraded writer fences older reader in this model")
  assert(not PreviousCodec.decode(records[key],Rules), "old codec must reject the candidate wrapper")
  second.leave(p)
 end
end
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,case in {"normal","before","lost","conflict","retry","invalid"} do
  id+=1 local key="player_"..id
  local state=Rules.newState(false) state.itemId="musicBox" state.future={keep={legacy=true}} state.displayed=nil
  local trial={status="active",day=2,customers=0,sales=0,future="trial"}
  records[key]=assert(PreviousCodec.encode(state,trial,Rules,nil,PreviousCodec.freshLedger()))
  records[key].futureOuter={keep="opaque"}
  local owner=first.join(id) local witness=first.join(id+100000)
  local w=first.call(witness,"get") local r=first.call(owner,"get")
  assert(r.ok and r.state.itemId=="musicBox" and r.state.displayed==nil)
  r=first.call(owner,"decline",nil,r.state.version) assert(r.ok)
  local savedBefore=serde.encode("json",records[key])
  selected=case=="invalid" and "notAllowed" or "paperLantern"
  if case=="conflict" then
   mode="during" during=function() records[key].futureExternal={keep=true} end
  else mode=case end
  local nextResult=first.call(owner,"next",{itemId="forged"},r.state.version)
  mode="normal" selected=nil during=nil
  assert(nextResult.ok==(case=="normal" or case=="retry"))
  if case=="before" or case=="invalid" then assert(serde.encode("json",records[key])==savedBefore) end
  if case=="conflict" then assert(records[key].futureExternal.keep) end
  first.leave(owner) owner=second.join(id) r=second.call(owner,"get")
  assert(r.ok and r.state.future.keep.legacy and r.trial.future=="trial")
  assert(serde.encode("json",records[key]):find("opaque",1,true))
  local committed=case=="normal" or case=="retry" or case=="lost"
  assert((r.state.itemId=="paperLantern") == committed)
  if committed then
   assert(r.state.phase=="waiting")
   r=second.call(owner,"start",nil,r.state.version) assert(r.ok and r.trial.request.clue=="mark")
   r=second.call(owner,"answer",{clue="mark",answer="dot-diamond-dot"},r.state.version)
   assert(r.ok and r.state.discovered.mark and r.trial.request.done)
   r=second.call(owner,"answer",{clue="repair",answer="3"},r.state.version)
   assert(r.ok and r.state.discovered.repair)
   r=second.call(owner,"negotiate",nil,r.state.version) assert(r.ok)
   r=second.call(owner,"offer",350,r.state.version) assert(r.ok and r.state.owned)
   r=second.call(owner,"observe",nil,r.state.version) assert(r.ok)
   r=second.call(owner,"store",nil,r.state.version) assert(r.ok)
   r=second.call(owner,"display",nil,r.state.version) assert(r.ok and r.state.result=="display")
   local t,_,ledger=Codec.decode(records[key],Rules)
   assert(t.itemId=="paperLantern" and ledger.historyUnknown and ledger.instances.records[1].item=="paperLantern")
   second.leave(owner) owner=first.join(id) r=first.call(owner,"get")
   assert(r.ok and r.state.itemId=="paperLantern" and r.state.result=="display")
  end
  assert(first.call(witness,"get").state.version==w.state.version)
  first.leave(witness) second.leave(owner)
 end
end
-- A colliding unknown legacy identifier is refused without normalization.
id+=1 local key="player_"..id local x=Rules.newState(false) x.future={paperLantern={thirdParty=true}}
records[key]=assert(PreviousCodec.encode(x,{status="active",day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
local frozen=serde.encode("json",records[key]) local p=active.join(id) local denied=active.call(p,"get")
assert(not denied.ok and serde.encode("json",records[key])==frozen)
print("Durable candidate: policy closed; synthetic real adapter, issuance, v14, failures and recovery passed")
