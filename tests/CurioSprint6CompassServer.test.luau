-- Closed server templates are relaxed only in this in-memory test.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local harness=fs.readFile('tests/CurioSprint6CupServer.test.luau')
local stop=assert(harness:find('local body=[==[',1,true))
local setup=luau.load(harness:sub(1,stop-1)..'\nreturn setup',{environment={require=function(n) return require(n) end}})()
setup=setup:gsub('review/sprint6%-cup%-server/generated/', 'review/sprint6-compass-server/generated/')
local body=[==[
for _,path in {'review/sprint6-compass-server/generated/VersionedActive.server.luau','review/sprint6-compass-server/generated/VersionedRecovery.server.luau'} do
 local calls={}
 local env={game={GetService=function(_,name) table.insert(calls,name) assert(name=='ServerStorage')
  return {WaitForChild=function() return {WaitForChild=function() return 'policy' end} end} end},
  require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end}
 luau.load(fs.readFile(path),{environment=env})() assert(#calls==1)
end
local active=server('review/sprint6-compass-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-compass-server/generated/VersionedRecovery.server.luau',Codec)
local base=Rules.newState(true)
local source=assert(PreviousCodec.encode(base,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
local old={format='curio-phone-price-v17',source=source,entries={},futureOuter={keep='yes'}}
local upgraded=assert(PriceSession.open(old,versions,Rules,PriceFactory,true))
assert(upgraded.wrap(upgraded.source).futureOuter.keep=='yes')
local oldReader=require('../review/sprint6-phone-server/generated/PriceSession')
local previous=oldReader.open(upgraded.wrap(upgraded.source),versions,Rules,PriceFactory,true)
assert(not previous or not Codec.decode(previous.source,previous.rules),'old reader must not decode the new wrapper')
for _,key in {'compass','compassOpen','compassLid','compassNeedle','compassChoice','curio-compass-price-v18'} do
 local collision=clone(old) collision.futureOuter[key]='foreign'
 assert(not PriceSession.open(collision,versions,Rules,PriceFactory,true))
 local nested=clone(old) nested.source.future={keep=key}
 assert(not PriceSession.open(nested,versions,Rules,PriceFactory,true))
 for _,format in {'curio-cup-price-v16','curio-sprint6-price-v15'} do
  local older=clone(nested) older.format=format
  assert(not PriceSession.open(older,versions,Rules,PriceFactory,true))
 end
 local legacy=clone(source) legacy.unknown={keep=key}
 assert(not PriceSession.open(legacy,versions,Rules,PriceFactory,true))
end
assert(not PriceSession.open(old,versions,Rules,PriceFactory,false))
local rules=PriceFactory(versions.v350)
local invalid=rules.newState(true) invalid.itemId='compass' invalid.compassChoice='tell'
assert(not rules.validState(invalid))
invalid.compassChoice=nil invalid.compassLid=true assert(not rules.validState(invalid))
invalid.compassLid=nil invalid.discovered.repair=true assert(not rules.validState(invalid))
local alien=rules.newState(true) alien.compassLid=false assert(not rules.validState(alien))
local function step(s,p,r,a,v)
 local x=s.call(p,a,v,r.state.version) assert(x.ok,a..': '..tostring(x.message)) return x
end
for index,first in {active,recovery} do
 local second=first==active and recovery or active
 local id=970000+index local key='player_'..id
 local initial=Rules.newState(true) initial.future={opaque='keep'}
 records[key]=assert(PreviousCodec.encode(initial,{status='active',day=1,customers=0,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 local p=first.join(id) local r=first.call(p,'get') assert(r.ok)
 r=step(first,p,r,'start') r=step(first,p,r,'decline') selected='compass' r=step(first,p,r,'next') selected=nil
 r=step(first,p,r,'start') assert(r.state.itemId=='compass' and records[key].format=='curio-compass-price-v18')
 assert(not first.call(p,'compassInspect','lid',r.state.version).ok)
 assert(not first.call(p,'compassOpen','forged',r.state.version).ok)
 assert(not first.call(p,'compassChoice','tell',r.state.version).ok)
 local stale=r.state.version r=step(first,p,r,'compassOpen')
 assert(not first.call(p,'compassInspect','lid',stale).ok)
 r=step(first,p,r,'compassInspect','lid')
 assert(not first.call(p,'answer',{clue='mark',answer='different'},r.state.version).ok)
 r=step(first,p,r,'compassInspect','needle')
 r=step(first,p,r,'answer',{clue='mark',answer='same'}) assert(not r.state.discovered.mark)
 r=step(first,p,r,'answer',{clue='mark',answer='different'}) assert(r.state.discovered.mark)
 assert(not first.call(p,'answer',{clue='mark',answer='different'},r.state.version).ok)
 r=step(first,p,r,'compassChoice','tell')
 local saved=serde.encode('json',records[key]) mode='before'
 assert(not first.call(p,'compassChoice','together',r.state.version).ok) mode='normal'
 assert(serde.encode('json',records[key])==saved)
 first.leave(p) p=second.join(id) r=second.call(p,'get') assert(r.ok and r.state.compassChoice=='tell')
 mode='lost' assert(not second.call(p,'compassChoice','together',r.state.version).ok) mode='normal'
 second.leave(p) p=first.join(id) r=first.call(p,'get') assert(r.ok and r.state.compassChoice=='together' and r.state.future.opaque=='keep')
 r=step(first,p,r,'disclose','mark') r=step(first,p,r,'disclose','mark')
 r=step(first,p,r,'negotiate') r=step(first,p,r,'offer',333) r=step(first,p,r,'hold') local held=r.pending[1].id
 for _=1,2 do r=step(first,p,r,'next') r=step(first,p,r,'start') r=step(first,p,r,'decline') end
 r=step(first,p,r,'next') assert(r.pending[1].ready)
 first.leave(p) p=second.join(id) r=second.call(p,'get') assert(r.ok)
 r=step(second,p,r,'pendingPrepare',held) r=step(second,p,r,'pendingDisplay',held)
 local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
 local _,_,ledger=Codec.decode(book.source,book.rules)
 assert(#ledger.instances.records==1 and ledger.instances.records[1].item=='compass' and ledger.instances.records[1].id==held)
 second.leave(p)
end
print('Compass server: ordering, collisions, loss and both recovery directions passed')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
