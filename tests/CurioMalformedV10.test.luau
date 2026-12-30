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
local store={GetAsync=function(_, key) if mode=="read-fail" then error("synthetic read failure") end return clone(records[key]) end}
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
local ledger=Codec.freshLedger() local held=sell("musicBox")
held.future={nested={bool=true,number=17,text="미지",list={false,3,"유지"}}}
table.insert(ledger.pending.records,{id="identical",ready=true,origin=clone(held),trade=clone(held),future={unknown="pending"}})
local state=Rules.newState(true) local trial={status="active",day=1,customers=0,sales=0}
local valid=assert(Codec.encode(state,trial,Rules,nil,ledger,nil,true))
valid.futureOuter={unknown={nested={"keep",false,5}}}
valid.source.futureSource={unknown={nested={"keep",true,6}}}
local t,tr,l=Codec.decode(valid,Rules)
assert(t and equal(t,state) and equal(tr,trial) and equal(l,ledger))
local cases={
 {"source number",function(x) x.source=1 end},
 {"source string",function(x) x.source="wrong" end},
 {"source boolean",function(x) x.source=false end},
 {"source format",function(x) x.source.format=1 end},
 {"exhibition number",function(x) x.source.exhibition=1 end},
 {"exhibition string",function(x) x.source.exhibition="wrong" end},
 {"exhibition boolean",function(x) x.source.exhibition=false end},
 {"exhibition missing",function(x) x.source.exhibition=nil end},
 {"pending number",function(x) x.source.exhibition.pending=1 end},
 {"pending string",function(x) x.source.exhibition.pending="wrong" end},
 {"pending boolean",function(x) x.source.exhibition.pending=false end},
 {"pending missing",function(x) x.source.exhibition.pending=nil end},
 {"records number",function(x) x.source.exhibition.pending.records=1 end},
 {"records string",function(x) x.source.exhibition.pending.records="wrong" end},
 {"record number",function(x) x.source.exhibition.pending.records[1]=1 end},
 {"origin number",function(x) x.source.exhibition.pending.records[1].origin=1 end},
 {"origin string",function(x) x.source.exhibition.pending.records[1].origin="wrong" end},
 {"trade present",function(x) x.source.exhibition.pending.records[1].trade=1 end},
 {"refs number",function(x) x.refs=1 end},
 {"refs string",function(x) x.refs="wrong" end},
 {"refs boolean",function(x) x.refs=false end},
 {"refs missing",function(x) x.refs=nil end},
 {"duplicate ref",function(x) x.refs={1,1} end},
 {"out of range",function(x) x.refs={2} end},
 {"fractional ref",function(x) x.refs={1.5} end},
 {"string ref",function(x) x.refs={"1"} end},
 {"foreign ref key",function(x) x.refs={1,unknown="keep"} end},
 {"source trade number",function(x) x.source.trade=1 end},
 {"source progress number",function(x) x.source.progress=1 end},
 {"instances number",function(x) x.source.exhibition.instances=1 end},
 {"early close number",function(x) x.source.exhibition.pending.earlyCloseLog=1 end},
 {"story token number",function(x) x.source.curioStoryToken=1 end},
}
for i,current in {a,r} do
 for j,case in cases do
  local id=87000+i*1000+j local key="player_"..id
  local bad=clone(valid) case[2](bad) records[key]=clone(bad)
  local ok,result=pcall(Codec.decode,bad,Rules)
  assert(ok and result==nil,"decoder must safely reject: "..case[1])
  local count=writes local p=current.join(id) local witness=current.join(id+10000)
  local clean=current.call(witness,"get") assert(clean.ok and clean.state.money==1000)
  for _=1,2 do
   local got=current.call(p,"get")
   assert(not got.ok and got.message=="저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요.",case[1])
   local start=current.call(p,"start",nil,0) assert(not start.ok and start.message==got.message)
  end
  assert(writes==count and equal(records[key],bad),"corrupt input must remain untouched")
  current.leave(p) p=current.join(id)
  local reconnected=current.call(p,"get")
  assert(not reconnected.ok and reconnected.message=="저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요.")
  assert(writes==count and equal(records[key],bad))
  current.leave(p) current.leave(witness)
 end
