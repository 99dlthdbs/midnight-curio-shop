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
-- Full exhibition and pending ledgers with unique IDs and private provenance.
local acquired=sell("musicBox")
for i=1,40 do table.insert(full.pending.records,{id="queue-"..i,ready=true,origin=clone(acquired),trade=clone(acquired)}) end
local function equal(a,b)
 if type(a) ~= type(b) then return false end
 if type(a) ~= "table" then return a == b end
 for key,value in pairs(a) do if not equal(value,b[key]) then return false end end
 for key in pairs(b) do if a[key] == nil then return false end end
 return true
end
local function bought(item,phase)
 local t=Rules.newState(false) t.itemId=item t.future={keep="trade"}
 assert(Rules.apply(t,"negotiate")) assert(Rules.apply(t,"offer",350))
 if phase=="sell" then assert(Rules.apply(t,"observe")) assert(Rules.apply(t,"store")) end
 return t
end
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,phase in {"night","sell"} do
   for _,day in {1,3} do
    local id=800+i*100+j*20+k*4+day
    local original=bought(item,phase)
    local raw=assert(Codec.encode(original,{status="active",day=day,customers=2,sales=2},Rules,nil,full))
    raw.future={keep="wrapper"} raw.exhibition.future={keep="ledger"} raw.exhibition.pending.future={keep="pending"}
    records["player_"..id]=raw
    local p=current.join(id)
    local before=current.call(p,"get")
    assert(before.ok and before.canCarry and not before.carryActive and before.state.money==650)
    local carried=current.call(p,"carryDay","confirm-close",before.state.version)
    assert(carried.ok, tostring(carried.message))
    assert(carried.state.phase==phase and carried.state.owned and carried.state.itemId==item and carried.state.money==650 and carried.state.future.keep=="trade")
    assert(carried.carryActive and #carried.pending==40 and #records["player_"..id].exhibition.instances.records==40)
    local expected=clone(original) expected.version+=1
    assert(equal(records["player_"..id].trade,expected), "the original trade must be retained without copying or loss")
    assert(not V5Codec.decode(records["player_"..id],Rules), "checked v5 readers reject v6")
    assert(records["player_"..id].future.keep=="wrapper" and records["player_"..id].exhibition.future.keep=="ledger" and records["player_"..id].exhibition.pending.future.keep=="pending")
    assert(not current.call(p,"carryDay","confirm-close",before.state.version).ok)
    current.leave(p)
    local other=current==a and r or a
    p=other.join(id)
    local got=other.call(p,"get")
    assert(got.ok and got.carryActive and got.state.phase==phase and got.state.owned and got.state.money==650)
    if day==3 then
     assert(got.carryFinal and got.trial.status=="complete" and got.trial.customers==2)
     assert(not other.call(p,"sell","general",got.state.version).ok)
     assert(not other.call(p,"restart",true,got.state.version).ok)
     got=other.call(p,"restart",nil,got.state.version)
     assert(got.ok and got.state.owned and got.state.phase==phase and got.trial.day==1 and got.trial.customers==0 and not got.carryFinal and got.carryActive)
    else
     assert(not got.carryFinal and got.trial.day==2 and got.trial.customers==0 and got.trial.sales==0)
    end
    assert(not other.call(p,"start",nil,got.state.version).ok)
    assert(not other.call(p,"hold",nil,got.state.version).ok)
    assert(not other.call(p,"pendingSellGeneral","queue-1",got.state.version).ok)
    if phase=="night" then
     got=other.call(p,"observe",nil,got.state.version) assert(got.ok)
     got=other.call(p,"store",nil,got.state.version) assert(got.ok)
    end
    local sold=other.call(p,"sell","general",got.state.version)
    assert(sold.ok, tostring(sold.message))
    assert(not sold.carryActive and sold.state.money==1000 and sold.trial.customers==0 and sold.trial.sales==1)
    assert(#sold.pending==40 and #records["player_"..id].exhibition.instances.records==40)
    local nextTrade=other.call(p,"next",nil,sold.state.version)
    assert(nextTrade.ok and nextTrade.state.phase=="waiting" and nextTrade.trial.sales==1)
    local version=nextTrade.state.version
    for _,step in {{"start",nil},{"negotiate",nil},{"offer",350},{"observe",nil},{"store",nil},{"sell","general"},{"next",nil}} do
      local result=other.call(p,step[1],step[2],version) assert(result.ok, tostring(result.message)) version=result.state.version
    end
    local third=other.call(p,"start",nil,version)
    assert(third.ok and third.trial.sales==2 and third.trial.customers==1)
    assert(not other.call(p,"negotiate",nil,third.state.version).ok)
    other.leave(p)
   end
  end
 end
end
-- A v5 unknown extension is not claimed by v6.
local old=assert(V5Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=2,sales=2},Rules,nil,full))
old.exhibition.pending.currentCarry={foreign="keep"}
assert(not Codec.decode(old,Rules) and old.exhibition.pending.currentCarry.foreign=="keep")
-- Unknown quota and legacy progress cannot be used to fabricate a day boundary.
for i,progress in {{status="active",day=1,customers=2,sales="unknown"},{status="legacy"}} do
 local id=990+i
 records["player_"..id]=assert(Codec.encode(bought("musicBox","sell"),progress,Rules,nil,full))
 local p=a.join(id)
 local denied=a.call(p,"carryDay","confirm-close",0)
 assert(not denied.ok and records["player_"..id].trade.owned)
 a.leave(p)
