-- Four distinct item IDs coexist in one owner's pending list across recovery.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
local body=[==[
local Selection=require('../review/sprint6-cup-inventory/PendingSelection')
local active=server('review/sprint6-cup-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-cup-server/generated/VersionedRecovery.server.luau',Codec)
for index,first in {active,recovery} do
 local second=first==active and recovery or active
 local id=930000+index local key='player_'..id local initial=Rules.newState(true)
 initial.money=5000 initial.future={opaque='keep'}
 records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 local owner=first.join(id) local r=first.call(owner,'get')
 local function step(app,action,value)
  r=app.call(owner,action,value,r.state.version) assert(r.ok,action..': '..tostring(r.message))
 end
 local function hold(item,version,amount)
  assert(r.state.itemId==item) current=version
  step(first,'start') step(first,'negotiate') step(first,'offer',amount) step(first,'hold')
 end
 hold('musicBox','v350',350) local id1=r.pending[1].id step(first,'next')
 hold('pocketWatch','v400',400) local id2=r.pending[2].id selected='paperLantern' step(first,'next') selected=nil
 hold('paperLantern','v350',350) local id3=r.pending[3].id selected='teaCup' step(first,'next') selected=nil
 hold('teaCup','v400',400) local id4=r.pending[4].id step(first,'next')
 step(first,'start') step(first,'decline') step(first,'next') step(first,'start') step(first,'decline')
 selected='teaCup' step(first,'next') selected=nil
 assert(#r.pending==4 and Selection.validate(r.pending))
 local _,prices=PriceView.read(r)
 assert(prices[id1].general==350 and prices[id2].general==420 and prices[id3].general==350 and prices[id4].general==420)
 for _,target in {id4,id2,id3,id1} do
  assert(Selection.action(r.pending,target,'pendingPrepare',prices)==target)
  step(first,'pendingPrepare',target)
 end
 first.leave(owner) owner=second.join(id) r=second.call(owner,'get') assert(r.ok and #r.pending==4)
 _,prices=PriceView.read(r)
 assert(Selection.action(r.pending,id4,'pendingDisplay',prices)==id4) step(second,'pendingDisplay',id4)
 assert(Selection.action(r.pending,id2,'pendingSellGeneral',prices)==id2) local before=r.state.money step(second,'pendingSellGeneral',id2)
 assert(r.state.money==before+420 and not Selection.find(r.pending,id2) and not Selection.find(r.pending,id4))
 assert(not second.call(owner,'pendingDisplay',id4,r.state.version).ok)
 local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
 local _,_,ledger,_,_,issued=Codec.decode(book.source,book.rules)
 assert(#ledger.instances.records==1 and ledger.instances.records[1].id==id4 and ledger.instances.records[1].item=='teaCup')
 assert(Codec.findVerified(issued,ledger.instances.records[1],book.rules,r.state.version))
 assert(serde.encode('json',records[key]):find('opaque',1,true))
 second.leave(owner)
end
print('Four simultaneous pending items preserve IDs, price history and exhibition across both recovery directions')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
