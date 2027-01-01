-- Actual closed templates; the barrier is relaxed only in the in-memory harness.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/','review/sprint6-followup-server/generated/')
local body=[==[
for _,path in {'review/sprint6-followup-server/generated/VersionedActive.server.luau','review/sprint6-followup-server/generated/VersionedRecovery.server.luau'} do
 local calls={}
 local env={game={GetService=function(_,name) table.insert(calls,name) assert(name=='ServerStorage') return {WaitForChild=function() return {WaitForChild=function() return 'policy' end} end} end},require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end}
 luau.load(fs.readFile(path),{environment=env})() assert(#calls==1)
end
local active=server('review/sprint6-followup-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-followup-server/generated/VersionedRecovery.server.luau',Codec)
local base=Rules.newState(true)
local source=assert(PreviousCodec.encode(base,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
-- The synthetic provider becomes malformed: neither server may modify the old record.
local malformedKey='player_980000' records[malformedKey]=clone(source)
local beforeMalformed=serde.encode('json',records[malformedKey])
versions.unused={base=0,mark=0,repair=0,general=1,collector=1}
for _,candidate in {active,recovery} do
 local p=candidate.join(980000)
 assert(not candidate.call(p,'get').ok,'invalid unused policy must reject loading')
 candidate.leave(p)
 assert(serde.encode('json',records[malformedKey])==beforeMalformed,'failed load must preserve the original record')
end
versions.unused=nil
local p=active.join(980000) local ready=active.call(p,'get') assert(ready.ok)
versions.unused={base=0,mark=0,repair=0,general=1,collector=1}
assert(not active.call(p,'start',nil,ready.state.version).ok,'invalid catalog must reject issuance')
assert(serde.encode('json',records[malformedKey])==beforeMalformed,'failed issuance must not write')
versions.unused=nil active.leave(p)
for _,format in {'curio-compass-price-v18','curio-phone-price-v17','curio-cup-price-v16','curio-sprint6-price-v15'} do
 local old={format=format,source=clone(source),entries={},unknown={keep='yes'}}
 local opened=assert(PriceSession.open(old,versions,Rules,PriceFactory,true)) assert(opened.wrap(opened.source).unknown.keep=='yes')
  if format=='curio-compass-price-v18' then
   local oldReader=require('../review/sprint6-compass-server/generated/PriceSession')
   local earlier=oldReader.open(opened.wrap(opened.source),versions,Rules,PriceFactory,true)
   assert(not earlier or not Codec.decode(earlier.source,earlier.rules),'v18 reader must not decode the v19 wrapper')
  end
 for _,reserved in {'curioFollowup','curio-followup-price-v19'} do
  local bad=clone(old) bad.unknown[reserved]='old data'
  assert(not PriceSession.open(bad,versions,Rules,PriceFactory,true) and bad.unknown[reserved]=='old data')
  bad=clone(old) bad.source.unknown={value=reserved} assert(not PriceSession.open(bad,versions,Rules,PriceFactory,true))
 end
end
assert(not PriceSession.open(nil,versions,Rules,PriceFactory,false))
local cases={
 musicBox={fail='repair3',steps={'viewRepair','repair1','repair3'},bad={repair1=true},first='share',second='hold'},
 pocketWatch={fail='viewRepair',steps={'viewMark','markCircle','markStar','viewRepair','repair3'},bad={markCircle=true},first='markOnly',second='both'},
 paperLantern={fail='seamRight',steps={'shade','shadeRight','seam','seamWrong','seamRight'},bad={seamWrong=true},first='seamOnly',second='both'},
 teaCup={fail='right',steps={'pour','wrong','right'},bad={wrong=true},first='keep',second='empty'},
 deskPhone={fail='right',steps={'unplug','wrong','right'},bad={wrong=true},first='disconnected',second='connected'},
 compass={fail='right',steps={'open','lid','needle','wrong','right','turn','turnWrong','turnRight'},bad={wrong=true,turnWrong=true},first='keep',second='reset'}
}
for index,item in {'musicBox','pocketWatch','paperLantern','teaCup','deskPhone','compass'} do
 for direction,first in {active,recovery} do
  local second=first==active and recovery or active local id=981000+index*10+direction local key='player_'..id
  local initial=Rules.newState(true) initial.itemId=item=='pocketWatch' and item or 'musicBox' initial.future={keep='opaque'}
  records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
  local p=first.join(id) local r=first.call(p,'get') assert(r.ok)
  local function call(server,action,value) local x=server.call(p,action,value,r.state.version); assert(x.ok,action..':'..tostring(x.message)); r=x end
  if item~='musicBox' and item~='pocketWatch' then call(first,'start') call(first,'decline') selected=item call(first,'next') selected=nil end
  call(first,'start') assert(r.state.itemId==item)
  if item=='pocketWatch' then
   call(first,'answer',{clue='repair',answer='3'}) call(first,'disclose','repair') assert(r.state.disclosed.repair)
  end
  local token=r.state.curioPriceRef assert(token and records[key].format=='curio-followup-price-v19')
  if index==1 and direction==1 then
   local otherId=id+10000 local otherKey='player_'..otherId
   records[otherKey]=assert(PreviousCodec.encode(Rules.newState(true),{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
   local other=second.join(otherId) local otherState=second.call(other,'get')
   otherState=second.call(other,'start',nil,otherState.state.version) assert(otherState.ok and otherState.state.curioPriceRef~=token)
   assert(not first.call(p,'followup',{token=otherState.state.curioPriceRef,step='start'},r.state.version).ok)
   assert(not second.call(other,'followup',{token=token,step='start'},otherState.state.version).ok)
   second.leave(other)
  end
  assert(not first.call(p,'followup',{token='forged',step='start'},r.state.version).ok)
  assert(not first.call(p,'followup',{token=token,step='start',other=true},r.state.version).ok)
  local concurrent,concurrentVersion
  if index==1 and direction==1 then concurrent=second.join(id) concurrentVersion=second.call(concurrent,'get').state.version end
  call(first,'followup',{token=token,step='start'})
  if concurrent then
   assert(not second.call(concurrent,'followup',{token=token,step='start'},concurrentVersion).ok)
   second.leave(concurrent)
  end
  assert(not first.call(p,'followup',{token=token,step='start'},r.state.version).ok)
  assert(not first.call(p,'followup',{token=token,step=cases[item].fail},r.state.version).ok)
  for _,step in cases[item].steps do
   if cases[item].bad[step] then assert(not first.call(p,'followup',{token=token,step=step},r.state.version).ok)
   else call(first,'followup',{token=token,step=step}) end
   if item=='paperLantern' and step=='shadeRight' then assert(not r.state.curioFollowup.a and r.message:find('이음새 확인이 남았어요',1,true)) end
  end
  local stale=r.state.version
  call(first,'followup',{token=token,step=cases[item].first})
  if item=='pocketWatch' then assert(r.state.disclosed.mark and not r.state.disclosed.repair) end
  assert(not first.call(p,'followup',{token=token,step=cases[item].second},stale).ok)
  local saved=serde.encode('json',records[key]) mode='before'
  assert(not first.call(p,'followup',{token=token,step=cases[item].second},r.state.version).ok) mode='normal'
  assert(saved==serde.encode('json',records[key]))
  first.leave(p) p=second.join(id) r=second.call(p,'get') assert(r.ok and r.state.curioFollowup.choice==cases[item].first)
  mode='lost' assert(not second.call(p,'followup',{token=token,step=cases[item].second},r.state.version).ok) mode='normal'
  second.leave(p) p=first.join(id) r=first.call(p,'get') assert(r.ok and r.state.curioFollowup.choice==cases[item].second and r.state.future.keep=='opaque')
  if item=='musicBox' then assert(not r.state.disclosed.repair) end
  if item=='pocketWatch' then assert(r.state.disclosed.mark and r.state.disclosed.repair) end
  if item=='teaCup' then assert(not r.state.curioFollowup.water) end
  if item=='deskPhone' then assert(not r.state.curioFollowup.water and not r.state.curioFollowup.a) end
  if item=='compass' then assert(not r.state.curioFollowup.rotated) end
  call(first,'negotiate') call(first,'offer',333) call(first,'hold')
  assert(r.pending[1] and r.pending[1].trade.curioFollowup.choice==cases[item].second)
  first.leave(p) p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.pending[1].trade.curioFollowup.choice==cases[item].second and r.pending[1].trade.curioPriceRef==token)
  call(second,'next') call(second,'start')
  assert(r.state.curioFollowup==nil and not second.call(p,'followup',{token=token,step='start'},r.state.version).ok)
  second.leave(p)
 end
end
print('Six followups: server conditions, choices, collisions and cross-recovery passed')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
