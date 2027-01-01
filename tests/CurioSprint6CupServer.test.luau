-- Actual alternate product servers with a fake registry and in-memory store.
-- Source edits below exist only in this Lune process and enable the closed gate.
local fs,luau=require('@lune/fs'),require('@lune/luau')
-- Roblox exposes the callback as write-only; the PR98 read must fail here.
local readOnlyMock=setmetatable({}, {__index=function(_,key) if key=='OnServerInvoke' then error('OnServerInvoke is write-only') end end})
local oldRead=luau.load('return remote.OnServerInvoke',{environment={remote=readOnlyMock}})
assert(not pcall(oldRead),'a callback property read must fail')
local fixture=fs.readFile('tests/CurioSprint6DurableAdapter.test.luau')
local anchor='local active=server("src/server/sprint6/durable/ProductionActive.server.luau",Codec)'
local at=assert(fixture:find(anchor,1,true))
local setup=fixture:sub(1,at-1)
local function once(old,new)
 local i=assert(setup:find(old,1,true),old)
 setup=setup:sub(1,i-1)..new..setup:sub(i+#old)
end
once(' local s=fs.readFile(path)', ' local generated="review/sprint6-cup-server/generated/"..path:match("([^/]+)$")\n if fs.isFile(generated) then return (fs.readFile(generated):gsub(\':WaitForChild%("Sprint6Modules"%)\', "")) end\n local s=fs.readFile(path)')
once('local function server(path, codec)', [[local PriceSession=require('../review/sprint6-cup-server/generated/PriceSession')
local PriceView=require('../src/server/sprint6/versioned/PriceView')
local PriceFactory=luau.load(fs.readFile('review/sprint6-cup-server/generated/PriceRulesFactory.luau'))()
local current='v350'
local versions={v300={base=300,mark=20,repair=-20,general=350,collector=500},v350={base=350,mark=20,repair=-20,general=350,collector=500},v400={base=400,mark=20,repair=-20,general=420,collector=600}}
local registry={versions=function() return clone(versions) end,issue=function() return current end,trustedStoreProvenance=function() return true end}
local function server(path, codec)]])
once('assert(child=="ProductionPolicy") return child','return child')
once('local added, removed, remote, handler, messages = nil, nil, nil, nil, {}', 'local added, removed, remote, handler, messages, callback, assignments = nil, nil, nil, nil, {}, nil, 0')
once('if kind == "RemoteFunction" then remote={} return remote end', [[if kind == "RemoteFunction" then
   remote=setmetatable({}, {__index=function(_,key) if key=="OnServerInvoke" then error("OnServerInvoke is write-only") end end,
    __newindex=function(t,key,value) if key=="OnServerInvoke" then assignments+=1 callback=value else rawset(t,key,value) end end})
   return remote
  end]])
once('luau.load(candidate,{environment=env})()\n return {join=', 'luau.load(candidate,{environment=env})()\n assert(type(callback)=="function" and assignments==1, "callback must be assigned exactly once")\n return {join=')
once('now+=3 return remote.OnServerInvoke(p,a,v,version)', 'now+=3 return callback(p,a,v,version)')
once('require=function(name) return name == "ProductionPolicy"', 'require=function(name) return name=="PriceSession" and PriceSession or name=="PriceRulesFactory" and PriceFactory or name=="PriceRegistry" and registry or name == "ProductionPolicy"')
local body=[==[
-- Real templates stop before storage even if all policy flags are forged true.
for _,path in {'review/sprint6-cup-server/generated/VersionedActive.server.luau','review/sprint6-cup-server/generated/VersionedRecovery.server.luau'} do
 local calls={}
 local env={game={GetService=function(_,name)
  table.insert(calls,name) assert(name=='ServerStorage','unexpected storage access')
  return {WaitForChild=function() return {WaitForChild=function() return 'policy' end} end}
 end},require=function() return {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end} end}
 luau.load(fs.readFile(path),{environment=env})()
 assert(#calls==1 and calls[1]=='ServerStorage')
end
local defaultRegistry=require('../src/server/sprint6/versioned/PriceRegistry')
assert(defaultRegistry.issue()==nil and next(defaultRegistry.versions())==nil and defaultRegistry.trustedStoreProvenance()==false)
local missing,empty=PriceView.read({state={version=1},prices={revision=2,current={expected=350}}}) assert(not missing and next(empty)==nil)
assert(PriceView.saleLabel('판매',nil,'general')=='판매\n가격 확인 안 됨')
assert(not PriceSession.open(nil,versions,Rules,PriceFactory,false))
local active=server('review/sprint6-cup-server/generated/VersionedActive.server.luau',Codec)
local recovery=server('review/sprint6-cup-server/generated/VersionedRecovery.server.luau',Codec)
local function call(s,p,a,v,r) local x=s.call(p,a,v,r.state.version) assert(x.ok,a..': '..tostring(x.message)); return x end
local cupSnapshot, lanternSnapshot
for i,item in {'musicBox','pocketWatch','paperLantern','teaCup'} do
 for j,first in {active,recovery} do
  local second=first==active and recovery or active
  local id=300000+i*10+j local key='player_'..id
  local initial=Rules.newState(true) initial.itemId=(item=='paperLantern' or item=='teaCup') and 'musicBox' or item
  initial.future={keep='original'}
  local trial={status='active',day=1,customers=2,sales=0,future='trial'}
  records[key]=assert(PreviousCodec.encode(initial,trial,Rules,nil,PreviousCodec.freshLedger()))
  records[key].opaque={keep=true}
  local p=first.join(id) local r=first.call(p,'get') assert(r.ok)
  if item=='paperLantern' or item=='teaCup' then
   r=call(first,p,'start',nil,r) r=call(first,p,'decline',nil,r)
   selected=item r=call(first,p,'next',nil,r) selected=nil
   -- This transition has advanced to day 2; use restart for a clean day-1 fixture.
  end
  current='v350'
  r=call(first,p,'start',nil,r)
  local token=r.state.curioPriceRef assert(token and records[key].format=='curio-cup-price-v16')
  local shown=PriceView.read(r) assert(shown and shown.expected==350 and shown.general==350)
  local markAnswer=item=='teaCup' and 'crack' or item=='pocketWatch' and 'star' or 'dot-diamond-dot'
  r=call(first,p,'answer',{clue='mark',answer=markAnswer},r)
  if item=='paperLantern' and j==1 then lanternSnapshot=clone(records[key]) end
  if item=='teaCup' then
   local revision=r.state.version
   assert(not first.call(p,'answer',{clue='repair',answer='holds'},revision).ok)
   assert(not first.call(p,'cupPour','forged',revision).ok)
   r=call(first,p,'cupPour',nil,r) assert(r.state.cupWater)
   r=call(first,p,'answer',{clue='repair',answer='leaks'},r)
   assert(not r.state.discovered.repair and r.state.appraisalMistakes==1)
   r=call(first,p,'answer',{clue='repair',answer='holds'},r)
   assert(r.state.discovered.repair and r.message:find('음용 안전',1,true))
   assert(not first.call(p,'answer',{clue='repair',answer='holds'},r.state.version).ok)
   if j==1 then cupSnapshot=clone(records[key]) end
  end
  r=call(first,p,'disclose','mark',r) shown=PriceView.read(r) assert(shown and shown.expected==370)
  r=call(first,p,'disclose','mark',r) shown=PriceView.read(r) assert(shown and shown.expected==350)
  assert(#records[key].entries>=1 and records[key].entries[#records[key].entries].version=='v350')
  assert(not PreviousCodec.decode(records[key],Rules) and not Codec.decode(records[key],Rules))
  r=call(first,p,'negotiate',nil,r) r=call(first,p,'offer',333,r)
  assert(r.state.purchasePrice==333)
  r=call(first,p,'hold',nil,r) local held=r.pending[1] assert(held.origin.curioPriceRef==token)
  if i==1 and j==1 then
   local before=clone(records[key]) local corrupted=clone(before)
   table.insert(corrupted.entries,{token='forged-other',version='v300',values=clone(versions.v300),retired=false})
   local function change(v)
    if type(v)~='table' then return false end
    if type(v.pending)=='table' and type(v.pending.records)=='table' and v.pending.records[1] then
     v.pending.records[1].trade.curioPriceRef='forged-other' return true
    end
    for _,nested in v do if change(nested) then return true end end
    return false
   end
   assert(change(corrupted.source)) records[key]=corrupted
   local other=second.join(id) assert(not second.call(other,'get').ok) second.leave(other)
   records[key]=before
  end
  -- A restart or day transition makes held items ready.
  if r.trial.customers~=3 then
   for _=1,2 do r=call(first,p,'next',nil,r); r=call(first,p,'start',nil,r); r=call(first,p,'decline',nil,r) end
  end
  r=call(first,p,'next',nil,r) assert(r.pending[1].ready)
  local heldId=r.pending[1].id
  first.leave(p) current='v400' p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.pending[1].origin.purchasePrice==333 and r.state.future.keep=='original')
  if item=='teaCup' then assert(r.pending[1].trade.cupWater and r.pending[1].trade.discovered.repair) end
  local _, pendingView=PriceView.read(r) assert(pendingView[heldId] and pendingView[heldId].general==350 and pendingView[heldId].collector==500)
  r=call(second,p,'pendingPrepare',heldId,r)
  r=call(second,p,'pendingDisplay',heldId,r)
  assert(#r.pending==0)
  second.leave(p) p=first.join(id) r=first.call(p,'get') assert(r.ok)
  local book=assert(PriceSession.open(records[key],versions,Rules,PriceFactory,true))
  local state,_,ledger,_,_,issued=Codec.decode(book.source,book.rules)
  assert(state and ledger.instances.records[1].item==item)
  assert(Codec.findVerified(issued,ledger.instances.records[1],book.rules,state.version))
  r=call(first,p,'start',nil,r)
  assert(records[key].entries[#records[key].entries].version=='v400')
  local nowPrice=PriceView.read(r) assert(nowPrice and nowPrice.expected==400 and nowPrice.general==420 and nowPrice.collector==600)
  r=call(first,p,'negotiate',nil,r) r=call(first,p,'offer',380,r)
  assert(r.state.purchasePrice==380)
  assert(records[key].opaque==nil and records[key].source~=nil) -- legacy opaque stays nested, not overwritten
  first.leave(p)
 end
end
-- A held old sale must use its own sale policy even after the current policy changes.
do
 local id=399999 local key='player_'..id
 local state=Rules.newState(true) state.itemId='musicBox'
 records[key]=assert(PreviousCodec.encode(state,{status='active',day=1,customers=2,sales=0},Rules,nil,PreviousCodec.freshLedger()))
 current='v350' local p=active.join(id) local r=active.call(p,'get')
 r=call(active,p,'start',nil,r) r=call(active,p,'negotiate',nil,r) r=call(active,p,'offer',333,r)
 r=call(active,p,'hold',nil,r) local idHeld=r.pending[1].id r=call(active,p,'next',nil,r)
 active.leave(p) current='v400' p=recovery.join(id) r=recovery.call(p,'get') assert(r.ok)
 r=call(recovery,p,'pendingPrepare',idHeld,r) r=call(recovery,p,'pendingSellGeneral',idHeld,r)
 assert(r.state.money==1017, 'old sale must use synthetic v350 payout of 350')
 recovery.leave(p)
end
-- A policy name cannot be reused for a different amount and unknown versions fail closed.
local function seed(id)
 local state=Rules.newState(true) state.future={opaque='keep'}
 local trial={status='active',day=1,customers=0,sales=0}
 records['player_'..id]=assert(PreviousCodec.encode(state,trial,Rules,nil,PreviousCodec.freshLedger()))
 records['player_'..id].external={preserve=true}
end
for i,failure in {'before','lost','conflict','retry'} do
 local id=400000+i local key='player_'..id seed(id)
 local owner=active.join(id) local r=active.call(owner,'get') assert(r.ok)
 local before=serde.encode('json',records[key])
 current='v350'
 if failure=='conflict' then mode='during' during=function() records[key].concurrent={keep=true} end else mode=failure end
 local result=active.call(owner,'start',nil,r.state.version)
 mode='normal' during=nil
 if failure=='retry' then assert(result.ok) else assert(not result.ok) end
 if failure=='before' then assert(serde.encode('json',records[key])==before) end
 if failure=='conflict' then assert(records[key].concurrent.keep) end
 active.leave(owner) owner=recovery.join(id) local reread=recovery.call(owner,'get') assert(reread.ok)
 if failure=='lost' or failure=='retry' then
  assert(reread.state.phase=='inspect' and #records[key].entries==1)
  assert(not recovery.call(owner,'start',nil,reread.state.version).ok)
  assert(#records[key].entries==1)
 else assert(reread.state.phase=='waiting') end
 recovery.leave(owner)
end
-- No approved issuance: the request cannot create a versioned transaction or write.
seed(499999) local noPolicy=active.join(499999) local unstarted=active.call(noPolicy,'get') assert(unstarted.ok)
local beforeNoPolicy=serde.encode('json',records.player_499999) current=nil
assert(not active.call(noPolicy,'start',nil,unstarted.state.version).ok)
assert(serde.encode('json',records.player_499999)==beforeNoPolicy)
active.leave(noPolicy) current='v350'
-- Two clients never share a token ledger or a write; stale sessions reject competing writes.
seed(500001) seed(500002)
local a1=active.join(500001) local a2=recovery.join(500001) local other=active.join(500002)
local r1=active.call(a1,'get') local r2=recovery.call(a2,'get') local r3=active.call(other,'get')
assert(active.call(a1,'start',nil,r1.state.version).ok)
assert(not recovery.call(a2,'start',nil,r2.state.version).ok)
assert(active.call(other,'start',nil,r3.state.version).ok)
assert(#records.player_500001.entries==1 and #records.player_500002.entries==1)
assert(records.player_500001.entries[1].token~=records.player_500002.entries[1].token)
active.leave(a1) recovery.leave(a2) active.leave(other)
-- Reject altered definitions and forged metadata without mutating the stored snapshot.
local stored=clone(records.player_500001)
local invalidCup=clone(assert(cupSnapshot))
local function stripCupWater(value)
 if type(value)~='table' then return end
 if value.itemId=='teaCup' and type(value.discovered)=='table' and value.discovered.repair then value.cupWater=nil end
 for _,v in value do stripCupWater(v) end
end
stripCupWater(invalidCup.source)
records.player_610001=invalidCup
local badCup=active.join(610001) assert(not active.call(badCup,'get').ok) active.leave(badCup)
-- A v15 candidate is accepted only if new names/marker are absent throughout.
local oldV15=clone(stored) oldV15.format='curio-sprint6-price-v15'
oldV15.unknown={nested='preserved'}
local lanternV15=clone(assert(lanternSnapshot)) lanternV15.format='curio-sprint6-price-v15'
local lanternBook=assert(PriceSession.open(lanternV15,versions,Rules,PriceFactory,true))
local oldLanternTrade=assert(Codec.decode(lanternBook.source,lanternBook.rules))
assert(oldLanternTrade.itemId=='paperLantern' and oldLanternTrade.discovered.mark)
local migrated=assert(PriceSession.open(oldV15,versions,Rules,PriceFactory,true))
local upgraded=assert(migrated.wrap(migrated.source))
assert(upgraded.format=='curio-cup-price-v16' and upgraded.unknown.nested=='preserved')
assert(oldV15.format=='curio-sprint6-price-v15')
for _,bad in {'teaCup','cupWater','curio-cup-price-v16'} do
 local collision=clone(oldV15) collision.unknown={nested={[bad]='keep'}}
 assert(not PriceSession.open(collision,versions,Rules,PriceFactory,true))
 assert(collision.unknown.nested[bad]=='keep')
end
local nestedOld=clone(oldV15.source) nestedOld.future={value='curio-sprint6-price-v15'}
assert(not PriceSession.open(nestedOld,versions,Rules,PriceFactory,true))
assert(not PriceSession.open(oldV15,versions,Rules,PriceFactory,false))
versions.v350.base=400
local denied=active.join(500001) assert(not active.call(denied,'get').ok) active.leave(denied)
assert(serde.encode('json',records.player_500001)==serde.encode('json',stored))
versions.v350.base=350
local function deny(raw)
 records.player_600001=clone(raw) local before=serde.encode('json',records.player_600001)
 local p=active.join(600001) assert(not active.call(p,'get').ok) active.leave(p)
 assert(serde.encode('json',records.player_600001)==before)
end
local unknown=clone(stored) unknown.entries[1].version='unknown' deny(unknown)
local altered=clone(stored) altered.entries[1].values.base=400 deny(altered)
local duplicate=clone(stored) table.insert(duplicate.entries,clone(duplicate.entries[1])) deny(duplicate)
local forged=clone(stored)
local function rewrite(v)
 if type(v)~='table' then return end
 for k,x in v do if k=='curioPriceRef' then v[k]='forged' else rewrite(x) end end
end
rewrite(forged.source) deny(forged)
local stripped=clone(stored)
local function strip(v)
 if type(v)~='table' then return end
 for k,x in v do if k=='curioPriceRef' then v[k]=nil else strip(x) end end
end
strip(stripped.source) deny(stripped)
-- Demonstrate the trust boundary: a storage writer that changes both data and
-- retirement metadata can make an unversioned record look legacy. The real
-- registry therefore denies trusted provenance and both servers stay blocked.
local compound=clone(stripped) compound.entries[1].retired=true
local fakeBook=assert(PriceSession.open(compound,versions,Rules,PriceFactory,true))
assert(Codec.decode(fakeBook.source,fakeBook.rules), 'fixture demonstrates need for trusted writers')
local old=Rules.newState(true) old.curioPriceRef={unknown='preserve'}
local foreign=assert(PreviousCodec.encode(old,{status='legacy'},Rules,nil,PreviousCodec.freshLedger())) deny(foreign)
local unknownLantern=Rules.newState(true) unknownLantern.itemId='paperLantern'
local oldLantern=assert(Codec.encode(unknownLantern,{status='active',day=1,customers=0,sales=0},Rules,nil,Codec.freshLedger())) deny(oldLantern)
-- Unknown envelope and entry fields survive a new atomic write.
local preserved=clone(stored) preserved.futureOuter={data='keep'} preserved.entries[1].future='keep'
records.player_600002=preserved local p=active.join(600002) local r=active.call(p,'get') assert(r.ok)
r=call(active,p,'negotiate',nil,r)
assert(records.player_600002.futureOuter.data=='keep' and records.player_600002.entries[1].future=='keep')
assert(serde.encode('json',records.player_600002):find('preserve',1,true)) active.leave(p)
print('Versioned candidate: v350 held/issued, v400 next trade, both servers, failure and isolation checks passed in synthetic store')
]==]
luau.load(setup..body,{environment={require=function(n) return require(n) end}})()
