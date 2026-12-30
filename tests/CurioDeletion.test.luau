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
local ceiling, candidateSize
local store={GetAsync=function(_, key) return clone(records[key]) end}
function store:UpdateAsync(key, callback)
 writes+=1
 if mode == "before" then error("before commit") end
 if mode == "during" then during() end
 local out=callback(clone(records[key]))
 if out then candidateSize=#serde.encode("json",out) end
 if mode == "size" and out and candidateSize > ceiling then error("synthetic capacity") end
 if mode == "retry" then out=callback(clone(records[key])) end
 if out then records[key]=clone(out) end
 if mode == "lost" then error("lost response") end
 return clone(records[key])
end
local function server(path, codec)
 local added, removed, remote, handler, messages = nil, nil, nil, nil, {}
 local players={PlayerAdded={Connect=function(_, f) added=f end},PlayerRemoving={Connect=function(_,f) removed=f end},GetPlayers=function() return {} end}
 local guid = 0
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return false end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end,JSONEncode=function(_,v)
  if mode=="measure-fail" then error("synthetic measurement failure") end
  if mode=="measure-equal" then return "same" end
  return serde.encode("json",v)
 end}}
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
local a=server("src/server/CurioInstanceActive.server.luau",Codec)
local r=server("src/server/CurioInstanceRecovery.server.luau",Codec)

local function equal(a,b) if type(a)~=type(b) then return false end if type(a)~="table" then return a==b end for k,v in pairs(a) do if not equal(v,b[k]) then return false end end for k in pairs(b) do if a[k]==nil then return false end end return true end
-- Synthetic provenance for deletion regression fixtures; no legacy data is upgraded in production.
local function seeded(state, trial, ledger, token)
 state.version=1
 local issued={}
 for _,record in ipairs(ledger.instances.records) do
  local original=sell(record.item)
  table.insert(issued,assert(Codec.makeEvidence("direct",record,original,0,Rules)))
 end
 return assert(Codec.encode(state,trial,Rules,nil,ledger,token,false,nil,issued))
