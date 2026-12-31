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
local function server(path, codec)
 local added, removed, remote, handler, messages = nil, nil, nil, nil, {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function(_,f) removed=f end},GetPlayers=function() return {} end}
 local guid = 0
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return false end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end}}
 local position=setmetatable({}, {__sub=function() return {Magnitude=0} end})
 local part={Position=position,IsA=function(_,kind) return kind=="BasePart" end}
 local workspace={FindFirstChild=function() return {FindFirstChild=function() return part end} end}
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return (name == "ReviewEnvelope" or name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fixture(path),{environment=env})()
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
local active=server('src/server/CurioInstanceActive.server.luau',Codec)
local recovery=server('src/server/CurioInstanceRecovery.server.luau',Codec)
local id=100000
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,item in {'musicBox','pocketWatch','paperLantern'} do for _,day in {2,3} do
  id+=1 local key='player_'..id
  local state=Rules.newState(true) state.itemId=item state.future={nested='keep'}
  local trial={status='active',day=day,customers=0,sales=0,future='keep'}
  records[key]=assert(Codec.encode(state,trial,Rules,nil,Codec.freshLedger()))
  local p=first.join(id) local r=first.call(p,'get')
  r=first.call(p,'start',nil,r.state.version)
  local clue=day==2 and 'mark' or 'repair'
  local other=day==2 and 'repair' or 'mark'
  local function answer(c,correct)
   local ans=c=='repair' and (correct and '3' or '1') or (item~='pocketWatch' and (correct and 'dot-diamond-dot' or 'dot-dot-diamond') or (correct and 'star' or 'circle'))
   r=first.call(p,'answer',{clue=c,answer=ans},r.state.version)
  end
  assert(r.ok and r.trial.request.clue==clue and not r.trial.request.done)
  answer(clue,false) assert(r.ok and not r.trial.request.done and not r.state.discovered[clue])
  answer(other,true) assert(r.ok and not r.trial.request.done and r.state.discovered[other])
  answer(clue,true) assert(r.ok and r.trial.request.done and r.state.discovered[clue] and r.state.money==1000)
  assert(r.message=='손님: 찾아 줘서 고마워요.')
  local duplicate=first.call(p,'answer',{clue=clue,answer='3'},r.state.version)
  assert(not duplicate.ok and duplicate.state.version==r.state.version and duplicate.trial.request.done)
  local stored=clone(records[key]) stored.futureOuter={keep=true}
  local t,pr,l,token,tombs,issued,request=Codec.decode(stored,Rules)
  local encoded=assert(Codec.encode(t,pr,Rules,stored,l,token,false,tombs,issued,request))
  assert(encoded.futureOuter.keep and not V11Codec.decode(encoded,Rules),'unknown outer field survives and older codec fails closed')
  local stale=first.call(p,'answer',{clue=clue,answer='3'},r.state.version-1)
  assert(not stale.ok and stale.state.version==r.state.version)
  first.leave(p) p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.trial.request.done and r.state.future.nested=='keep' and r.trial.future=='keep')
  r=second.call(p,'decline',nil,r.state.version) assert(r.ok and not r.trial.request)
  r=second.call(p,'next',nil,r.state.version) assert(r.ok and not r.trial.request)
  second.leave(p)
 end end
