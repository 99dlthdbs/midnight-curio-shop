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



local seq=99000 local tested=0
-- Real active/recovery server source with an in-memory UpdateAsync test double.
for _,first in {a,r} do
 for _,item in {"musicBox","pocketWatch"} do
  for _,phase in {"night","sell"} do
   for _,day in {1,3} do
    for customers=0,2 do
     for _,stage in (day==3 and {"carry","restart"} or {"carry"}) do
      for _,case in {"normal","before","lost","conflict","retry"} do
       seq+=1 local id=seq local key="player_"..id local ledger=clone(full)
       ledger.pending.daySales=2-customers
       ledger.pending.earlyCloseLog.cycle=7 ledger.pending.earlyCloseLog.previousUnknown=false
       table.insert(ledger.pending.earlyCloseLog.entries,{cycle=6,day=2,completed=1,skipped=2,future={keep="prior"}})
       if day==3 then table.insert(ledger.pending.earlyCloseLog.entries,{cycle=7,day=1,completed=1,skipped=2}) end
       local source=bought(item,phase) source.displayed=40
       local initial=assert(Codec.encode(source,{status="active",day=day,customers=customers,sales=customers,future={keep="trial"}},Rules,nil,ledger))
       initial.future={keep="wrapper"} records[key]=clone(initial)
       local second=first==a and r or a local p=first.join(id) local stale=second.join(id)
       local witness=first.join(id+10000000) local witnessBefore=first.call(witness,"get") assert(witnessBefore.ok)
       local before=first.call(p,"get") assert(before.ok and before.canCarry and before.trial.customers==customers)
       local result
       if stage=="carry" and case=="conflict" then
        assert(second.call(stale,"carryDay","confirm-close",before.state.version).ok)
        assert(not first.call(p,"carryDay","confirm-close",before.state.version).ok)
       else
        mode=stage=="carry" and case or "normal"
        result=first.call(p,"carryDay","confirm-close",before.state.version) mode="normal"
        assert(result.ok==(stage~="carry" or case=="normal" or case=="retry"),tostring(result.message))
       end
       first.leave(p) second.leave(stale) p=second.join(id)
       local read=second.call(p,"get") assert(read.ok)
       if stage=="carry" and case=="before" then
        assert(equal(records[key],initial) and read.state.owned and read.canCarry)
        read=second.call(p,"carryDay","confirm-close",read.state.version) assert(read.ok)
       end
       local _,trial,after=Codec.decode(records[key],Rules) local log=after.pending.earlyCloseLog
       local last=log.entries[#log.entries]
       assert(log.cycle==7 and last.cycle==7 and last.day==day and last.completed==customers and last.skipped==3-customers)
       assert(log.entries[1].cycle==6 and log.entries[1].future.keep=="prior" and #after.instances.records==40 and #after.pending.records==40)
       assert(read.state.owned and read.state.itemId==item and read.state.phase==phase and read.state.money==650 and read.state.future.keep=="trade" and trial.future.keep=="trial" and records[key].future.keep=="wrapper")
       assert(not second.call(p,"carryDay","confirm-close",before.state.version).ok)
       if day==1 then
        assert(read.trial.day==2 and read.trial.customers==0 and read.carryActive and not read.carryFinal and after.pending.daySales==0)
       else
        assert(read.carryFinal and read.trial.customers==customers and read.trial.completedTotal==4+customers)
        local carried=clone(records[key]) local oldVersion=read.state.version
        local nextAction=phase=="night" and "continue" or "restart"
        local competing=first.join(id)
        if stage=="restart" and case=="conflict" then
         assert(first.call(competing,nextAction,nil,oldVersion).ok)
         assert(not second.call(p,nextAction,nil,oldVersion).ok)
        else
         mode=stage=="restart" and case or "normal"
         result=second.call(p,nextAction,nil,oldVersion) mode="normal"
         assert(result.ok==(stage~="restart" or case=="normal" or case=="retry"),tostring(result.message))
        end
        second.leave(p) first.leave(competing) p=first.join(id) read=first.call(p,"get") assert(read.ok)
        if stage=="restart" and case=="before" then
         assert(equal(records[key],carried) and read.carryFinal and read.state.owned)
         read=first.call(p,nextAction,nil,read.state.version) assert(read.ok)
        end
        local _,nextTrial,nextLedger=Codec.decode(records[key],Rules) local nextLog=nextLedger.pending.earlyCloseLog
        assert(nextLog.cycle==8 and nextLog.previousUnknown==false and #nextLog.entries==3)
        assert(nextLog.entries[3].cycle==7 and nextLog.entries[3].completed==customers and nextLog.entries[3].skipped==3-customers)
        assert(read.state.owned and read.state.itemId==item and read.state.money==650 and read.carryActive and not read.carryFinal)
        assert(nextTrial.day==1 and nextTrial.customers==0 and nextTrial.sales==0 and nextLedger.pending.daySales==0 and #nextLedger.instances.records==40 and #nextLedger.pending.records==40)
        assert(not first.call(p,nextAction,nil,oldVersion).ok and not first.call(p,"start",nil,read.state.version).ok)
        if stage=="restart" and case=="normal" then
         if phase=="night" then read=first.call(p,"observe",nil,read.state.version) assert(read.ok) read=first.call(p,"store",nil,read.state.version) assert(read.ok) end
         read=first.call(p,"sell","general",read.state.version) assert(read.ok and read.state.money==1000 and read.trial.sales==1)
         for _,step in {{"next",nil},{"start",nil},{"negotiate",nil},{"offer",350},{"observe",nil},{"store",nil},{"sell","general"},{"next",nil},{"start",nil}} do
          read=first.call(p,step[1],step[2],read.state.version) assert(read.ok,tostring(read.message))
         end
         assert(read.trial.sales==2 and not first.call(p,"negotiate",nil,read.state.version).ok)
        end
       end
       local witnessAfter=first.call(witness,"get") assert(witnessAfter.ok and equal(witnessBefore.state,witnessAfter.state) and equal(witnessBefore.trial,witnessAfter.trial))
       first.leave(witness) first.leave(p) second.leave(p) tested+=1
      end
     end
    end
   end
  end
 end
end
-- Non-carry normal complete periods still advance precisely once.
for i,current in {a,r} do for j,item in {"musicBox","pocketWatch"} do
 seq+=1 local id=seq local key="player_"..id local ledger=Codec.freshLedger()
 ledger.pending.earlyCloseLog.cycle=7 ledger.pending.earlyCloseLog.previousUnknown=true
 local closed=Rules.newState(false) closed.itemId=item assert(Rules.apply(closed,"decline"))
 records[key]=assert(Codec.encode(closed,{status="complete",day=3,customers=3,sales=2},Rules,nil,ledger))
 local p=current.join(id) local result=current.call(p,"restart",nil,0) assert(result.ok and result.trial.day==1)
 local _,_,decoded=Codec.decode(records[key],Rules) assert(decoded.pending.earlyCloseLog.cycle==8 and not decoded.pending.earlyCloseLog.previousUnknown)
 current.leave(p)
end end
print("Carry cycle: "..tested.." boundaries and normal restart passed")
