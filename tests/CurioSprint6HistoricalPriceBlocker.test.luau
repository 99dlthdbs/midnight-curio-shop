-- Real review codecs and real active/recovery scripts, synthetic storage only.
-- Reuse their fixture setup without running the other file's test cases.
local fs, luau = require('@lune/fs'), require('@lune/luau')
local source=fs.readFile('tests/CurioSprint6ReviewEnvelope.test.luau')
local anchor="local active=server('src/server/CurioInstanceActive.server.luau',Codec)"
local pos=assert(source:find(anchor,1,true))
local test=[==[
local active=server('src/server/CurioInstanceActive.server.luau',Codec)
local recovery=server('src/server/CurioInstanceRecovery.server.luau',Codec)
local originalPriceInfo=BaseRules.priceInfo
local Snapshot=require('../review/sprint6/PriceVersionCandidate')
local Adapter=require('../review/sprint6/HistoricalRulesCandidate')
local function recognize(s) return s.kind=='synthetic' end
local bundle=assert(Snapshot.wrap({kind='synthetic'},recognize))
local oldValues={base=350,mark=20,repair=-20,general=350,collector=500}
local newValues={base=400,mark=20,repair=-20,general=350,collector=500}
for i=1,3 do bundle=assert(Snapshot.bind(bundle,'held-'..i,{approved=true,version='synthetic-old',values=oldValues},recognize)) end
local base400=luau.load((fixture('src/shared/CurioRules.luau'):gsub('local base, mark, repair = 350, 20, -20','local base, mark, repair = 400, 20, -20')))()
local rules400=luau.load(fixture('src/server/CurioPendingRules.luau'), {environment={game={GetService=function() return {WaitForChild=function() return 'rules' end} end},require=function() return base400 end}})()
local versioned=Adapter.new(function(token) return Snapshot.read(bundle,token,recognize) end,
 function(state) return state.syntheticToken end,
 {['synthetic-old']={values=oldValues,rules=Rules},['synthetic-new']={values=newValues,rules=rules400}})
local cases={}
for i,item in {'musicBox','pocketWatch','paperLantern'} do
 local state=Rules.newState(false) state.itemId=item state.syntheticToken='held-'..i state.future={keep='opaque'}
 assert(Rules.apply(state,'negotiate'))
 assert(Rules.apply(state,'offer',333))
 assert(state.purchasePrice==333 and Rules.validState(state))
 local trial={status='active',day=1,customers=0,sales=0}
 local ledger=Codec.freshLedger()
 local held,heldTrial,heldLedger=PendingActions.apply(state,trial,ledger,'hold',nil,Rules,Codec,function() return 'held-'..i end)
 assert(held and #heldLedger.pending.records==1)
 heldLedger.pending.records[1].ready=true
 local hs,ht,hl=PendingActions.apply(held,heldTrial,heldLedger,'pendingPrepare','held-'..i,Rules,Codec,function() end)
 assert(hs and hl.pending.records[1].trade.phase=='sell')
 local original=clone(hl.pending.records[1])
 local ds,dt,dl=PendingActions.apply(hs,ht,hl,'pendingDisplay','held-'..i,Rules,Codec,function() end)
 assert(ds and #dl.instances.records==1)
 local shown=dl.instances.records[1]
 local evidence=assert(Codec.makeEvidence('pending',shown,original,ds.version,Rules))
 assert(Codec.findVerified({evidence},shown,Rules,ds.version+1)==1)
 -- The currently active trade and the issued evidence originate from the same held transaction.
 local waiting=Rules.newState(true) waiting.itemId=item waiting.version=ds.version+1 waiting.future={keep="opaque"}
 local raw=assert(Codec.encode(waiting,dt,Rules,nil,dl,nil,false,{}, {evidence}))
 raw.futureOuter={keep='outer'}
 local id=120000+i local key='player_'..id records[key]=clone(raw)
 cases[i]={key=key,id=id,raw=raw,original=original,shown=shown,evidence=evidence,held=hs,trial=ht,ledger=hl}
end
-- Hypothetical policy change is applied only in memory, never to the repository.
BaseRules.priceInfo=function(state)
 local info=originalPriceInfo(state) info.base+=50 info.expected+=50 return info
end
for i,c in cases do
 assert(not Rules.validState(c.original.origin) and not Rules.validState(c.original.trade))
 assert(not Codec.findVerified({c.evidence},c.shown,Rules,c.held.version+1))
 assert(not Codec.encode(c.held,c.trial,Rules,nil,c.ledger))
 for _,srv in {active,recovery} do
  local p=srv.join(c.id) local result=srv.call(p,'get')
  assert(not result.ok and records[c.key].futureOuter.keep=='outer')
  srv.leave(p)
 end
end
BaseRules.priceInfo=originalPriceInfo
-- The research adapter can select a rule per stored evidence, provided a trusted
-- outer wrapper and immutable registry exist; neither is wired to product servers.
for i,c in cases do
 assert(versioned.validState(c.original.origin) and versioned.validState(c.original.trade))
 assert(Codec.findVerified({c.evidence},c.shown,versioned,c.held.version+1)==1)
 local broken=clone(c.original.origin) broken.syntheticToken='unknown' assert(not versioned.validState(broken))
end
bundle=assert(Snapshot.bind(bundle,'new',{approved=true,version='synthetic-new',values=newValues},recognize))
local newState=rules400.newState(false) newState.syntheticToken='new'
assert(versioned.apply(newState,'negotiate')) assert(versioned.apply(newState,'offer',380))
assert(newState.purchasePrice==380 and versioned.validState(newState))
for i,c in cases do
 for _,srv in {active,recovery} do
  local p=srv.join(c.id) local result=srv.call(p,'get')
  assert(result.ok and result.state.future.keep=='opaque' and records[c.key].futureOuter.keep=='outer')
  srv.leave(p)
 end
 assert(Codec.findVerified({c.evidence},c.shown,Rules,c.held.version+1)==1)
end
print('Historical-price blocker reproduced for held and issued records on both synthetic servers')
]==]
luau.load(source:sub(1,pos-1)..test,{environment={require=function(name) return require(name) end}})()