end
local scenarios=0
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for _,day in {1,3} do
   for k,case in {"success","before","size","lost","conflict","retry"} do
    scenarios+=1 local id=110000+i*1000+j*100+day*10+k local key="player_"..id
    local ledger=Codec.freshLedger() ledger.historyUnknown=false ledger.pending.daySales=2 ledger.pending.future={unknown="pending"}
    ledger=assert(Codec.record(ledger,item,"chosen")) ledger=assert(Codec.record(ledger,item,"other"))
    ledger.instances.records[1].future={unknown="selected"} ledger.instances.records[2].future={unknown="other"}
    local state=Rules.newState(true) state.displayed=2 state.future={unknown="trade"}
    local trial={status="active",day=day,customers=0,sales=0,future={unknown="trial"}}
    local raw=seeded(state,trial,ledger,nil) raw.future={unknown="wrapper"}
    records[key]=clone(raw) local p=current.join(id) local other=current==a and r or a local stale=other.join(id)
    local witness=other.join(id+10000) local witnessBefore=other.call(witness,"get")
    local before=current.call(p,"get") local count=writes
    assert(not current.call(p,"deleteConfirm",{id="chosen",nonce="forged",requestId="forged"},before.state.version).ok and writes==count)
    local list=current.call(p,"deleteList",nil,before.state.version) assert(list.ok and #list.deleteRecords==2 and writes==count)
    local prepared=current.call(p,"deletePrepare","chosen",before.state.version) assert(prepared.ok and prepared.deleteProposal.count==2 and writes==count)
    local proposal=prepared.deleteProposal
    assert(not current.call(p,"deleteConfirm",{id="other",nonce=proposal.nonce,requestId=proposal.requestId},before.state.version).ok and writes==count)
    current.send(p,"show",before.state.version)
    if case=="conflict" then
      local pre=other.call(stale,"deletePrepare","chosen",1) assert(pre.ok)
      local value={id=pre.deleteProposal.id,nonce=pre.deleteProposal.nonce,requestId=pre.deleteProposal.requestId}
      assert(other.call(stale,"deleteConfirm",value,1).ok)
      assert(not current.call(p,"deleteConfirm",{id=proposal.id,nonce=proposal.nonce,requestId=proposal.requestId},1).ok)
    else
      if case=="size" then ceiling=1 end
      mode=case=="success" and "normal" or case
      local result=current.call(p,"deleteConfirm",{id=proposal.id,nonce=proposal.nonce,requestId=proposal.requestId},1) mode="normal"
      assert(result.ok==(case=="success" or case=="retry"),tostring(result.message))
    end
    local committed=case=="success" or case=="lost" or case=="conflict" or case=="retry"
    current.leave(p) other.leave(stale) p=other.join(id) local restored=other.call(p,"get") assert(restored.ok)
    local saved=records[key]
    if committed then
      assert(saved.format=="curio-progress-envelope-v12" and #saved.source.tombstones==1 and saved.source.tombstones[1].id=="chosen")
      local trade,t,after=Codec.decode(saved,Rules)
      assert(trade.displayed==1 and trade.money==state.money and trade.future.unknown=="trade" and t.day==day and t.customers==0 and t.sales==0 and t.future.unknown=="trial" and after.pending.daySales==2 and after.pending.future.unknown=="pending")
      assert(saved.future.unknown=="wrapper")
      assert(#after.instances.records==1 and after.instances.records[1].id=="other" and after.instances.records[1].future.unknown=="other")
      local n=writes assert(not other.call(p,"deleteConfirm",{id="chosen",nonce=proposal.nonce,requestId=proposal.requestId},restored.state.version).ok and writes==n)
      other.leave(p) saved.source.tombstones[1].requestId=nil p=other.join(id) restored=other.call(p,"get") n=writes
      assert(not other.call(p,"deleteConfirm",{id="chosen",nonce=proposal.nonce,requestId=proposal.requestId},restored.state.version).ok and writes==n)
      local _,_,again=Codec.decode(records[key],Rules) assert(#again.instances.records==1 and again.instances.records[1].id=="other")
    else assert(equal(saved,raw)) end
    local witnessAfter=other.call(witness,"get") assert(witnessAfter.ok and witnessAfter.state.money==witnessBefore.state.money)
    other.leave(p) other.leave(witness)
   end
  end
 end
end
-- Unknown history or inconsistent displayed counts fail closed before a proposal.
for i,current in {a,r} do
 local id=120000+i local l=Codec.freshLedger() l=assert(Codec.record(l,"musicBox","chosen"))
 local state=Rules.newState(true) state.displayed=1
 records["player_"..id]=assert(Codec.encode(state,{status="active",day=1,customers=0,sales=0},Rules,nil,l,nil))
 local p=current.join(id) local before=current.call(p,"get") local n=writes
 assert(not current.call(p,"deletePrepare","chosen",before.state.version).ok and writes==n)
 current.leave(p)
end
print("Deletion candidate:",scenarios,"atomic synthetic cases, retained tombstones, stale replay and unknown history passed")
-- Deleting the final currently public item turns the owner private and reveals no IDs to another player.
for i,current in {a,r} do
 local id=125000+i local key="player_"..id local l=Codec.freshLedger() l.historyUnknown=false
 l=assert(Codec.record(l,"pocketWatch","last"))
 local state=Rules.newState(true) state.displayed=1
 records[key]=seeded(state,{status="active",day=1,customers=0,sales=0},l,nil)
 local p=current.join(id) local viewer=current.join(id+10000) local before=current.call(p,"get")
 current.send(p,"show",before.state.version)
 local shared=current.messages[viewer].items assert(#shared==1 and shared[1].id==nil)
 local prepared=current.call(p,"deletePrepare","last",before.state.version) assert(prepared.ok)
 local q=prepared.deleteProposal local result=current.call(p,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},before.state.version)
 assert(result.ok and #current.messages[viewer].items==0 and not current.messages[p].own)
 current.leave(p) p=current.join(id) local restored=current.call(p,"get")
 assert(restored.ok and #restored.deleted==1 and restored.deleted[1].id=="last" and restored.deleted[1].requestId==q.requestId)
 current.leave(p) current.leave(viewer)
end
-- A tombstoned ID must never be reintroduced, even when the request receipt is absent.
local l=Codec.freshLedger() l.historyUnknown=false
local state=Rules.newState(true) state.displayed=0
local trial={status="active",day=1,customers=0,sales=0}
local base=assert(Codec.encode(state,trial,Rules,nil,l,nil,false,{{id="gone"}}))
local restored,t,ledger,token,tombs=Codec.decode(base,Rules) assert(restored and #tombs==1 and tombs[1].requestId==nil)
ledger=assert(Codec.record(ledger,"musicBox","gone"))
assert(not Codec.encode(restored,t,Rules,base,ledger,token,false,tombs),"tombstoned IDs cannot be reused")
assert(not V10Codec.decode(base,Rules),"older reader must reject v11")
print("Deletion: final public item becomes private, receipts are owner-only, tombstoned IDs cannot return")
-- Even if a future policy removed an entire tombstone, replay is not a new confirmation.
for i,current in {a,r} do
 local id=126000+i local key="player_"..id local l=Codec.freshLedger() l.historyUnknown=false
 l=assert(Codec.record(l,"musicBox","first")) l=assert(Codec.record(l,"pocketWatch","second"))
 local state=Rules.newState(true) state.displayed=2
 records[key]=seeded(state,{status="active",day=1,customers=0,sales=0},l,nil)
 local p=current.join(id) local pre=current.call(p,"deletePrepare","first",1) assert(pre.ok)
 local old=pre.deleteProposal local done=current.call(p,"deleteConfirm",{id=old.id,nonce=old.nonce,requestId=old.requestId},1) assert(done.ok)
 current.leave(p) records[key].source.tombstones={} -- hypothetical future expiry, in-memory only
 p=current.join(id) local restored=current.call(p,"get") local next=current.call(p,"deletePrepare","second",restored.state.version) assert(next.ok)
 local n=writes local replay=current.call(p,"deleteConfirm",{id=old.id,nonce=old.nonce,requestId=old.requestId},restored.state.version)
 assert(not replay.ok and writes==n)
 local _,_,ledger=Codec.decode(records[key],Rules) assert(#ledger.instances.records==1 and ledger.instances.records[1].id=="second")
 current.leave(p)
end
print("Deletion: hypothetical full tombstone expiry cannot turn old confirmation into a different deletion")
-- Current purchased item and day boundary survive confirmed removal of a separate exhibition record.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for _,day in {1,3} do
   for customers=0,2 do
    local id=130000+i*1000+j*100+day*10+customers local key="player_"..id
    local l=Codec.freshLedger() l.historyUnknown=false l.pending.daySales=2-customers
    local purchase=sell(item) purchase.displayed=40
    for z=1,40 do
     l=assert(Codec.record(l,"musicBox","shown-"..z))
     table.insert(l.pending.records,{id="held-"..z,ready=true,origin=clone(purchase),trade=clone(purchase),future={unknown="keep"}})
    end
    records[key]=seeded(purchase,{status="active",day=day,customers=customers,sales=customers},l,nil)
    local p=current.join(id) local pre=current.call(p,"get") local carry=current.call(p,"carryDay","confirm-close",pre.state.version)
    assert(carry.ok and carry.carryActive)
    local beforeMoney=carry.state.money
    local prepared=current.call(p,"deletePrepare","shown-1",carry.state.version) assert(prepared.ok)
    local x=prepared.deleteProposal local out=current.call(p,"deleteConfirm",{id=x.id,nonce=x.nonce,requestId=x.requestId},carry.state.version)
    assert(out.ok and out.carryActive and out.state.owned and out.state.itemId==item and out.state.money==beforeMoney)
    local trade,trial,ledger=Codec.decode(records[key],Rules)
    assert(trade.owned and #ledger.pending.records==40 and #ledger.instances.records==39 and trial.day==carry.trial.day)
    current.leave(p)
   end
  end
 end
end
print("Deletion: 24 two-object carry and day-boundary cases preserve purchased item and pending records")
-- Deletion wraps v10 but must not break idempotent compaction of an already-compacted snapshot.
for i,current in {a,r} do
 local id=140000+i local key="player_"..id local l=Codec.freshLedger() l.historyUnknown=false
 l=assert(Codec.record(l,"musicBox","chosen")) l=assert(Codec.record(l,"musicBox","other"))
 local held=sell("musicBox") held.future.padding=string.rep("x",2000)
 table.insert(l.pending.records,{id="held",ready=true,origin=clone(held),trade=clone(held)})
 local state=Rules.newState(true) state.displayed=2
 records[key]=seeded(state,{status="active",day=1,customers=0,sales=0},l,nil)
 local p=current.join(id) local compact=current.call(p,"compactLossless","confirm",1) assert(compact.ok)
 local prepared=current.call(p,"deletePrepare","chosen",compact.state.version) assert(prepared.ok)
 local q=prepared.deleteProposal local done=current.call(p,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},compact.state.version) assert(done.ok)
 assert(records[key].format=="curio-progress-envelope-v12" and records[key].source.format=="curio-progress-envelope-v11" and records[key].source.source.format=="curio-progress-envelope-v10")
 local n=writes local duplicate=current.call(p,"compactLossless","confirm",done.state.version)
 assert(duplicate.ok and writes==n and current.call(p,"get").ok)
 current.leave(p)
end
print("Deletion: v11 preserves v10 compaction and its idempotent retry")
-- A player's chosen ID and proposal cannot address another player's private record.
for i,current in {a,r} do
 local owner=150000+i local other=owner+100 local one=Codec.freshLedger() one.historyUnknown=false
 local two=Codec.freshLedger() two.historyUnknown=false
 one=assert(Codec.record(one,"musicBox","owner-only")) two=assert(Codec.record(two,"pocketWatch","other-secret"))
 local state=Rules.newState(true) state.displayed=1
 local trial={status="active",day=1,customers=0,sales=0}
 records["player_"..owner]=seeded(state,trial,one,nil)
 records["player_"..other]=seeded(state,trial,two,nil)
 local p=current.join(owner) local q=current.join(other) local n=writes
 local list=current.call(p,"deleteList",nil,1) assert(list.ok and #list.deleteRecords==1 and list.deleteRecords[1].id=="owner-only")
 assert(not current.call(p,"deletePrepare","other-secret",1).ok and writes==n)
 local prepared=current.call(p,"deletePrepare","owner-only",1) assert(prepared.ok)
 local v=prepared.deleteProposal
 assert(not current.call(q,"deleteConfirm",{id=v.id,nonce=v.nonce,requestId=v.requestId},1).ok and writes==n)
 local _,_,unchanged=Codec.decode(records["player_"..other],Rules) assert(#unchanged.instances.records==1 and unchanged.instances.records[1].id=="other-secret")
 current.leave(p) current.leave(q)
end
print("Deletion: forged cross-owner IDs and proposals are rejected")

-- A confirmed active-trade story survives deleting a separate exhibition item.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  local id=160000+i*10+j local key="player_"..id local l=Codec.freshLedger() l.historyUnknown=false
  l=assert(Codec.record(l,"musicBox","one")) l=assert(Codec.record(l,"pocketWatch","two"))
  local state=Rules.newState(false) state.itemId=item state.displayed=2
  records[key]=seeded(state,{status="active",day=3,customers=0,sales=0},l,"story-token")
  local p=current.join(id) local before=current.call(p,"get") assert(before.storyPersisted and before.storyToken=="story-token")
  local prep=current.call(p,"deletePrepare","one",before.state.version) assert(prep.ok)
  local q=prep.deleteProposal local done=current.call(p,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},before.state.version)
  assert(done.ok and done.state.phase=="inspect")
  current.leave(p) local other=current==a and r or a p=other.join(id) local loaded=other.call(p,"get")
  assert(loaded.ok and loaded.storyToken=="story-token" and loaded.state.itemId==item and loaded.trial.day==3)
  other.leave(p)
 end
end
print("Deletion: existing trade story and unknown fields persist after cross-server reload")
