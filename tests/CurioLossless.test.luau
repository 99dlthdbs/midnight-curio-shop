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

local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local cases=0
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for _,day in {1,3} do
   for k,case in {"success","before","size","lost","conflict","retry","fits"} do
    cases+=1 local id=80000+i*1000+j*100+day*10+k local key="player_"..id
    local ledger=Codec.freshLedger() ledger.pending.daySales=2
    ledger.historyUnknown=true ledger.pending.future={unknown={a=true,b="preserve"}}
    local purchased=sell(item) purchased.future={nested={unknown={true,3,"값"},padding=string.rep("x",1500)}}
    local identical={id="identical",ready=true,origin=clone(purchased),trade=clone(purchased),future={unknown="keep"}}
    local changed=clone(identical) changed.id="different" changed.trade.future.nested.unknown[2]=4
    table.insert(ledger.pending.records,identical) table.insert(ledger.pending.records,changed)
    local state=Rules.newState(true) state.future={unknown="state"}
    local progress={status="active",day=day,customers=0,sales=0}
    local raw=assert(Codec.encode(state,progress,Rules,nil,ledger,nil))
    raw.source={unknown="legacy-source"} raw.refs={unknown="legacy-refs"} raw.future={unknown="wrapper"}
    records[key]=clone(raw)
    local p=current.join(id) local other=current==a and r or a local stale=other.join(id)
    local witness=other.join(id+10000) local witnessBefore=other.call(witness,"get")
    local before=current.call(p,"get") assert(before.ok and before.trial.sales==2)
    local count=writes assert(not current.call(p,"compactLossless",nil,0).ok and writes==count)
    if case=="conflict" then
     assert(other.call(stale,"compactLossless","confirm",0).ok)
     assert(not current.call(p,"compactLossless","confirm",0).ok)
    else
     if case=="size" then ceiling=1
     elseif case=="fits" then
      local nextState=clone(state) nextState.version+=1
      local candidate=assert(Codec.encode(nextState,progress,Rules,raw,ledger,nil,true))
      ceiling=#serde.encode("json",candidate)
      assert(ceiling < #serde.encode("json",raw),"synthetic selected example must actually be smaller")
     end
     mode=(case=="success" and "normal") or (case=="fits" and "size") or case
     local out=current.call(p,"compactLossless","confirm",0) mode="normal"
     assert(out.ok==(case=="success" or case=="retry" or case=="fits"),tostring(out.message))
    end
    local committed=case=="success" or case=="lost" or case=="conflict" or case=="retry" or case=="fits"
    current.leave(p) other.leave(stale) p=other.join(id) local loaded=other.call(p,"get")
    assert(loaded.ok and loaded.trial.day==day and loaded.trial.sales==2)
    local saved=records[key]
    if committed then
     assert(saved.format=="curio-progress-envelope-v10" and #saved.refs==1)
     assert(not V9Codec.decode(saved,Rules),"v9 reader must reject v10")
     local restored,trial,restoredLedger=Codec.decode(saved,Rules)
     local expected=clone(state) expected.version+=1
     assert(equal(restored,expected) and equal(trial,progress) and equal(restoredLedger,ledger))
     assert(saved.source.source.unknown=="legacy-source" and saved.source.refs.unknown=="legacy-refs" and saved.source.future.unknown=="wrapper")
     assert(saved.source.exhibition.pending.records[1].trade==nil and saved.source.exhibition.pending.records[2].trade~=nil)
     local expanded=clone(saved.source)
     expanded.exhibition.pending.records[1].trade=clone(expanded.exhibition.pending.records[1].origin)
     local original=clone(raw) original.trade.version+=1
     assert(equal(expanded,original), "full original including unknown names and nested values must round-trip")
     count=writes local duplicate=other.call(p,"compactLossless","confirm",loaded.state.version)
     assert(duplicate.ok and duplicate.state.version==loaded.state.version and writes==count)
    else assert(equal(saved,raw)) end
    local witnessAfter=other.call(witness,"get")
    assert(witnessAfter.ok and witnessAfter.state.money==witnessBefore.state.money and witnessAfter.state.version==witnessBefore.state.version)
    other.leave(p) other.leave(witness)
   end
  end
 end
end
-- Nonidentical records cannot be claimed to be compressed, and previous unknown wrapper names remain nested.
local ledger=Codec.freshLedger() local t=sell("musicBox") local different=clone(t) different.money+=1
assert(Rules.validState(different))
table.insert(ledger.pending.records,{id="diff",ready=true,origin=t,trade=different,future={nested={keep=true}}})
local state=Rules.newState(true) local trial={status="active",day=1,customers=0,sales=0}
local v9=assert(V9Codec.encode(state,trial,Rules,nil,ledger,nil))
assert(not Codec.encode(state,trial,Rules,v9,ledger,nil,true))
-- Malformed v10 reference arrays and foreign/missing shapes fail closed.
local malformed={format="curio-progress-envelope-v10",source=clone(v9),refs={1}}
assert(not Codec.decode(malformed,Rules))
print("Lossless candidate: "..cases.." server cases, explicit confirmation, cross-session retry, legacy fencing and unequal record passed")
-- A saved compact wrapper keeps its unknown extensions and expands modified records on later writes.
for i,current in {a,r} do
 local id=93000+i local key="player_"..id
 local ledger=Codec.freshLedger() local initial=Rules.newState(false) initial.itemId="pocketWatch" initial.future={padding=string.rep("x",1000)}
 assert(Rules.apply(initial,"negotiate")) assert(Rules.apply(initial,"offer",350))
 table.insert(ledger.pending.records,{id="night",ready=true,origin=clone(initial),trade=clone(initial),future={nested={keep="unknown"}}})
 local state=Rules.newState(true) local trial={status="active",day=2,customers=0,sales=0}
 records[key]=assert(V9Codec.encode(state,trial,Rules,nil,ledger,nil))
 local p=current.join(id) local out=current.call(p,"compactLossless","confirm",0) assert(out.ok)
 current.leave(p) records[key].futureOutside={nested={untouched=true}}
 p=current.join(id) local got=current.call(p,"get")
 local prepared=current.call(p,"pendingPrepare","night",got.state.version) assert(prepared.ok)
 assert(records[key].format=="curio-progress-envelope-v10" and #records[key].refs==0 and records[key].futureOutside.nested.untouched)
 local _,_,decoded=Codec.decode(records[key],Rules)
 assert(decoded.pending.records[1].origin.phase=="night" and decoded.pending.records[1].trade.phase=="sell")
 assert(decoded.pending.records[1].future.nested.keep=="unknown")
 current.leave(p)
end
-- Compaction remains available without altering the currently carried purchase.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for _,day in {1,3} do
   for customers=0,2 do
    local id=94000+i*1000+j*100+day*10+customers local key="player_"..id
    local ledger=Codec.freshLedger() ledger.pending.daySales=2-customers
    local purchased=sell(item)
    for z=1,40 do
     ledger=assert(Codec.record(ledger,"musicBox","full-"..z))
     table.insert(ledger.pending.records,{id="held-"..z,ready=true,origin=clone(purchased),trade=clone(purchased),future={unknown="keep"}})
    end
    records[key]=assert(V9Codec.encode(purchased,{status="active",day=day,customers=customers,sales=customers},Rules,nil,ledger,nil))
    local p=current.join(id) local pre=current.call(p,"get")
    local carried=current.call(p,"carryDay","confirm-close",pre.state.version) assert(carried.ok and carried.carryActive)
    local before=clone(records[key].trade)
    local compacted=current.call(p,"compactLossless","confirm",carried.state.version)
    assert(compacted.ok and compacted.carryActive and compacted.state.itemId==item and compacted.state.owned and compacted.state.money==before.money)
    before.version+=1
    local decoded,_,restoredLedger=Codec.decode(records[key],Rules)
    assert(equal(decoded,before) and #restoredLedger.pending.records==40 and #restoredLedger.instances.records==40)
    current.leave(p)
   end
  end
 end
end
print("Lossless: subsequent expansion, unknown wrapper preservation and 24 carried-purchase boundaries passed")
-- No reversible reference exists: no write, session stops and a fresh session sees the original.
for i,current in {a,r} do
 local id=99000+i local key="player_"..id
 local l=Codec.freshLedger() local origin=sell("musicBox") local changed=clone(origin) changed.money+=1
 table.insert(l.pending.records,{id="different",ready=true,origin=origin,trade=changed,future={unknown="keep"}})
 local original=assert(V9Codec.encode(Rules.newState(true),{status="active",day=3,customers=0,sales=0},Rules,nil,l,nil))
 records[key]=clone(original) local p=current.join(id) local before=current.call(p,"get") local count=writes
 local denied=current.call(p,"compactLossless","confirm",before.state.version)
 assert(not denied.ok and denied.message:find("다시 접속",1,true) and writes==count and equal(records[key],original))
 assert(not current.call(p,"get").ok and not current.call(p,"start",nil,before.state.version).ok)
 current.leave(p) p=current.join(id) local restored=current.call(p,"get")
 assert(restored.ok and restored.state.version==before.state.version and equal(records[key],original))
 current.leave(p)
end
print("Lossless: no eligible record blocks session without altering stored data")
-- The current trade story token is part of the same conserved snapshot.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  local id=99500+i*10+j local key="player_"..id
  local l=Codec.freshLedger() local held=sell(item) held.future.padding=string.rep("x",1000)
  table.insert(l.pending.records,{id="identical",ready=true,origin=clone(held),trade=clone(held)})
  local state=Rules.newState(false) state.itemId=item
  records[key]=assert(V9Codec.encode(state,{status="active",day=3,customers=0,sales=0},Rules,nil,l,"persisted-story"))
  local p=current.join(id) local got=current.call(p,"get") assert(got.storyPersisted and got.storyToken=="persisted-story")
  local done=current.call(p,"compactLossless","confirm",got.state.version) assert(done.ok)
  current.leave(p) p=current.join(id) local restored=current.call(p,"get")
  assert(restored.storyPersisted and restored.storyToken=="persisted-story" and restored.state.itemId==item and restored.trial.day==3)
  current.leave(p)
 end
end
print("Lossless: confirmed current story token survives compaction and reconnect")

-- Inability to verify even a synthetic reduction must stop without a write.
for i,case in {"measure-fail","measure-equal"} do
 local id=99900+i local key="player_"..id local l=Codec.freshLedger() local held=sell("musicBox")
 held.future.padding=string.rep("x",1000)
 table.insert(l.pending.records,{id="same",ready=true,origin=clone(held),trade=clone(held)})
 local original=assert(V9Codec.encode(Rules.newState(true),{status="active",day=1,customers=0,sales=0},Rules,nil,l,nil))
 records[key]=clone(original) local p=a.join(id) local before=a.call(p,"get") local count=writes
 mode=case local denied=a.call(p,"compactLossless","confirm",before.state.version) mode="normal"
 assert(not denied.ok and denied.message:find("다시 접속",1,true) and writes==count and equal(records[key],original))
 assert(not a.call(p,"start",nil,before.state.version).ok)
 a.leave(p)
end
print("Lossless: unmeasurable or nondecreasing JSON candidate stops without writing")