end
-- Explicitly exercise exceptions at both server boundaries, including the busy reset.
for i,path in {"src/server/CurioInstanceActive.server.luau","src/server/CurioInstanceRecovery.server.luau"} do
 local throwDecode=setmetatable({decode=function() error("synthetic decoder exception") end},{__index=Codec})
 local broken=server(path,throwDecode) local id=91000+i local key="player_"..id records[key]=clone(valid)
 local count=writes local p=broken.join(id) local got=broken.call(p,"get")
 assert(not got.ok and got.message=="저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요." and equal(records[key],valid) and writes==count)
 broken.leave(p)
 local throwEncode=setmetatable({encode=function() error("synthetic encoder exception") end},{__index=Codec})
 broken=server(path,throwEncode) local normal=assert(V9Codec.encode(state,trial,Rules,nil,Codec.freshLedger(),nil))
 records[key]=clone(normal) p=broken.join(id) local before=broken.call(p,"get")
 local failed=broken.call(p,"start",nil,before.state.version)
 assert(not failed.ok and failed.message:find("다시 접속",1,true) and equal(records[key],normal) and writes==count)
 local locked=broken.call(p,"get") assert(not locked.ok and locked.message==failed.message)
 broken.leave(p)
 local functioning=server(path,Codec) p=functioning.join(id) local recovered=functioning.call(p,"get")
 assert(recovered.ok and recovered.state.phase=="waiting" and equal(records[key],normal))
 functioning.leave(p)
end
print("Malformed v10: "..#cases.." shapes on both servers, separate witness, repeated reconnect and exception boundaries passed")
-- A valid v10 and all opaque extensions survive actual writes and cross-server reloads.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  local id=94000+i*10+j local key="player_"..id local l=Codec.freshLedger()
  local held=sell(item) held.future={unknown={bool=false,number=23,text="보존",list={1,true,"x"}}}
  table.insert(l.pending.records,{id="identical",ready=true,origin=clone(held),trade=clone(held),future={source="foreign",refs={true,"x"}}})
  local active=Rules.newState(false) active.itemId=item active.future={nested={unknown=9}}
  local old=assert(V9Codec.encode(active,{status="active",day=3,customers=0,sales=0},Rules,nil,l,"stable-token"))
  old.source={unknown="v9-source"} old.refs={unknown="v9-refs"}
  local raw=assert(Codec.encode(active,{status="active",day=3,customers=0,sales=0},Rules,old,l,"stable-token",true))
  raw.futureOuter={source={unknown="outer"}} records[key]=clone(raw)
  local p=current.join(id) local before=current.call(p,"get")
  assert(before.ok and before.storyToken=="stable-token" and before.storyPersisted and before.trial.day==3)
  local answer=item=="pocketWatch" and "star" or "dot-diamond-dot"
  local out=current.call(p,"answer",{clue="mark",answer=answer},before.state.version) assert(out.ok)
  assert(records[key].format=="curio-progress-envelope-v10" and records[key].futureOuter.source.unknown=="outer")
  assert(records[key].source.source.unknown=="v9-source" and records[key].source.refs.unknown=="v9-refs")
  local _,_,savedLedger,savedToken=Codec.decode(records[key],Rules)
  assert(savedToken=="stable-token" and equal(savedLedger,l))
  current.leave(p) local other=current==a and r or a p=other.join(id) local restored=other.call(p,"get")
  assert(restored.ok and restored.state.discovered.mark and restored.storyToken=="stable-token" and restored.trial.day==3)
  other.leave(p)
 end
end
-- An old record with an unknown item ID is not guessed during migration.
local legacy=sell("musicBox") legacy.itemId=nil legacy.opaque={nested={unknown="preserve"}}
local trade,progress,oldLedger=Codec.decode(legacy,Rules)
assert(trade and trade.itemId==nil and trade.opaque.nested.unknown=="preserve" and progress.status=="legacy" and oldLedger)
print("Valid v10 extensions, exact types, two objects and cross-server recovery passed")

-- A transport read failure is distinct from an invalid format and also leaves no busy session.
for i,current in {a,r} do
 local id=96000+i local key="player_"..id records[key]=clone(valid) local count=writes
 mode="read-fail" local p=current.join(id) mode="normal"
 local failed=current.call(p,"get")
 assert(not failed.ok and failed.message=="저장 데이터를 불러오지 못했습니다. 다시 접속해 주세요.")
 assert(writes==count and equal(records[key],valid))
 current.leave(p) p=current.join(id) local restored=current.call(p,"get")
 assert(restored.ok and equal(records[key],valid))
 current.leave(p)
end
print("Read transport failure: no false format diagnosis, no write and reconnect succeeds")
