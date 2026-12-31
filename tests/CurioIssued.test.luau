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
-- New proofs arise through actual display transitions, not by upgrading old records.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,kind in {"direct","pending"} do
   local id=210000+i*100+j*10+k local key="player_"..id
   local l=Codec.freshLedger() l.historyUnknown=true
   local state=sell(item) state.displayed=0
   local trial={status="active",day=1,customers=2,sales=2}
   local raw=assert(V11Codec.encode(state,trial,Rules,nil,l,nil))
   raw.future={nested={unknown="preserved"}} raw.issued={foreign="not evidence"}
   records[key]=raw
   local p=current.join(id) local peer=current==a and r or a local viewer=current.join(id+1000)
   local before=current.call(p,"get") assert(before.ok and before.historyUnknown~=false)
   local result
   if kind=="direct" then
    result=current.call(p,"display",nil,before.state.version)
   else
    local held=current.call(p,"hold",nil,before.state.version) assert(held.ok,tostring(held.message))
    local nextDay=current.call(p,"next",nil,held.state.version) assert(nextDay.ok and nextDay.pending[1].ready,tostring(nextDay.message))
    result=current.call(p,"pendingDisplay",nextDay.pending[1].id,nextDay.state.version)
   end
   assert(result.ok,tostring(result.message))
   local saved=records[key] assert(saved.format=="curio-progress-envelope-v12" and saved.source.issued.foreign=="not evidence" and saved.source.future.nested.unknown=="preserved")
   local trade,t,ledger,token,tombs,evidence=Codec.decode(saved,Rules)
   assert(trade and ledger.historyUnknown and #evidence==1 and #ledger.instances.records==1)
   local record=ledger.instances.records[1] local e=evidence[1]
   assert(e.kind==kind and e.item==item and e.id==record.id and e.issuedVersion==e.beforeVersion+1 and Codec.findVerified(evidence,record,Rules,trade.version)==1)
   assert(not V11Codec.decode(saved,Rules))
   current.leave(p) p=peer.join(id) local loaded=peer.call(p,"get") assert(loaded.ok)
   if loaded.state.phase=="closed" then loaded=peer.call(p,"next",nil,loaded.state.version) assert(loaded.ok) end
   local list=peer.call(p,"deleteList",nil,loaded.state.version) assert(list.ok and #list.deleteRecords==1 and list.deleteRecords[1].id==record.id)
   assert(not peer.call(p,"deletePrepare","forged",loaded.state.version).ok)
   -- A mismatched origin and a future event are not verifiable.
   local changed=clone(evidence) changed[1].originVersion+=1 assert(not Codec.findVerified(changed,record,Rules,loaded.state.version))
   changed=clone(evidence) changed[1].record.item=item=="musicBox" and "pocketWatch" or "musicBox" assert(not Codec.findVerified(changed,record,Rules,loaded.state.version))
   assert(not Codec.findVerified(evidence,record,Rules,e.issuedVersion-1))
   peer.send(p,"show",loaded.state.version)
   local proposal=peer.call(p,"deletePrepare",record.id,loaded.state.version) assert(proposal.ok,tostring(proposal.message))
   local q=proposal.deleteProposal
   assert(not peer.call(viewer,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},loaded.state.version).ok)
   local deleted=peer.call(p,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},loaded.state.version)
   assert(deleted.ok and not peer.messages[p].own)
   peer.leave(p) p=current.join(id) local again=current.call(p,"get") assert(again.ok)
   local _,_,remaining,_,deletedRecords,remainingProofs=Codec.decode(records[key],Rules)
   assert(remaining.historyUnknown and #remaining.instances.records==0 and #deletedRecords==1 and #remainingProofs==0)
   local n=writes assert(not current.call(p,"deleteConfirm",{id=q.id,nonce=q.nonce,requestId=q.requestId},again.state.version).ok and writes==n)
   current.leave(p) current.leave(viewer)
  end
 end
end
print("Issuance: 8 real direct and held display transitions, cross-server, delete and unknown history passed")
-- Legacy records and foreign marker names cannot authorize deletion.
for i,current in {a,r} do
 local key="player_"..(220000+i) local l=Codec.freshLedger() l.historyUnknown=true
 l=assert(Codec.record(l,"musicBox","legacy-id")) l.instances.records[1].serverIssued=true
 local state=Rules.newState(true) state.displayed=1
 local raw=assert(V11Codec.encode(state,{status="active",day=1,customers=0,sales=0},Rules,nil,l,nil)) raw.issued={id="legacy-id"}
 records[key]=raw local p=current.join(220000+i) local before=current.call(p,"get")
 local list=current.call(p,"deleteList",nil,before.state.version) assert(list.ok and #list.deleteRecords==0)
 local n=writes assert(not current.call(p,"deletePrepare","legacy-id",before.state.version).ok and writes==n and records[key].issued.id=="legacy-id")
 current.leave(p)
end
print("Issuance: old arbitrary IDs and unknown markers do not confer authority")
-- The proof and display are committed together, including failures and competing servers.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,case in {"normal","before","lost","conflict","retry","size"} do
   local id=230000+i*100+j*10+k local key="player_"..id
   local state=sell(item) state.displayed=0 local l=Codec.freshLedger() l.historyUnknown=true
   records[key]=assert(V11Codec.encode(state,{status="active",day=1,customers=2,sales=2},Rules,nil,l,nil))
   local initial=clone(records[key]) local p=current.join(id) local peer=current==a and r or a local stale=peer.join(id)
   if case=="conflict" then
    assert(peer.call(stale,"display",nil,0).ok)
    assert(not current.call(p,"display",nil,0).ok)
   else
    if case=="size" then ceiling=1 end
    mode=case local result=current.call(p,"display",nil,0) mode="normal"
    assert(result.ok==(case=="normal" or case=="retry"),tostring(result.message))
   end
   current.leave(p) peer.leave(stale) p=peer.join(id) local got=peer.call(p,"get") assert(got.ok)
   local _,_,ledger,_,_,issued=Codec.decode(records[key],Rules)
   if case=="before" or case=="size" then
    assert(equal(records[key],initial) and #ledger.instances.records==0 and #issued==0 and got.state.owned)
   else
    assert(#ledger.instances.records==1 and #issued==1 and issued[1].id==ledger.instances.records[1].id)
    assert(Codec.findVerified(issued,ledger.instances.records[1],Rules,got.state.version))
    local n=writes assert(not peer.call(p,"display",nil,0).ok and writes==n)
   end
   peer.leave(p)
  end
 end
end
print("Issuance: 24 atomic, retry, conflict, capacity and ambiguous-response cases passed")
-- A structurally valid but inconsistent persisted proof cannot authorize the selected record.
for i,current in {a,r} do
 local id=240000+i local key="player_"..id local state=sell("musicBox") state.displayed=0
 records[key]=assert(V11Codec.encode(state,{status="active",day=1,customers=2,sales=2},Rules,nil,Codec.freshLedger(),nil))
 local p=current.join(id) assert(current.call(p,"display",nil,0).ok) current.leave(p)
 records[key].issued[1].original.itemId="pocketWatch"
 p=current.join(id) local got=current.call(p,"get") assert(got.ok)
 local list=current.call(p,"deleteList",nil,got.state.version) assert(list.ok and #list.deleteRecords==0)
 local n=writes assert(not current.call(p,"deletePrepare",records[key].issued[1].id,got.state.version).ok and writes==n)
 current.leave(p)
end
print("Issuance: mismatched persisted origin is denied without mutation")
-- Empty key is treated as unknown history, not as proof of a new user.
for i,current in {a,r} do
 local id=250000+i local key="player_"..id assert(records[key]==nil)
 local p=current.join(id) local s=current.call(p,"get") assert(s.ok)
 local function act(action,value)
  s=current.call(p,action,value,s.state.version) assert(s.ok,tostring(s.message))
 end
 for index=1,2 do
  act("start") act("negotiate") act("offer",350) act("observe") act("store") act("display") act("next")
 end
 local _,_,ledger,_,_,issued=Codec.decode(records[key],Rules)
 assert(ledger.historyUnknown and #ledger.instances.records==2 and #issued==2)
 assert(ledger.instances.records[1].item=="musicBox" and ledger.instances.records[2].item=="pocketWatch")
 local list=current.call(p,"deleteList",nil,s.state.version) assert(list.ok and #list.deleteRecords==2)
 current.leave(p)
end
print("Issuance: empty-key two-item flow retains unknown history while listing only newly issued records")
