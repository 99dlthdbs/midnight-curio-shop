-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau = require("@lune/fs"), require("@lune/luau")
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
local full=Codec.freshLedger()
for i=1,40 do full=assert(Codec.record(full,"musicBox","existing-"..i)) end
-- Both objects, both servers and already-owned night/sell phases.
for i,initial in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,phase in {"night","sell"} do
   local id=100+i*20+j*4+k
   local trade=Rules.newState(false) trade.itemId=item
   assert(Rules.apply(trade,"negotiate")) assert(Rules.apply(trade,"offer",350))
   if phase=="sell" then assert(Rules.apply(trade,"observe")); assert(Rules.apply(trade,"store")) end
   records["player_"..id]=assert(Codec.encode(trade,{status="active",day=1,customers=2,sales=2},Rules,nil,full))
   local p=initial.join(id)
   local held=initial.call(p,"hold",nil,0)
   assert(held.ok, tostring(held.message))
   assert(held.state.phase=="closed" and held.state.result=="held" and held.trial.customers==3 and held.state.money==650)
   assert(not InstanceCodec.decode(records["player_"..id],Rules), "checked v4 reader must reject v5")
   assert(held.state.pendingHoldId==held.pending[1].id)

   assert(#held.pending==1 and held.pending[1].origin.itemId==item and not held.pending[1].ready)
   assert(not initial.call(p,"hold",nil,0).ok and #records["player_"..id].exhibition.pending.records==1)
   initial.leave(p)
   local other=initial==a and r or a
   p=other.join(id)
   local got=other.call(p,"get")
   assert(got.ok and #got.pending==1 and got.pending[1].origin.purchasePrice==350)
   local beforeDay=other.call(p,"pendingSellGeneral",got.pending[1].id,got.state.version)
   assert(not beforeDay.ok)
   local nextDay=other.call(p,"next",nil,got.state.version)
   assert(nextDay.ok and nextDay.trial.day==2 and nextDay.trial.customers==0 and nextDay.pending[1].ready)
   if phase=="night" then nextDay=other.call(p,"pendingPrepare",nextDay.pending[1].id,nextDay.state.version) assert(nextDay.ok) end
   local sold=other.call(p,"pendingSellGeneral",nextDay.pending[1].id,nextDay.state.version)
   assert(sold.ok, tostring(sold.message))
   assert(sold.state.money==1000 and sold.trial.sales==1 and sold.trial.customers==0 and #sold.pending==0)
   assert(records["player_"..id].progress.sales==0 and records["player_"..id].exhibition.pending.daySales==1)
   assert(#records["player_"..id].exhibition.instances.records==40)
   other.leave(p)
  end
 end
end
-- An unknown old name for the new ledger must fail closed, not be replaced.
local v4=assert(InstanceCodec.encode(Rules.newState(true),InstanceCodec.fresh(),Rules,nil,InstanceCodec.freshLedger()))
v4.exhibition.pending={foreign="preserve"}
assert(not Codec.decode(v4,Rules))
local v3=assert(Persistent.encode(Rules.newState(true),Persistent.fresh(),Rules,nil,Persistent.freshLedger()))
v3.exhibition.pending={foreign="preserve"}
assert(not Codec.decode(v3,Rules))
assert(v3.exhibition.pending.foreign=="preserve")

-- A pre-existing unknown trade field is never overwritten for the new link.
local foreign=sell("musicBox") foreign.pendingHoldId={foreign="keep"}
records.player_998=assert(Codec.encode(foreign,{status="legacy"},Rules,nil,Codec.freshLedger()))
local f=a.join(998)
assert(not a.call(f,"hold",nil,0).ok and records.player_998.trade.pendingHoldId.foreign=="keep")
a.leave(f)
-- A legacy purchased item with no explicit identity is not guessed or moved.
local legacy=sell("musicBox") legacy.itemId=nil records.player_999=legacy
local p=a.join(999)
local denied=a.call(p,"hold",nil,0)
assert(not denied.ok and records.player_999.itemId==nil)
assert(a.call(p,"sell","general",0).ok)
a.leave(p)
-- Completion and explicit restart retain the pending item and make it eligible.
for i,current in {a,r} do
 local id=400+i
 local trade=sell(i==1 and "musicBox" or "pocketWatch")
 records["player_"..id]=assert(Codec.encode(trade,{status="active",day=3,customers=2,sales=2},Rules,nil,full))
 local p=current.join(id)
 local held=current.call(p,"hold",nil,0)
 assert(held.ok and held.trial.status=="complete" and #held.pending==1 and not held.pending[1].ready)
 local restarted=current.call(p,"restart",nil,held.state.version)
 assert(restarted.ok and restarted.trial.day==1 and restarted.pending[1].ready and restarted.state.money==held.state.money)
 current.leave(p)
 local other=current==a and r or a
 p=other.join(id)
 assert(#other.call(p,"get").pending==1)
 other.leave(p)
end
-- Two pending selections share the same sale limit with normal purchases.
local ledger=Codec.freshLedger()
for i=1,3 do
 local t=sell(i==2 and "pocketWatch" or "musicBox")
 table.insert(ledger.pending.records,{id="pending-"..i,ready=true,origin=clone(t),trade=clone(t)})
end
records.player_500=assert(Codec.encode(Rules.newState(true),{status="active",day=2,customers=0,sales=0},Rules,nil,ledger))
local owner=a.join(500) local observer=a.join(501)
local one=a.call(owner,"pendingSellGeneral","pending-2",0)
assert(one.ok and one.trial.sales==1 and one.trial.customers==0 and #one.pending==2)
assert(#a.call(observer,"get").pending==0)
assert(not a.call(observer,"pendingSellGeneral","pending-1",0).ok)
local two=a.call(owner,"pendingSellCollector","pending-1",one.state.version)
assert(two.ok and two.trial.sales==2 and two.trial.customers==0 and #two.pending==1)
local three=a.call(owner,"pendingSellGeneral","pending-3",two.state.version)
assert(not three.ok and #records.player_500.exhibition.pending.records==1)
local started=a.call(owner,"start",nil,two.state.version)
assert(started.ok and not a.call(owner,"negotiate",nil,started.state.version).ok)
a.leave(owner) a.leave(observer)
-- Pending-to-display keeps the same ID and purchase provenance.
ledger=Codec.freshLedger()
local source=sell("pocketWatch")
table.insert(ledger.pending.records,{id="held-identity",ready=true,origin=clone(source),trade=clone(source)})
records.player_510=assert(Codec.encode(Rules.newState(true),{status="active",day=2,customers=0,sales=0},Rules,nil,ledger))
owner=r.join(510)
local displayed=r.call(owner,"pendingDisplay","held-identity",0)
assert(displayed.ok and #displayed.pending==0 and displayed.state.displayed==1, tostring(displayed.message))
local saved=records.player_510.source.exhibition.instances.records[1]
assert(saved.id=="held-identity" and saved.item=="pocketWatch" and saved.origin.purchasePrice==350)
r.leave(owner)
-- Conflicting sessions and unknown commit result never repeat the hold.
for i=1,2 do
 local id=520+i records["player_"..id]=assert(Codec.encode(sell("musicBox"),{status="active",day=1,customers=2,sales=2},Rules,nil,full))
 local x=a.join(id) local y=r.join(id)
 if i==1 then
  assert(a.call(x,"hold",nil,0).ok)
  assert(not r.call(y,"hold",nil,0).ok and #records["player_"..id].exhibition.pending.records==1)
 else
  mode="lost" assert(not a.call(x,"hold",nil,0).ok) mode="normal"
  assert(#records["player_"..id].exhibition.pending.records==1)
 end
 a.leave(x) r.leave(y)
 local z=r.join(id) local got=r.call(z,"get")
 assert(got.ok and #got.pending==1 and not r.call(z,"hold",nil,0).ok)
 r.leave(z)
end
-- A pinned v4 session loaded before the v5 hold cannot overwrite the new snapshot.
local oldV4=server("tests/fixtures/InstanceV4Pinned.server.luau",InstanceCodec)
local oldTrade=sell("pocketWatch")
local oldLedger=InstanceCodec.freshLedger()
records.player_540=assert(InstanceCodec.encode(oldTrade,{status="legacy"},Rules,nil,oldLedger))
local previous=oldV4.join(540)
local upgraded=a.join(540)
local heldFirst=a.call(upgraded,"hold",nil,0)
assert(heldFirst.ok and #heldFirst.pending==1)
local staleWrite=oldV4.call(previous,"display",nil,0)
assert(not staleWrite.ok and #records.player_540.exhibition.pending.records==1)
oldV4.leave(previous) a.leave(upgraded)
-- Explicit capacity counterexample: both ledgers full and today's sales exhausted.
ledger=clone(full)
local specimen=sell("musicBox")
for i=1,40 do table.insert(ledger.pending.records,{id="queue-"..i,ready=true,origin=clone(specimen),trade=clone(specimen)}) end
records.player_550=assert(Codec.encode(specimen,{status="active",day=1,customers=2,sales=2},Rules,nil,ledger))
owner=a.join(550)
local held=a.call(owner,"hold",nil,0)
assert(not held.ok and #records.player_550.exhibition.pending.records==40 and records.player_550.trade.owned)
assert(not a.call(owner,"pendingDisplay","queue-1",0).ok)
assert(not a.call(owner,"pendingSellGeneral","queue-1",0).ok)
a.leave(owner)
-- Callback retry uses the same ID and an unknown response never causes an automatic repeat.
for i,current in {a,r} do
 local id=600+i
 local trade=sell(i==1 and "musicBox" or "pocketWatch")
 trade.future={nested={keep="origin"}}
 local raw=assert(Codec.encode(trade,{status="active",day=1,customers=2,sales=2},Rules,nil,full))
 raw.future={keep="wrapper"} raw.exhibition.future={keep="ledger"}
 records["player_"..id]=raw
 local owner=current.join(id)
 if i==1 then mode="retry" else mode="before" end
 local held=current.call(owner,"hold",nil,0)
 mode="normal"
 if i==1 then
  assert(held.ok and #records["player_"..id].exhibition.pending.records==1)
  local saved=records["player_"..id]
  assert(saved.future.keep=="wrapper" and saved.exhibition.future.keep=="ledger" and saved.exhibition.pending.records[1].origin.future.nested.keep=="origin")
 else
  assert(not held.ok and records["player_"..id].trade.phase=="sell" and #records["player_"..id].exhibition.pending.records==0)
 end
 current.leave(owner)
end
-- A pending sale and a normal customer sale share two slots at 3-day completion.
local l=Codec.freshLedger() l.pending.daySales=1
records.player_700=assert(Codec.encode(sell("musicBox"),{status="active",day=3,customers=2,sales=0},Rules,nil,l))
local p=a.join(700)
local completed=a.call(p,"sell","general",0)
assert(completed.ok and completed.trial.status=="complete" and completed.trial.sales==2)
local restarted=a.call(p,"restart",nil,completed.state.version)
assert(restarted.ok and restarted.trial.status=="active" and restarted.trial.sales==0)
a.leave(p)
print("Pending candidate: atomic hold, old collision, explicit identity and next-day quota passed")
