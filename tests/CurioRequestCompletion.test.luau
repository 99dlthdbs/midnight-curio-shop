-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/serde")
local BaseRules = require("../src/shared/CurioRules")
local Rules = luau.load(fs.readFile("src/server/CurioPendingRules.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "rules" end} end}, require=function() return BaseRules end}})()
local Base = require("../src/server/CurioProgressEnvelope")
local Recovery = require("../src/server/CurioRecoveryProgress")
local PendingActions = require("../src/server/CurioPendingActions")
local Persistent = luau.load(fs.readFile("src/server/CurioPersistentEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end}, require=function() return Base end}})()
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
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return (name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fs.readFile(path),{environment=env})()
 return {join=function(id) local p={UserId=id,DisplayName="P"..id,Character={FindFirstChild=function() return part end,FindFirstChildOfClass=function() return {Health=100} end}} added(p) return p end,leave=function(p) removed(p) end,
  call=function(p,a,v,version) now+=3 return remote.OnServerInvoke(p,a,v,version) end,
  send=function(p,a,version) now+=2 handler(p,a,version) end, messages=messages}
end
local InstanceCodec = luau.load(fs.readFile("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end}, require=function() return Persistent end}})()
local V5Codec = luau.load(fs.readFile("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "instance" end} end}, require=function() return InstanceCodec end}})()
local V6Codec = luau.load(fs.readFile("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v5" end} end}, require=function() return V5Codec end}})()
local V7Codec = luau.load(fs.readFile("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v6" end} end}, require=function() return V6Codec end}})()
local V8Codec = luau.load(fs.readFile("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v7" end} end}, require=function() return V7Codec end}})()
local V9Codec = luau.load(fs.readFile("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v8" end} end}, require=function() return V8Codec end}})()
local V10Codec = luau.load(fs.readFile("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v9" end} end}, require=function() return V9Codec end}})()
local V11Codec = luau.load(fs.readFile("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v10" end} end}, require=function() return V10Codec end}})()
local Codec = luau.load(fs.readFile("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v11" end} end}, require=function() return V11Codec end}})()
local active=server('src/server/CurioInstanceActive.server.luau',Codec)
local recovery=server('src/server/CurioInstanceRecovery.server.luau',Codec)
local id=100000
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,item in {'musicBox','pocketWatch'} do for _,day in {2,3} do
  id+=1 local key='player_'..id
  local state=Rules.newState(true) state.itemId=item state.future={nested='keep'}
  local trial={status='active',day=day,customers=0,sales=0,future='keep'}
  records[key]=assert(Codec.encode(state,trial,Rules,nil,Codec.freshLedger()))
  local p=first.join(id) local r=first.call(p,'get')
  r=first.call(p,'start',nil,r.state.version)
  local clue=day==2 and 'mark' or 'repair'
  local other=day==2 and 'repair' or 'mark'
  local function answer(c,correct)
   local ans=c=='repair' and (correct and '3' or '1') or (item=='musicBox' and (correct and 'dot-diamond-dot' or 'dot-dot-diamond') or (correct and 'star' or 'circle'))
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
print('Request completion: 2 servers, 2 items, day 2/3, wrong/other/correct, legacy and uncertain commit passed')
