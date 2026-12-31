-- In-memory test of the actual closed server sources; the barrier is relaxed only inside this process.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/', 'review/sprint6-phone-server/generated/')
local body=[==[
for _,path in {'review/sprint6-phone-server/generated/VersionedActive.server.luau','review/sprint6-phone-server/generated/VersionedRecovery.server.luau'} do
 local calls={}
 local env={game={GetService=function(_,name)
  table.insert(calls,name) assert(name=='ServerStorage')
  return {WaitForChild=function() return {WaitForChild=function() return 'policy' end} end}
 end},require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end}
 luau.load(fs.readFile(path),{environment=env})()
 assert(#calls==1)
end
local active=server('review/sprint6-phone-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-phone-server/generated/VersionedRecovery.server.luau',Codec)
local old=Rules.newState(true)
local oldSource=assert(PreviousCodec.encode(old,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
local oldCup={format='curio-cup-price-v16',source=oldSource,entries={},futureOuter={keep='yes'}}
local upgraded=assert(PriceSession.open(oldCup,versions,Rules,PriceFactory,true))
assert(upgraded.wrap(upgraded.source).futureOuter.keep=='yes')
for _,key in {'deskPhone','phoneDisconnected','phoneChoice','curio-phone-price-v17'} do
 local collided=clone(oldCup) collided.futureOuter[key]='foreign'
 assert(not PriceSession.open(collided,versions,Rules,PriceFactory,true))
 assert(collided.futureOuter[key]=='foreign')
 local nested=clone(oldCup) nested.source.future={keep=key}
 assert(not PriceSession.open(nested,versions,Rules,PriceFactory,true))
end
assert(not PriceSession.open(oldCup,versions,Rules,PriceFactory,false))
local phoneRules=PriceFactory(versions.v350)
local invalid=phoneRules.newState(true) invalid.itemId='deskPhone' invalid.phoneChoice='record'
assert(not phoneRules.validState(invalid))
invalid.phoneChoice=nil invalid.phoneDisconnected=true invalid.discovered.repair=true invalid.phoneChoice='unknown'
assert(not phoneRules.validState(invalid))
local alien=phoneRules.newState(true) alien.phoneDisconnected=false assert(not phoneRules.validState(alien))
local function step(s,p,r,action,value)
 local x=s.call(p,action,value,r.state.version)
 assert(x.ok, action..': '..tostring(x.message)) return x
end
for index,first in {active,recovery} do
 local second=first==active and recovery or active
 local id=930000+index local key='player_'..id
 local initial=Rules.newState(true) initial.future={opaque='preserved'}
 records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 local p=first.join(id) local r=first.call(p,'get') assert(r.ok)
 r=step(first,p,r,'start') r=step(first,p,r,'decline') selected='deskPhone' r=step(first,p,r,'next') selected=nil
 r=step(first,p,r,'start') assert(r.state.itemId=='deskPhone')
 assert(records[key].format=='curio-phone-price-v17')
 assert(not first.call(p,'answer',{clue='repair',answer='rings'},r.state.version).ok)
 assert(not first.call(p,'phoneChoice','record',r.state.version).ok)
 assert(not first.call(p,'phoneDisconnect','forged',r.state.version).ok)
 r=step(first,p,r,'phoneDisconnect')
 r=step(first,p,r,'answer',{clue='repair',answer='silent'}) assert(not r.state.discovered.repair)
 r=step(first,p,r,'answer',{clue='repair',answer='rings'}) assert(r.state.discovered.repair)
 r=step(first,p,r,'phoneChoice','record') assert(r.state.phoneChoice=='record' and r.message:find('도착하면',1,true))
 local saved=serde.encode('json',records[key])
 mode='before' assert(not first.call(p,'phoneChoice','wait',r.state.version).ok) mode='normal'
 assert(serde.encode('json',records[key])==saved)
 first.leave(p) p=second.join(id) r=second.call(p,'get') assert(r.ok and r.state.phoneChoice=='record')
 mode='lost' assert(not second.call(p,'phoneChoice','wait',r.state.version).ok) mode='normal'
 second.leave(p) p=first.join(id) r=first.call(p,'get') assert(r.ok and r.state.phoneChoice=='wait')
 first.leave(p) p=second.join(id) r=second.call(p,'get') assert(r.ok and r.state.phoneChoice=='wait' and r.state.future.opaque=='preserved')
 r=step(second,p,r,'negotiate') r=step(second,p,r,'offer',333)
 local night=second.call(p,'get') assert(night.ok and night.message:find('탁상전화를',1,true) and night.message:find('관찰해보세요',1,true))
 local early=second.call(p,'store',nil,night.state.version)
 assert(not early.ok and early.message:find('탁상전화를 관찰',1,true))
 r=step(second,p,night,'observe') assert(r.message:find('벨 그림',1,true) and not r.message:find('뚜껑',1,true))
 r=step(second,p,r,'hold')
 local held=r.pending[1].id
 for _=1,2 do r=step(second,p,r,'next') r=step(second,p,r,'start') r=step(second,p,r,'decline') end
 r=step(second,p,r,'next') assert(r.pending[1].ready)
 r=step(second,p,r,'pendingPrepare',held) r=step(second,p,r,'pendingDisplay',held)
 local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
 local _,_,ledger=Codec.decode(book.source,book.rules)
 assert(#ledger.instances.records==1 and ledger.instances.records[1].item=='deskPhone' and ledger.instances.records[1].id==held)
 second.leave(p)
end
print('Phone observation, choices and individual exhibition cross both synthetic servers')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