end
-- An old in-progress trade with no request/token remains unknown, even if it
-- has an existing discovery: do not manufacture completion from history.
id+=1 local key='player_'..id
local old=Rules.newState(false) old.discovered.mark=true old.future={keep=true}
records[key]=assert(Codec.encode(old,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
local p=active.join(id) local oldResult=active.call(p,'get')
assert(oldResult.ok and not oldResult.storyToken and not oldResult.trial.request and oldResult.state.future.keep)
local dup=active.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},oldResult.state.version)
assert(not dup.ok and not dup.trial.request and dup.state.discovered.mark)
active.leave(p)
-- If a confirmed request predates this implementation but the requested
-- clue is already found, do not interpret disclosure or an answer replay as
-- explicit reconfirmation; the existing controls cannot perform it.
id+=1 key='player_'..id
local prefound=Rules.newState(false) prefound.discovered.mark=true
records[key]=assert(Codec.encode(prefound,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger(),'same-trade',false,{}, {}, {clue='mark',done=false,token='same-trade'}))
p=active.join(id) local pending=active.call(p,'get')
assert(pending.ok and pending.trial.request and not pending.trial.request.done)
pending=active.call(p,'disclose','mark',pending.state.version)
assert(pending.ok and not pending.trial.request.done)
local replay=active.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},pending.state.version)
assert(not replay.ok and not replay.trial.request.done)
active.leave(p)
-- Uncertain commit: a lost answer must be read from durable state on rejoin.
id+=1 key='player_'..id
local waiting=Rules.newState(true)
records[key]=assert(Codec.encode(waiting,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
p=active.join(id) local r=active.call(p,'get') r=active.call(p,'start',nil,r.state.version)
mode='lost' local lost=active.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},r.state.version) mode='normal'
assert(not lost.ok and not lost.state)
active.leave(p) p=recovery.join(id) r=recovery.call(p,'get')
assert(r.ok and r.trial.request.done and r.state.discovered.mark)
recovery.leave(p)
-- A competing writer must fail closed; the confirmed local request cannot
-- overwrite even an unknown field in the durable snapshot.
id+=1 key='player_'..id
records[key]=assert(Codec.encode(Rules.newState(true),{status='active',day=3,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
p=active.join(id) r=active.call(p,'get') r=active.call(p,'start',nil,r.state.version)
mode='during' during=function() records[key].futureOuter={keep='external'} end
local conflict=active.call(p,'answer',{clue='repair',answer='3'},r.state.version) mode='normal' during=nil
assert(not conflict.ok and not conflict.state and records[key].futureOuter.keep=='external')
active.leave(p) p=recovery.join(id) r=recovery.call(p,'get')
assert(r.ok and not r.trial.request.done and not r.state.discovered.repair)
recovery.leave(p)
-- A different player never receives another player's request state.
local otherId=id+1 local otherKey='player_'..otherId
records[otherKey]=assert(Codec.encode(Rules.newState(true),{status='active',day=1,customers=0,sales=0,request={clue='mark',done=true}},Rules,nil,Codec.freshLedger()))
local other=active.join(otherId) local otherResult=active.call(other,'get')
assert(otherResult.ok and not otherResult.trial.request)
local existing=active.join(id) local existingResult=active.call(existing,'get')
assert(existingResult.ok and existingResult.trial.request and not existingResult.trial.request.done)
otherResult=active.call(other,'start',nil,otherResult.state.version)
assert(otherResult.ok and not otherResult.trial.request and records[otherKey]~=records[key])
assert(active.call(existing,'get').trial.request.clue=='repair')
active.leave(other) active.leave(existing)
-- Explicit reconfirmation uses the same saved token and version and changes
-- neither price nor ownership; malformed, stale or repeated requests fail.
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,item in {'musicBox','pocketWatch','paperLantern'} do for _,day in {2,3} do
  id+=1 key='player_'..id local clue=day==2 and 'mark' or 'repair' local wrong=day==2 and 'repair' or 'mark'
  local s=Rules.newState(false) s.itemId=item s.discovered[clue]=true s.future={keep='yes'}
  local token='reconfirm-'..id
  records[key]=assert(Codec.encode(s,{status='active',day=day,customers=0,sales=0},Rules,nil,Codec.freshLedger(),token,false,{}, {},{clue=clue,done=false,token=token}))
  p=first.join(id) r=first.call(p,'get') local version=r.state.version local price=Rules.priceInfo(r.state).expected
  assert(r.trial.request.token==token and not r.trial.request.done)
  for _,invalid in {{clue=wrong,token=token},{clue=clue,token='old-token'},{clue=clue}} do
   local bad=first.call(p,'reconfirmRequest',invalid,version)
   assert(not bad.ok and bad.state.version==version and not bad.trial.request.done)
  end
  local stale=first.call(p,'reconfirmRequest',{clue=clue,token=token},version+1)
  assert(not stale.ok and stale.state.version==version and not stale.trial.request.done)
  r=first.call(p,'reconfirmRequest',{clue=clue,token=token},version)
  assert(r.ok and r.trial.request.done and r.state.version==version+1 and r.state.money==1000 and not r.state.owned)
  assert(Rules.priceInfo(r.state).expected==price and r.state.future.keep=='yes')
  local repeatResult=first.call(p,'reconfirmRequest',{clue=clue,token=token},r.state.version)
  assert(not repeatResult.ok and repeatResult.state.version==r.state.version and repeatResult.trial.request.done)
  first.leave(p) p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.trial.request.done and r.trial.request.token==token and r.state.future.keep=='yes')
  r=second.call(p,'decline',nil,r.state.version) r=second.call(p,'next',nil,r.state.version)
  r=second.call(p,'start',nil,r.state.version)
  local old=second.call(p,'reconfirmRequest',{clue=clue,token=token},r.state.version)
  assert(not old.ok and not old.trial.request.done and old.trial.request.token~=token)
  second.leave(p)
 end end
end
-- The old/no-token path cannot authorize a reconfirmation.
id+=1 key='player_'..id local oldNoToken=Rules.newState(false) oldNoToken.discovered.mark=true
records[key]=assert(Codec.encode(oldNoToken,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
p=active.join(id) r=active.call(p,'get') local bad=active.call(p,'reconfirmRequest',{clue='mark',token='invented'},r.state.version)
assert(not bad.ok and not bad.trial.request and bad.state.version==r.state.version) active.leave(p)
id+=1 key='player_'..id local notFound=Rules.newState(false)
records[key]=assert(Codec.encode(notFound,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger(),'valid-token',false,{}, {},{clue='mark',done=false,token='valid-token'}))
p=active.join(id) r=active.call(p,'get')
bad=active.call(p,'reconfirmRequest',{clue='mark',token='valid-token'},r.state.version)
assert(not bad.ok and not bad.trial.request.done and not bad.state.discovered.mark)
active.leave(p)
-- Both sessions are live: a token from a different player cannot complete
-- this player's request or mutate the other player's saved record.
id+=1 local firstKey='player_'..id local firstId=id
id+=1 local secondKey='player_'..id local secondId=id
for _,entry in {{firstKey,'own-a'},{secondKey,'own-b'}} do
 local s=Rules.newState(false) s.discovered.mark=true
 records[entry[1]]=assert(Codec.encode(s,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger(),entry[2],false,{}, {},{clue='mark',done=false,token=entry[2]}))
end
local pa,pb=active.join(firstId),active.join(secondId)
local ra,rb=active.call(pa,'get'),active.call(pb,'get')
local impersonate=active.call(pa,'reconfirmRequest',{clue='mark',token=rb.trial.request.token},ra.state.version)
assert(not impersonate.ok and not impersonate.trial.request.done and not active.call(pb,'get').trial.request.done)
ra=active.call(pa,'reconfirmRequest',{clue='mark',token=ra.trial.request.token},ra.state.version)
assert(ra.ok and ra.trial.request.done and not active.call(pb,'get').trial.request.done)
active.leave(pa) active.leave(pb)
-- Actual server's storage doubles test failure before write, conflict, and
-- a committed response loss across the active/recovery implementations.
for _,failure in {'before','during','lost'} do
 id+=1 key='player_'..id local s=Rules.newState(false) s.discovered.repair=true
 local token='failure-'..id
 records[key]=assert(Codec.encode(s,{status='active',day=3,customers=0,sales=0},Rules,nil,Codec.freshLedger(),token,false,{}, {},{clue='repair',done=false,token=token}))
 p=active.join(id) r=active.call(p,'get') mode=failure
 if failure=='during' then during=function() records[key].external={keep=true} end end
 local response=active.call(p,'reconfirmRequest',{clue='repair',token=token},r.state.version)
 mode='normal' during=nil assert(not response.ok and not response.state)
 active.leave(p) p=recovery.join(id) r=recovery.call(p,'get')
 assert(r.ok and r.trial.request.done==(failure=='lost'))
 if failure=='during' then assert(records[key].external.keep) end
 recovery.leave(p)
end
print('Request completion fixture: 2 servers, 3 items, day 2/3, wrong/other/correct, legacy and uncertain commit passed')
print('Request reconfirmation: token/version checks, cross recovery, prewrite failure, conflict and lost response passed')

-- Fixture-only amount values below are inherited from the existing rule calculation,
-- not proposed prices for the new item. No fixture source is used by the shipped project.
for _,first in {active,recovery} do
 local second = first == active and recovery or active
 for _,outcome in {"display", "general", "collector"} do
  id+=1 local key='player_'..id
  local s=Rules.newState(true) s.itemId='paperLantern' s.future={nested='trade'} s.displayed=nil
  records[key]=assert(Codec.encode(s,{status='active',day=2,customers=0,sales=0,future='trial'},Rules,nil,Codec.freshLedger()))
  records[key].futureOuter={keep='wrapper'}
  local p=first.join(id) local witness=first.join(id+1000000)
  local w=first.call(witness,'get') local r=first.call(p,'get')
  assert(r.ok and r.state.displayed==nil)
  r=first.call(p,'start',nil,r.state.version) assert(r.ok and r.storyToken)
  local token=r.storyToken
  r=first.call(p,'answer',{clue='mark',answer='dot-dot-diamond'},r.state.version)
  assert(r.ok and not r.state.discovered.mark and not r.trial.request.done)
  r=first.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},r.state.version)
  assert(r.ok and r.state.discovered.mark and r.trial.request.done and r.trial.request.token==token, tostring(r.message))
  r=first.call(p,'answer',{clue='repair',answer='3'},r.state.version) assert(r.ok and r.state.discovered.repair)
  r=first.call(p,'disclose','mark',r.state.version) assert(r.ok)
  r=first.call(p,'disclose','repair',r.state.version) assert(r.ok)
  local old=r.state.version
  r=first.call(p,'negotiate',nil,old) assert(r.ok)
  assert(not first.call(p,'negotiate',nil,old).ok)
  r=first.call(p,'offer',350,r.state.version) assert(r.ok and r.state.owned)
  r=first.call(p,'observe',nil,r.state.version) assert(r.ok)
  r=first.call(p,'store',nil,r.state.version) assert(r.ok)
  first.leave(p) p=second.join(id) r=second.call(p,'get')
  assert(r.ok and r.state.itemId=='paperLantern' and r.state.phase=='sell' and r.state.future.nested=='trade' and r.trial.future=='trial')
  if outcome=='display' then r=second.call(p,'display',nil,r.state.version)
  else r=second.call(p,'sell',outcome,r.state.version) end
  assert(r.ok and r.state.result==outcome)
  local t,trial,ledger=Codec.decode(records[key],Rules)
  assert(t and t.future.nested=='trade' and trial.future=='trial' and serde.encode('json', records[key]):find('wrapper',1,true))
  if outcome=='display' then
   assert(t.displayed==nil and ledger.historyUnknown and ledger.instances.records[1].item=='paperLantern')
   second.send(p,'show',r.state.version)
  else assert(trial.sales==1) end
  assert(first.call(witness,'get').state.version==w.state.version)
  first.leave(witness) second.leave(p)
 end
end
print('Sprint 6 fixture: paper lantern inspect, disclosure, trade, active/recovery and exhibition passed')
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,failure in {'before','lost','conflict','retry'} do
  id+=1 local key='player_'..id local s=Rules.newState(true) s.itemId='paperLantern' s.future={keep='legacy'}
  records[key]=assert(Codec.encode(s,{status='active',day=2,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
  local p=first.join(id) local r=first.call(p,'get') r=first.call(p,'start',nil,r.state.version) assert(r.ok)
  local stale=second.join(id) local staleState=second.call(stale,'get') assert(staleState.ok)
  local v=r.state.version
  if failure=='conflict' then
   local won=second.call(stale,'answer',{clue='mark',answer='dot-diamond-dot'},v) assert(won.ok)
   r=first.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},v) assert(not r.ok)
  else
   mode=failure
   r=first.call(p,'answer',{clue='mark',answer='dot-diamond-dot'},v)
   mode='normal'
   assert(r.ok==(failure=='retry'))
  end
  first.leave(p) second.leave(stale) p=second.join(id) r=second.call(p,'get') assert(r.ok and r.state.future.keep=='legacy')
  assert(r.state.discovered.mark==(failure~='before'))
  assert(r.trial.request.done==(failure~='before'))
  second.leave(p)
 end
end
print('Sprint 6 fixture: new ID prewrite failure, lost response, competing writer and callback retry passed')

-- Legacy data with this previously unknown key or value must be rejected unchanged.
local legacy=Rules.newState(true) legacy.future={nested={paperLantern="someone else"}}
assert(not Codec.decode(legacy,Rules))
assert(not Codec.encode(legacy,{status="legacy"},Rules,legacy,Codec.freshLedger()))
assert(legacy.future.nested.paperLantern=="someone else")
local clean=Rules.newState(true)
local wrapped=assert(Codec.encode(clean,{status="legacy"},Rules,nil,Codec.freshLedger()))
assert(wrapped.format=="curio-sprint6-review-v14" and Codec.decode(wrapped,Rules))
assert(not PreviousCodec.decode(wrapped,Rules))
wrapped.futureOuter={keep=true}
local t,trial,ledger,token,tombs,issued,request=Codec.decode(wrapped,Rules)
local again=assert(Codec.encode(t,trial,Rules,wrapped,ledger,token,false,tombs,issued,request))
assert(again.futureOuter.keep)
print("Review v14 rejects legacy identifier collisions and retains wrapper fields")

local cleanLegacy=Rules.newState(true) cleanLegacy.future={opaque={keep="old"}} cleanLegacy.displayed=nil
local oldTrade,oldTrial,oldLedger=Codec.decode(cleanLegacy,Rules)
assert(oldTrade and oldTrade.displayed==nil and oldTrade.future.opaque.keep=="old" and oldLedger.historyUnknown)
local upgraded=assert(Codec.encode(oldTrade,oldTrial,Rules,cleanLegacy,oldLedger))
local nextTrade,_,nextLedger=Codec.decode(upgraded,Rules)
assert(nextTrade and nextTrade.displayed==nil and nextTrade.future.opaque.keep=="old" and nextLedger.historyUnknown)
print("Review v14 preserves a clean legacy unknown state")
