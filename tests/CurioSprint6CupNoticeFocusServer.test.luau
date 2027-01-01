-- Multiple owner records, distinct historical prices, two users and both servers.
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
 local id=820000+index local key='player_'..id local original=Rules.newState(true)
 original.future={opaque='preserve-me'}
 records[key]=assert(PreviousCodec.encode(original,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 local owner=first.join(id) local stranger=first.join(id+100) local r=first.call(owner,'get') local other=first.call(stranger,'get')
 local function step(server,player,prior,action,value)
  local result=server.call(player,action,value,prior.state.version)
  assert(result.ok,action..': '..tostring(result.message)); return result
 end
 current='v350' r=step(first,owner,r,'start') r=step(first,owner,r,'negotiate') r=step(first,owner,r,'offer',350) r=step(first,owner,r,'hold')
 local idA=r.pending[1].id selected='teaCup' r=step(first,owner,r,'next') selected=nil
 current='v400' r=step(first,owner,r,'start') r=step(first,owner,r,'negotiate') r=step(first,owner,r,'offer',400) r=step(first,owner,r,'hold')
 local idB=r.pending[2].id assert(idA~=idB)
 r=step(first,owner,r,'next') r=step(first,owner,r,'start') r=step(first,owner,r,'decline')
 selected='teaCup' r=step(first,owner,r,'next') selected=nil
 assert(#r.pending==2 and r.pending[1].ready and r.pending[2].ready)
 local _,prices=PriceView.read(r)
 assert(prices[idA].general==350 and prices[idB].general==420)
 assert(Selection.action(r.pending,idB,'pendingPrepare',prices)==idB)
 local ownerBefore=serde.encode('json',records[key])
 assert(not first.call(stranger,'pendingPrepare',idB,other.state.version).ok)
 assert(serde.encode('json',records[key])==ownerBefore)
 -- Inject duplicate IDs into the stored copy and verify no automatic repair/write.
 local pristine=clone(records[key]) local dup=clone(pristine)
 local function duplicate(x)
  if type(x)~='table' then return false end
  if type(x.pending)=='table' and type(x.pending.records)=='table' and #x.pending.records>=2 then
   x.pending.records[2].id=x.pending.records[1].id; return true
  end
  for _,v in x do if duplicate(v) then return true end end return false
 end
 assert(duplicate(dup.source)); records[key]=dup
 local beforeDup=serde.encode('json',records[key]) local bad=second.join(id)
 assert(not second.call(bad,'get').ok) second.leave(bad)
 assert(serde.encode('json',records[key])==beforeDup) records[key]=pristine
 -- Run the actual inventory client's selected-ID path against both servers.
 local client=fs.readFile('review/sprint6-cup-notice-focus/Cup.client.luau')
 local start=assert(client:find('local trade, pendingRecords, pending, locked, handedOff',1,true))
 local finish=assert(client:find('gui = Instance.new("ScreenGui")',start,true))
 local actionStart=assert(client:find('local function selectedAction(action)',1,true))
 local actionEnd=assert(client:find('button("선택한 보류품 준비"',actionStart,true))
 local playerServer=first local lastResponse local calls=0
 local state={found={},water=false}
 local env={state=state,PriceView=PriceView,PendingSelection=Selection,Candidate={cancel=function() end},
  pendingFeedback={Text='',Parent=true},show=function(target,message) target.Text=message end,
  remote={InvokeServer=function(_,action,value,version) calls+=1;lastResponse=playerServer.call(owner,action,value,version);return lastResponse end}}
 local code=client:sub(start,finish-1)..'\n'..client:sub(actionStart,actionEnd-1)..[[
 return {invoke=invoke,action=selectedAction,setSelected=function(x) selectedPendingId=x end,
 setStatus=function(x) status=x end,setRefresh=function(f) refreshPending=f end}
 ]]
 local api=luau.load(code,{environment=env})()
 api.setStatus({Text='',Parent=true}) api.setRefresh(function() end)
 assert(api.invoke('get')) api.setSelected(idB)
 -- Failed write is not silently applied; the client locks rather than retrying.
 mode='before' api.action('pendingPrepare') mode='normal'
 assert(not lastResponse.ok and serde.encode('json',records[key])==ownerBefore)
 local beforeCalls=calls api.action('pendingPrepare') assert(calls==beforeCalls)
 first.leave(owner) owner=second.join(id) playerServer=second
 assert(api.invoke('get')) r=lastResponse assert(r.ok and #r.pending==2)
 api.action('pendingPrepare') r=lastResponse assert(r.ok)
 assert(r.pending[2].trade.phase=='sell' and r.pending[1].trade.phase=='night')
 -- Lost response may have committed. Reconnect before retrying the selected ID.
 mode='lost' api.action('pendingDisplay') mode='normal' assert(not lastResponse.ok)
 beforeCalls=calls api.action('pendingDisplay') assert(calls==beforeCalls)
 second.leave(owner) owner=first.join(id) playerServer=first
 assert(api.invoke('get')) r=lastResponse
 assert(r.ok and #r.pending==1 and r.pending[1].id==idA)
 assert(not first.call(owner,'pendingDisplay',idB,r.state.version).ok)
 local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
 local _,_,ledger,_,_,issued=Codec.decode(book.source,book.rules)
 assert(#ledger.instances.records==1 and ledger.instances.records[1].id==idB and ledger.instances.records[1].item=='teaCup')
 assert(Codec.findVerified(issued,ledger.instances.records[1],book.rules,r.state.version))
 assert(serde.encode('json',records[key]):find('preserve%-me'))
 r=step(first,owner,r,'pendingPrepare',idA)
 local _,heldPrices=PriceView.read(r) assert(heldPrices[idA].general==350)
 local beforeMoney=r.state.money r=step(first,owner,r,'pendingSellGeneral',idA)
 assert(#r.pending==0 and r.state.money==beforeMoney+350)
 first.leave(owner) first.leave(stranger)
end
print('Multiple IDs and historical prices remain owner-scoped through failure, loss and cross-recovery')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