end
-- The day boundary is unavailable before the third customer or before the quota is exhausted.
for i,progress in {{status="active",day=1,customers=0,sales=0},{status="active",day=1,customers=1,sales=1},{status="active",day=1,customers=2,sales=1}} do
 local id=1100+i
 records["player_"..id]=assert(Codec.encode(bought("pocketWatch","sell"),progress,Rules,nil,full))
 local first=a.join(id)
 local second=a.join(id+100)
 local before=a.call(first,"get")
 assert(before.ok and not before.canCarry)
 assert(not a.call(first,"carryDay","confirm-close",before.state.version).ok)
 assert(#a.call(second,"get").pending==0 and a.call(second,"get").state.money==1000)
 a.leave(first) a.leave(second)
end
-- A successful carried trade is private to its owner and cannot alter another player.
records.player_1180=assert(Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=2,sales=2},Rules,nil,full))
local owner=a.join(1180) local witness=a.join(1181)
local witnessBefore=a.call(witness,"get")
local carried=a.call(owner,"carryDay","confirm-close",0)
assert(carried.ok and carried.state.itemId=="musicBox")
local witnessAfter=a.call(witness,"get")
assert(witnessAfter.ok and witnessAfter.state.money==witnessBefore.state.money and witnessAfter.state.version==witnessBefore.state.version and #witnessAfter.pending==0 and not witnessAfter.carryActive)
assert(not a.call(witness,"carryDay","confirm-close",witnessAfter.state.version).ok)
a.leave(owner) a.leave(witness)
-- Exhausted quota before the final customer cannot silently skip remaining customers.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,shape in {{0,0,2},{1,1,1}} do
   local id=1150+i*20+j*4+k
   local ledger=clone(full) ledger.pending.daySales=shape[3]
   local source=bought(item,"sell")
   records["player_"..id]=assert(Codec.encode(source,{status="active",day=1,customers=shape[1],sales=shape[2]},Rules,nil,ledger))
   local p=current.join(id)
   local before=current.call(p,"get")
   assert(before.ok and before.trial.sales==2 and before.canCarry)
   assert(not current.call(p,"carryDay",nil,0).ok)
   assert(not current.call(p,"hold",nil,0).ok)
   assert(not current.call(p,"display",nil,0).ok)
   assert(not current.call(p,"sell","general",0).ok)
   assert(records["player_"..id].trade.owned and records["player_"..id].trade.money==650 and records["player_"..id].trade.version==0)
   local done=current.call(p,"carryDay","confirm-close",0)
   assert(done.ok and done.state.owned and done.trial.day==2 and done.trial.customers==0)
   local entry=records["player_"..id].exhibition.pending.earlyCloseLog.entries[1]
   assert(entry.completed==shape[1] and entry.skipped==3-shape[1])
   current.leave(p)
  end
 end
end
-- Unknown item ID stays unknown: the current trade is never rewritten or inferred.
local unknown=bought("musicBox","sell") unknown.itemId=nil
records.player_998=assert(Codec.encode(unknown,{status="active",day=1,customers=2,sales=2},Rules,nil,full))
local p=a.join(998) local out=a.call(p,"carryDay","confirm-close",0)
assert(out.ok and out.state.itemId==nil and records.player_998.trade.itemId==nil)
a.leave(p)
-- Stale concurrent writer, before-write failure and response loss preserve a single original trade.
for i=1,3 do
 local id=1200+i
 records["player_"..id]=assert(Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=2,sales=2},Rules,nil,full))
 local first=a.join(id) local second=r.join(id)
 if i==1 then
  assert(a.call(first,"carryDay","confirm-close",0).ok)
  assert(not r.call(second,"carryDay","confirm-close",0).ok)
 elseif i==2 then
  mode="before" assert(not a.call(first,"carryDay","confirm-close",0).ok) mode="normal"
  assert(records["player_"..id].trade.version==0 and not records["player_"..id].exhibition.pending.currentCarry)
 else
  mode="lost" assert(not a.call(first,"carryDay","confirm-close",0).ok) mode="normal"
  assert(records["player_"..id].trade.version==1 and records["player_"..id].exhibition.pending.currentCarry)
 end
 a.leave(first) r.leave(second)
 local restored=r.join(id) local read=r.call(restored,"get")
 assert(read.ok and read.state.owned and read.state.money==650 and #read.pending==40)
 r.leave(restored)
end
-- A shared quota of one ordinary plus one pending sale also permits this boundary.
for i,current in {a,r} do
 local id=1500+i local ledger=clone(full) ledger.pending.daySales=1
 records["player_"..id]=assert(Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=2,sales=1},Rules,nil,ledger))
 local p=current.join(id)
 local result=current.call(p,"carryDay","confirm-close",0)
 assert(result.ok and result.trial.day==2 and result.trial.sales==0 and records["player_"..id].exhibition.pending.daySales==0)
 current.leave(p)
