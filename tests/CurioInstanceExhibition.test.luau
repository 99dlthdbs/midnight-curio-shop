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
local V4Codec = luau.load(fs.readFile("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end}, require=function() return Persistent end}})()
local V5Codec = luau.load(fs.readFile("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v4" end} end}, require=function() return V4Codec end}})()
local V6Codec = luau.load(fs.readFile("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v5" end} end}, require=function() return V5Codec end}})()
local V7Codec = luau.load(fs.readFile("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v6" end} end}, require=function() return V6Codec end}})()
local V8Codec = luau.load(fs.readFile("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v7" end} end}, require=function() return V7Codec end}})()
local V9Codec = luau.load(fs.readFile("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v8" end} end}, require=function() return V8Codec end}})()
local V10Codec = luau.load(fs.readFile("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v9" end} end}, require=function() return V9Codec end}})()
local V11Codec = luau.load(fs.readFile("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v10" end} end}, require=function() return V10Codec end}})()
local InstanceCodec = luau.load(fs.readFile("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v11" end} end}, require=function() return V11Codec end}})()
local a=server("src/server/CurioInstanceActive.server.luau",InstanceCodec)
local r=server("src/server/CurioInstanceRecovery.server.luau",InstanceCodec)
local v3=server("src/server/CurioPersistentActive.server.luau",Persistent)
local old=server("src/server/CurioThreeDayServer.server.luau",Base)
local legacy={version=1,historyUnknown=true,types={musicBox=true},future={keep=true}}
records.player_1=assert(Persistent.encode(sell("musicBox"),{status="legacy",future={keep=true}},Rules,nil,legacy))
records.player_1.future={keep=true}
records.player_2=sell("pocketWatch")
local p=a.join(1) local q=a.join(2)
a.send(p,"view") assert(#a.messages[q].items==0 and a.messages[p].unknown)
a.send(p,"show",0) assert(#a.messages[q].items==1 and a.messages[q].items[1].kindOnly and not a.messages[q].items[1].quantity)
local count=writes mode="retry"
assert(a.call(p,"display",nil,0).ok) mode="normal"
assert(writes==count+1 and #records.player_1.source.exhibition.instances.records==1)
assert(records.player_1.format=="curio-progress-envelope-v12" and records.player_1.source.format=="curio-progress-envelope-v9" and records.player_1.source.trade.money==650 and records.player_1.source.exhibition.types.musicBox)
assert(records.player_1.source.future.keep and records.player_1.source.progress.future.keep and records.player_1.source.exhibition.future.keep and records.player_1.source.trade.future.nested.keep=="trade")
assert(#a.messages[q].items==0 and not a.call(p,"display",nil,0).ok)
a.send(p,"show",1) assert(#a.messages[q].items==2 and a.messages[q].items[1].kindOnly and a.messages[q].items[2].quantity==1 and a.messages[q].items[2].ordinal==1)
for k in a.messages[q].items[2] do assert(k=="name" or k=="item" or k=="quantity" or k=="ordinal") end
a.send({UserId=1},"hide") assert(#a.messages[q].items==2)
a.send(p,"hide") assert(#a.messages[q].items==0)
a.send(p,"show",999) assert(#a.messages[q].items==0)
assert(a.call(q,"display",nil,0).ok) a.send(q,"show",1)
assert(#a.messages[p].items==1 and a.messages[p].items[1].item=="pocketWatch")
local firstId=records.player_1.source.exhibition.instances.records[1].id
a.leave(p) a.leave(q)
local pr=r.join(1) local qr=r.join(2) r.send(pr,"view")
assert(not r.messages[pr].own and #r.messages[qr].items==0)
r.send(pr,"show",1) assert(#r.messages[qr].items==2 and records.player_1.source.exhibition.instances.records[1].id==firstId)
assert(r.call(pr,"next",nil,1).ok and #r.messages[qr].items==0)
assert(r.call(pr,"start",nil,2).ok)
assert(r.call(pr,"negotiate",nil,3).ok)
assert(r.call(pr,"offer",350,4).ok)
assert(r.call(pr,"observe",nil,5).ok)
assert(r.call(pr,"store",nil,6).ok)
assert(r.call(pr,"sell","collector",7).ok)
assert(r.call(pr,"next",nil,8).ok)
assert(r.call(pr,"start",nil,9).ok)
assert(r.call(pr,"negotiate",nil,10).ok)
assert(r.call(pr,"offer",350,11).ok)
assert(r.call(pr,"observe",nil,12).ok)
assert(r.call(pr,"store",nil,13).ok)
assert(r.call(pr,"display",nil,14).ok)
local rec=records.player_1.source.exhibition.instances.records
assert(#rec==2 and rec[1].id~=rec[2].id and rec[1].item=="musicBox" and rec[2].item=="musicBox")
r.send(pr,"show",15) assert(#r.messages[qr].items==3 and r.messages[qr].items[2].quantity==2 and r.messages[qr].items[3].ordinal==2)
r.leave(pr) r.leave(qr)
local reload=a.join(1) assert(a.call(reload,"get").state.version==15) a.leave(reload)
local older=v3.join(1) assert(not v3.call(older,"get").ok) v3.leave(older)
older=old.join(1) assert(not old.call(older,"get").ok) old.leave(older)
-- Old checked writers that loaded first must lose their snapshot comparison.
records.player_3=sell("musicBox") local stale=v3.join(3) local fresh=a.join(3)
assert(a.call(fresh,"display",nil,0).ok and not v3.call(stale,"display",nil,0).ok)
assert(#records.player_3.source.exhibition.instances.records==1) a.leave(fresh) v3.leave(stale)
records.player_4=sell("musicBox") local x=a.join(4) local y=r.join(4)
assert(r.call(y,"display",nil,0).ok and not a.call(x,"display",nil,0).ok)
assert(#records.player_4.source.exhibition.instances.records==1) a.leave(x) r.leave(y)
records.player_9=sell("pocketWatch") x=a.join(9) y=r.join(9)
assert(a.call(x,"display",nil,0).ok and not r.call(y,"display",nil,0).ok)
assert(#records.player_9.source.exhibition.instances.records==1) a.leave(x) r.leave(y)
-- A checked v3 writer can also win first; its type must never become an instance.
records.player_10=sell("musicBox") stale=v3.join(10) fresh=r.join(10)
assert(v3.call(stale,"display",nil,0).ok and not r.call(fresh,"display",nil,0).ok)
v3.leave(stale) r.leave(fresh) fresh=a.join(10) local witness=a.join(11)
a.send(fresh,"view") assert(#a.messages[fresh].mine==1 and a.messages[fresh].mine[1].kindOnly and #a.messages[witness].items==0)
a.send(fresh,"show",1) assert(#a.messages[witness].items==1 and not a.messages[witness].items[1].quantity)
a.leave(fresh) a.leave(witness)
-- A store failure may have committed: reconnect is mandatory and starts private.
records.player_5=sell("pocketWatch") local owner=a.join(5) local viewer=a.join(6)
mode="before" assert(not a.call(owner,"display",nil,0).ok and records.player_5.phase=="sell")
a.leave(owner) mode="normal" owner=r.join(5) assert(r.call(owner,"get").state.phase=="sell")
mode="lost" assert(not r.call(owner,"display",nil,0).ok and #records.player_5.source.exhibition.instances.records==1)
assert(not r.call(owner,"get").ok) r.leave(owner) mode="normal" owner=a.join(5)
a.send(owner,"view") assert(not a.messages[owner].own and #a.messages[viewer].items==0)
a.send(owner,"show",1) assert(#a.messages[viewer].items==1)
assert(not a.call(owner,"display",nil,0).ok and #records.player_5.source.exhibition.instances.records==1)
a.leave(owner) a.leave(viewer)
-- Existing sharing is revoked on ambiguous storage error and requires new consent.
local preexisting=assert(InstanceCodec.record(InstanceCodec.freshLedger(),"musicBox","old-confirmed"))
records.player_12=assert(InstanceCodec.encode(sell("pocketWatch"),{status="legacy"},Rules,nil,preexisting))
local sharing=a.join(12) local spectator=a.join(13)
a.send(sharing,"show",0) assert(#a.messages[spectator].items==1)
mode="lost" assert(not a.call(sharing,"display",nil,0).ok and #a.messages[spectator].items==0)
a.leave(sharing) mode="normal" sharing=r.join(12) r.send(sharing,"view")
assert(not r.messages[sharing].own) r.leave(sharing) a.leave(spectator)
-- Capacity failure does not mutate or charge; a legitimate sale still works.
local full=InstanceCodec.freshLedger()
for i=1,InstanceCodec.limit do full=assert(InstanceCodec.record(full,"musicBox","record-"..i)) end
records.player_7=assert(InstanceCodec.encode(sell("pocketWatch"),{status="legacy"},Rules,nil,full))
local fullPlayer=a.join(7) local before=clone(records.player_7) count=writes
local refused=a.call(fullPlayer,"display",nil,0)
assert(not refused.ok and refused.message=="전시 기록이 가득 찼어요. 팔 수 있어요." and writes==count and records.player_7.trade.money==before.trade.money)
assert(a.call(fullPlayer,"sell","general",0).ok and #records.player_7.exhibition.instances.records==InstanceCodec.limit)
a.leave(fullPlayer)
-- Unknown v3 names are not overwritten; v4 unknown fields survive every rewrite.
local collision=assert(Persistent.encode(sell("musicBox"),{status="legacy"},Rules,nil,legacy))
collision.exhibition.instances={foreign=true} assert(not InstanceCodec.decode(collision,Rules))
local raw=records.player_1.source raw.exhibition.instances.future={keep=true} raw.exhibition.instances.records[1].future={keep=true}
local st,progress,ledger=InstanceCodec.decode(raw,Rules) local out=assert(InstanceCodec.encode(st,progress,Rules,raw,ledger))
assert(out.exhibition.instances.future.keep and out.exhibition.instances.records[1].future.keep)
local corrupt=clone(out) corrupt.exhibition.instances.records[2].id=corrupt.exhibition.instances.records[1].id assert(not InstanceCodec.decode(corrupt,Rules))
records.player_8=sell("musicBox") records.player_8.itemId=nil
local idless=a.join(8) assert(a.call(idless,"display",nil,0).ok and #records.player_8.exhibition.instances.records==0) a.leave(idless)
-- Progress and sale quotas survive the same-key v4 transition in both directions.
local trial={status="active",day=1,customers=2,sales=1}
records.player_20=assert(InstanceCodec.encode(sell("musicBox"),trial,Rules,nil,InstanceCodec.freshLedger()))
local progressOwner=a.join(20)
local displayed=a.call(progressOwner,"display",nil,0)
assert(displayed.ok and displayed.trial.day==1 and displayed.trial.customers==3 and displayed.trial.sales==1)
a.leave(progressOwner) progressOwner=r.join(20)
local advanced=r.call(progressOwner,"next",nil,1)
assert(advanced.ok and advanced.trial.day==2 and advanced.trial.customers==0 and advanced.trial.sales==0 and #records.player_20.source.exhibition.instances.records==1)
r.leave(progressOwner)
records.player_21=assert(InstanceCodec.encode(sell("pocketWatch"),trial,Rules,nil,InstanceCodec.freshLedger()))
progressOwner=r.join(21)
local sold=r.call(progressOwner,"sell","general",0)
assert(sold.ok and sold.trial.sales==2 and sold.trial.customers==3 and #records.player_21.exhibition.instances.records==0)
r.leave(progressOwner) progressOwner=a.join(21)
advanced=a.call(progressOwner,"next",nil,1)
assert(advanced.ok and advanced.trial.day==2 and advanced.trial.sales==0 and #records.player_21.exhibition.instances.records==0)
a.leave(progressOwner)
-- Explicit restart after all three days preserves individual records and revokes sharing.
for index, item in {"musicBox", "pocketWatch"} do
 local completed=Rules.newState()
 completed.itemId=item
 assert(Rules.apply(completed,"decline"))
 completed.money=650
 local ledger=assert(InstanceCodec.record(InstanceCodec.freshLedger(),item,"complete-"..index))
 local ownerId, viewerId = 40 + index, 50 + index
 records["player_"..ownerId]=assert(InstanceCodec.encode(completed,{status="complete",day=3,customers=3,sales=2},Rules,nil,ledger))
 local first = index == 1 and a or r
 local second = index == 1 and r or a
 local completedOwner, completedViewer = first.join(ownerId), first.join(viewerId)
 first.send(completedOwner,"show",0)
 assert(#first.messages[completedViewer].items==1)
 local resumed=first.call(completedOwner,"restart",nil,0)
 assert(resumed.ok and resumed.state.phase=="waiting" and resumed.state.money==650 and resumed.trial.status=="active" and resumed.trial.day==1)
 assert(#first.messages[completedViewer].items==0 and #records["player_"..ownerId].exhibition.instances.records==1)
 assert(not first.call(completedOwner,"restart",nil,0).ok)
 first.leave(completedOwner) first.leave(completedViewer)
 local restored=second.join(ownerId)
 local current=second.call(restored,"get")
 assert(current.ok and current.trial.day==1 and current.state.money==650 and #records["player_"..ownerId].exhibition.instances.records==1)
 second.send(restored,"view")
 assert(not second.messages[restored].own)
 second.leave(restored)
end
-- Valid but reachability-unproven: cap plus exhausted sales and already-owned item.
-- No attempted completion may charge, remove, fabricate a record or alter the snapshot.
local function equal(a,b)
 if type(a) ~= type(b) then return false end
 if type(a) ~= "table" then return a == b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k] == nil then return false end end
 return true
end
for _, current in {a,r} do
 for _, item in {"musicBox","pocketWatch"} do
  for _, phase in {"night","sell"} do
   local trade=Rules.newState(false)
   trade.itemId=item
   assert(Rules.apply(trade,"negotiate"))
   assert(Rules.apply(trade,"offer",350))
   if phase=="sell" then assert(Rules.apply(trade,"observe")); assert(Rules.apply(trade,"store")) end
   assert(Rules.validState(trade))
   local id = 100 + writes
   records["player_"..id]=assert(InstanceCodec.encode(trade,{status="active",day=1,customers=2,sales=2},Rules,nil,full))
   local owner=current.join(id)
   local state=current.call(owner,"get")
   assert(state.ok and state.state.phase==phase and state.state.owned)
   if phase=="night" then
    state=current.call(owner,"observe",nil,state.state.version)
    assert(state.ok and state.state.owned)
    state=current.call(owner,"store",nil,state.state.version)
    assert(state.ok and state.state.phase=="sell" and state.state.owned)
   end
   local saved=clone(records["player_"..id])
   local beforeWrites=writes
   local version=state.state.version
   for _=1,2 do
    local blocked=current.call(owner,"display",nil,version)
    assert(not blocked.ok and blocked.message=="전시 기록이 가득 찼고 오늘 판매 기회도 다 썼어요.")
   end
   for _, action in {{"sell","general"},{"sell","collector"},{"decline",nil},{"next",nil},{"restart",nil}} do
    assert(not current.call(owner,action[1],action[2],version).ok)
   end
   assert(writes==beforeWrites and equal(saved,records["player_"..id]))
   current.leave(owner)
   local other=current==a and r or a
   owner=other.join(id)
   local reloaded=other.call(owner,"get")
   assert(reloaded.ok and reloaded.state.phase=="sell" and reloaded.state.owned and reloaded.state.money==saved.trade.money)
   assert(reloaded.trial.sales==2 and #records["player_"..id].exhibition.instances.records==40 and equal(saved,records["player_"..id]))
   other.leave(owner)
  end
 end
end
-- In a fresh single-session flow, two sales close two customers before the quota gate.
for _, current in {a,r} do
 for _, initialItem in {"musicBox","pocketWatch"} do
  local id=300+writes
  local fresh=Rules.newState(true) fresh.itemId=initialItem
  records["player_"..id]=assert(InstanceCodec.encode(fresh,InstanceCodec.fresh(),Rules,nil,full))
  local owner=current.join(id)
  local version=0
  for sale=1,2 do
   for _, action in {{"start",nil},{"negotiate",nil},{"offer",350},{"observe",nil},{"store",nil},{"sell","general"},{"next",nil}} do
    local result=current.call(owner,action[1],action[2],version)
    assert(result.ok, tostring(action[1]).." "..tostring(result.message))
    version=result.state.version
   end
  end
  local third=current.call(owner,"start",nil,version)
  assert(third.ok and third.state.phase=="inspect" and third.trial.customers==2 and third.trial.sales==2)
  local denied=current.call(owner,"negotiate",nil,third.state.version)
  assert(not denied.ok and denied.state.phase=="inspect" and not denied.state.owned)
  current.leave(owner)
 end
end
-- With one known sale or an unknown historical count, existing sale behavior remains unchanged.
for _, current in {a,r} do
 for _, item in {"musicBox","pocketWatch"} do
  for _, quota in {1,"unknown"} do
   local id=200 + writes
   records["player_"..id]=assert(InstanceCodec.encode(sell(item),{status="active",day=1,customers=2,sales=quota},Rules,nil,full))
   local owner=current.join(id)
   local blocked=current.call(owner,"display",nil,0)
   assert(not blocked.ok and blocked.message=="전시 기록이 가득 찼어요. 팔 수 있어요.")
   local sold=current.call(owner,"sell","general",0)
   assert(sold.ok and sold.state.phase=="closed" and #records["player_"..id].exhibition.instances.records==40)
   assert(sold.trial.sales==(quota=="unknown" and "unknown" or 2))
   current.leave(owner)
  end
 end
end
print("Instance records, counts, v4 fencing, consent, cap, races and recovery passed")
