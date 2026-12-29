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
local a=server("src/server/CurioInstanceActive.server.luau",Codec)
local r=server("src/server/CurioInstanceRecovery.server.luau",Codec)

local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function fixture(item)
 local ledger=Codec.freshLedger()
 ledger.historyUnknown=true ledger.future={v="ledger"} ledger.pending.future={v="pending"}
 local source=sell(item)
 local updated=clone(source) updated.future={nested={keep="trade-updated"}}
 local selected={id="chosen",ready=true,origin=clone(source),trade=updated,future={nested={unknown="preserve"}}}
 table.insert(ledger.pending.records,clone(selected))
 table.insert(ledger.pending.records,{id="other",ready=true,origin=clone(source),trade=clone(source),future={keep=true}})
 ledger.pending.daySales=1
 local state=Rules.newState(true) state.future={unknown="state"}
 local raw=assert(Codec.encode(state,{status="active",day=3,customers=1,sales=1},Rules,nil,ledger))
 raw.future={unknown="wrapper"}
 return raw,selected
end
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,case in {"success","before","size","lost","conflict","retry"} do
   local id=8000+i*100+j*10+k local key="player_"..id
   local original,selected=fixture(item) records[key]=original
   local p=current.join(id) local other=current==a and r or a local stale=other.join(id)
   local witness=other.join(id+1000) local witnessBefore=other.call(witness,"get")
   if case=="conflict" then
    assert(other.call(stale,"pendingDisplay","chosen",0).ok)
    assert(not current.call(p,"pendingDisplay","chosen",0).ok)
   else
    mode=case=="success" and "normal" or case
    local result=current.call(p,"pendingDisplay","chosen",0) mode="normal"
    assert(result.ok==(case=="success" or case=="retry"),tostring(result.message))
   end
   local committed=case=="success" or case=="lost" or case=="conflict" or case=="retry"
   current.leave(p) other.leave(stale)
   p=other.join(id) local recovered=other.call(p,"get")
   assert(recovered.ok and recovered.trial.day==3 and recovered.trial.customers==1 and recovered.trial.sales==2)
   local saved=records[key]
   if saved.format=="curio-progress-envelope-v12" then saved=saved.source end
   assert(saved.future.unknown=="wrapper" and saved.exhibition.pending.future.v=="pending" and saved.trade.future.unknown=="state")
   assert(#saved.exhibition.pending.records==(committed and 1 or 2))
   if committed then
    local shown=saved.exhibition.instances.records[1]
    assert(shown.id=="chosen" and shown.item==item and equal(shown.retainedPending,selected))
    assert(equal(shown.retainedPending.trade,selected.trade) and shown.retainedPending.future.nested.unknown=="preserve")
    assert(not V7Codec.decode(saved,Rules),"old codec must reject v8")
    local _,_,decoded=Codec.decode(saved,Rules)
    assert(equal(decoded.instances.records[1].retainedPending,selected))
    assert(not other.call(p,"pendingDisplay","chosen",0).ok)
   else assert(equal(saved,original) and equal(saved.exhibition.pending.records[1],selected) and saved.trade.version==0) end
   local after=other.call(witness,"get") assert(after.ok and after.state.version==witnessBefore.state.version and after.state.money==witnessBefore.state.money)
   other.leave(p) other.leave(witness)
  end
 end
end
-- Previously unknown names are not adopted; malformed v8 records also fail closed.
local ledger=V7Codec.freshLedger() ledger=assert(V7Codec.record(ledger,"musicBox","old"))
local foreign=assert(V7Codec.encode(Rules.newState(true),{status="active",day=1,customers=0,sales=0},Rules,nil,ledger))
foreign.exhibition.instances.records[1].retainedPending={future="foreign"}
assert(not Codec.decode(foreign,Rules) and foreign.exhibition.instances.records[1].retainedPending.future=="foreign")
local raw=fixture("musicBox") raw.exhibition.instances.records={{id="bad",item="musicBox",retainedPending={id="wrong"}}}
assert(not Codec.decode(raw,Rules))
-- Pre-envelope legacy item remains unspecified; no guessed item or invented archive.
local old=sell("musicBox") old.itemId=nil
local t,trial,migrated=Codec.decode(old,Rules)
assert(t and t.itemId==nil and trial.status=="legacy" and #migrated.instances.records==0)
print("Retained candidate: 24 server cases, v7 fencing, collision, unknown fields and reversible snapshot passed")