end
-- Early close does not invent customer completions, including day three and both stages.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  for k,phase in {"night","sell"} do
   for _,day in {1,3} do
    for _,customers in {0,1} do
     local id=2000+i*500+j*100+k*20+day*3+customers
     local ledger=clone(full) ledger.pending.daySales=2-customers
     local source=bought(item,phase)
     records["player_"..id]=assert(Codec.encode(source,{status="active",day=day,customers=customers,sales=customers},Rules,nil,ledger))
     local p=current.join(id) local before=current.call(p,"get")
     assert(before.ok and before.canCarry and before.trial.customers==customers)
     assert(not current.call(p,"carryDay",nil,before.state.version).ok)
     assert(records["player_"..id].progress.customers==customers and records["player_"..id].trade.version==0)
     local done=current.call(p,"carryDay","confirm-close",0)
     assert(done.ok and done.state.owned and done.state.money==source.money and done.state.itemId==item)
     assert(not current.call(p,"carryDay","confirm-close",0).ok)
     local log=records["player_"..id].exhibition.pending.earlyCloseLog
     assert(#log.entries==1 and log.entries[1].completed==customers and log.entries[1].skipped==3-customers)
     assert(records["player_"..id].trade.future.keep=="trade")
     current.leave(p)
     local other=current==a and r or a
     p=other.join(id) local read=other.call(p,"get")
     assert(read.ok and read.carryActive and read.state.owned and read.state.itemId==item)
     assert(not other.call(p,"start",nil,read.state.version).ok)
     if day==3 then
      assert(read.carryFinal and read.trial.customers==customers and read.trial.completedTotal==6+customers)
      local restarted=other.call(p,"restart",nil,read.state.version)
      assert(restarted.ok and restarted.state.owned and restarted.carryActive and restarted.trial.day==1)
      assert(#records["player_"..id].exhibition.pending.earlyCloseLog.entries==1)
     else assert(read.trial.day==2 and read.trial.customers==0) end
     other.leave(p)
    end
   end
  end
 end
end
-- A previous version's foreign extension is never claimed as our log.
local foreign=assert(V6Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=2,sales=2},Rules,nil,full))
foreign.exhibition.pending.earlyCloseLog={foreign="preserve"}
assert(not Codec.decode(foreign,Rules) and foreign.exhibition.pending.earlyCloseLog.foreign=="preserve")
local oldLedger=clone(full) oldLedger.pending.earlyCloseLog=nil
local oldDay=assert(V6Codec.encode(bought("musicBox","sell"),{status="active",day=3,customers=2,sales=2},Rules,nil,oldLedger))
local _,_,migrated=Codec.decode(oldDay,Rules)
assert(migrated.pending.earlyCloseLog.previousUnknown)
-- Failures and lost responses at a zero-customer boundary preserve one item and one event.
for si,current in {a,r} do
 for _,customers in {0,1} do
  for i,case in {"before","lost","conflict"} do
   local id=3000+si*100+customers*10+i local ledger=clone(full) ledger.pending.daySales=2-customers
   records["player_"..id]=assert(Codec.encode(bought("musicBox","sell"),{status="active",day=1,customers=customers,sales=customers},Rules,nil,ledger))
   local other=current==a and r or a
   local p=current.join(id) local stale=other.join(id)
   if case=="conflict" then
    assert(current.call(p,"carryDay","confirm-close",0).ok)
    assert(not other.call(stale,"carryDay","confirm-close",0).ok)
   else mode=case assert(not current.call(p,"carryDay","confirm-close",0).ok) mode="normal" end
   current.leave(p) other.leave(stale)
   p=other.join(id) local read=other.call(p,"get")
   assert(read.ok and read.state.owned and read.state.money==650)
   local log=records["player_"..id].exhibition.pending.earlyCloseLog
   if case=="before" then assert(#log.entries==0 and read.trial.customers==customers and read.canCarry)
   else assert(#log.entries==1 and log.entries[1].completed==customers and read.carryActive and read.trial.day==2) end
   other.leave(p)
  end
 end
end
-- An earlier early close remains counted after day advancement and another close.
for i,current in {a,r} do
 local ledger=clone(full) ledger.pending.daySales=1
 table.insert(ledger.pending.earlyCloseLog.entries,{cycle=0,day=1,completed=0,skipped=3})
 local id=3200+i
 records["player_"..id]=assert(Codec.encode(bought("pocketWatch","sell"),{status="active",day=3,customers=1,sales=1},Rules,nil,ledger))
 local p=current.join(id) local ended=current.call(p,"carryDay","confirm-close",0)
 assert(ended.ok and ended.carryFinal and ended.trial.customers==1 and ended.trial.completedTotal==4)
 local saved=records["player_"..id].exhibition.pending.earlyCloseLog
 assert(#saved.entries==2 and saved.entries[1].completed==0 and saved.entries[2].completed==1)
 current.leave(p)
end
local malformed=clone(records.player_3201) malformed.exhibition.pending.earlyCloseLog=nil
assert(not Codec.decode(malformed,Rules))
-- Unknown outcomes after explicit restart or sale do not apply twice.
for i,current in {a,r} do
 local id=1600+i
 records["player_"..id]=assert(Codec.encode(bought("pocketWatch","sell"),{status="active",day=3,customers=2,sales=2},Rules,nil,full))
 local p=current.join(id)
 local ended=current.call(p,"carryDay","confirm-close",0)
 assert(ended.ok and ended.carryFinal)
 mode="lost" assert(not current.call(p,"restart",nil,ended.state.version).ok) mode="normal"
 current.leave(p)
 local other=current==a and r or a
 p=other.join(id) local restarted=other.call(p,"get")
 assert(restarted.ok and restarted.state.owned and restarted.carryActive and not restarted.carryFinal and restarted.trial.day==1)
 assert(not other.call(p,"restart",nil,ended.state.version).ok)
 mode="lost" assert(not other.call(p,"sell","general",restarted.state.version).ok) mode="normal"
 other.leave(p)
 p=current.join(id) local sold=current.call(p,"get")
 assert(sold.ok and not sold.state.owned and sold.state.result=="general" and sold.state.money==1000 and not sold.carryActive and sold.trial.sales==1)
 assert(not current.call(p,"sell","general",restarted.state.version).ok)
 current.leave(p)
end
print("Carry candidate: both items, servers, day boundaries, conflicts and response loss passed")

-- Continue is an explicit second choice for the existing atomic restart transition.
for _, item in {"musicBox", "pocketWatch"} do
 for _, current in {a, r} do
  local other = current == a and r or a
  local closed = Rules.newState(false) closed.itemId = item closed.money = 0 closed.displayed = nil closed.future = {keep = "trade"}
  assert(Rules.apply(closed, "decline"))
  local ledger = Codec.freshLedger() ledger.pending.earlyCloseLog.previousUnknown = true
  local one = assert(Codec.encode(closed, {status="complete", day=3, customers=3, sales=2}, Rules, nil, ledger))
  one.future = {keep="envelope"}
  records.player_9701, records.player_9702 = clone(one), clone(one)
  local p, q = current.join(9701), current.join(9702)
  local c = current.call(p, "continue", nil, 0)
  local t = current.call(q, "restart", nil, 0)
  assert(c.ok and t.ok and equal(records.player_9701, records.player_9702))
  assert(c.state.money == 0 and c.state.displayed == nil and c.state.future.keep == "trade" and c.trial.day == 1)
  assert(not current.call(p, "continue", nil, 0).ok and not current.call(p, "restart", nil, 0).ok)
  current.leave(p) current.leave(q)
  p = other.join(9701) c = other.call(p, "get")
  assert(c.ok and c.trial.day == 1 and records.player_9701.future.keep == "envelope")
  other.leave(p)
 end
end
-- Final carry with full synthetic ledgers survives a lost response and is processed once.
for i,current in {a,r} do
 for j,item in {"musicBox","pocketWatch"} do
  local id = 9800 + i * 10 + j
  records["player_"..id] = assert(Codec.encode(bought(item,"sell"), {status="active",day=3,customers=2,sales=2}, Rules, nil, full))
  local p = current.join(id) local ended = current.call(p,"carryDay","confirm-close",0)
  assert(ended.ok and ended.carryFinal)
  mode="lost" assert(not current.call(p,"continue",nil,ended.state.version).ok) mode="normal"
  current.leave(p)
  local other = current == a and r or a
  p = other.join(id) local loaded=other.call(p,"get")
  assert(loaded.ok and loaded.carryActive and not loaded.carryFinal and loaded.state.owned and loaded.trial.day==1)
  assert(not other.call(p,"continue",nil,ended.state.version).ok)
  assert(other.call(p,"sell","general",loaded.state.version).ok)
  other.leave(p)
 end
end
print("Continue: restart equivalence, unknown fields, full ledgers, cross-server lost response passed")
-- Two consecutive three-day periods, independent second user, stale snapshots and conflicts.
do
 local s = Rules.newState(false) assert(Rules.apply(s,"decline"))
 records.player_9901=assert(Codec.encode(s,{status="complete",day=3,customers=3,sales=2},Rules,nil,Codec.freshLedger()))
 records.player_9902=assert(Codec.encode(s,{status="complete",day=3,customers=3,sales=2},Rules,nil,Codec.freshLedger()))
 local p,q=a.join(9901),a.join(9902)
 local ready=a.call(p,"continue",nil,0) assert(ready.ok and a.call(q,"get").trial.status=="complete")
 local v=ready.state.version
 for customer=1,9 do
  local started=a.call(p,"start",nil,v) assert(started.ok) v=started.state.version
  local closed=a.call(p,"decline",nil,v) assert(closed.ok) v=closed.state.version
  assert(closed.trial.day==math.floor((customer-1)/3)+1 and closed.trial.customers==(customer-1)%3+1)
  if customer<9 then local nextState=a.call(p,"next",nil,v) assert(nextState.ok) v=nextState.state.version
  else assert(closed.trial.status=="complete") end
 end
 local rival=r.join(9901) local snapshot=r.call(rival,"get") assert(snapshot.ok)
 records.player_9901.future={unseen="keep"}
 assert(not r.call(rival,"continue",nil,v).ok and records.player_9901.future.unseen=="keep")
 r.leave(rival) a.leave(p) a.leave(q)
 local rejoined=r.join(9901) local updated=r.call(rejoined,"get") assert(updated.ok)
 local continued=r.call(rejoined,"continue",nil,updated.state.version) assert(continued.ok and continued.trial.day==1)
 assert(not r.call(rejoined,"restart",nil,updated.state.version).ok)
 r.leave(rejoined)
end
print("Continue: nine-customer next period, two users and snapshot conflict passed")
