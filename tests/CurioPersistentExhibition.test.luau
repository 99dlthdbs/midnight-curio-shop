-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Rules = require("../src/shared/CurioRules")
local Base = require("../src/server/CurioProgressEnvelope")
local Recovery = require("../src/server/CurioRecoveryProgress")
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
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return false end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() return "token" end}}
 local position=setmetatable({}, {__sub=function() return {Magnitude=0} end})
 local part={Position=position,IsA=function(_,kind) return kind=="BasePart" end}
 local workspace={FindFirstChild=function() return {FindFirstChild=function() return part end} end}
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return name == "CurioPersistentEnvelope" and codec or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fs.readFile(path),{environment=env})()
 return {join=function(id) local p={UserId=id,DisplayName="P"..id,Character={FindFirstChild=function() return part end,FindFirstChildOfClass=function() return {Health=100} end}} added(p) return p end,leave=function(p) removed(p) end,
  call=function(p,a,v,version) now+=3 return remote.OnServerInvoke(p,a,v,version) end,
  send=function(p,a,version) now+=2 handler(p,a,version) end, messages=messages}
end
local a=server("src/server/CurioPersistentActive.server.luau",Persistent)
local r=server("src/server/CurioPersistentRecovery.server.luau",Persistent)
local old=server("src/server/CurioThreeDayServer.server.luau",Base)
-- Legacy unknowns are never reconstructed from counts or the current display model.
records.player_1=sell("musicBox") records.player_2=sell("pocketWatch")
local p=a.join(1) local q=a.join(2)
a.send(p,"view") assert(#a.messages[q].items==0 and a.messages[p].unknown)
a.send(p,"show",0) assert(#a.messages[q].items==0)
local beforeWrites=writes
local first=a.call(p,"display",nil,0)
assert(writes == beforeWrites + 1, "one atomic key update for trade and exhibition")
assert(first.ok and first.state.money==650 and first.state.displayed==nil and first.trial.status=="legacy")
assert(records.player_1.format=="curio-progress-envelope-v3" and records.player_1.exhibition.types.musicBox and records.player_1.exhibition.historyUnknown)
assert(records.player_1.trade.future.nested.keep=="trade" and records.player_1.trade.money==650 and records.player_1.trade.version==1 and not records.player_1.exhibition.types.pocketWatch)
assert(not a.call(p,"display",nil,0).ok)
a.send(p,"show",1) assert(#a.messages[q].items==1 and a.messages[q].items[1].item=="musicBox" and a.messages[q].items[1].partial)
assert(#a.messages[p].mine==1 and a.messages[p].mine[1]=="musicBox" and a.messages[q].mine and #a.messages[q].mine==0)
for k in a.messages[q].items[1] do assert(k=="name" or k=="item" or k=="partial") end
assert(not a.messages[q].own)
a.send({UserId=1},"hide") assert(#a.messages[q].items==1)
a.send(p,"hide") assert(#a.messages[q].items==0)
a.send(p,"show",999) assert(#a.messages[q].items==0)
a.send(p,"show",1) assert(#a.messages[q].items==1)
assert(a.call(p,"next",nil,1).ok) assert(#a.messages[q].items==0)
a.send(p,"show",2) assert(#a.messages[q].items==1) -- recorded item, not current trade
a.leave(p) a.leave(q)
-- Recovery reads the same record after reconnect and starts private.
local pr=r.join(1) local qr=r.join(2)
r.send(pr,"view") assert(not r.messages[pr].own and #r.messages[qr].items==0 and r.messages[pr].unknown)
r.send(pr,"show",2) assert(#r.messages[qr].items==1 and r.messages[qr].items[1].item=="musicBox")
during=function() r.send(qr,"view") assert(#r.messages[qr].items==0) end
mode="during" assert(r.call(pr,"start",nil,2).ok and records.player_1.trade.version==3) mode="normal" during=nil
assert(#r.messages[qr].items==1, "a temporary busy projection must be republished")
assert(records.player_1.exhibition.types.musicBox and records.player_1.trade.money==650)
local other=r.call(qr,"display",nil,0) assert(other.ok)
r.send(qr,"show",1) assert(#r.messages[pr].items==1 and r.messages[pr].items[1].item=="pocketWatch")
r.send(pr,"hide") assert(#r.messages[qr].items==0 and #r.messages[pr].items==1)
r.leave(pr) r.leave(qr)
local again=a.join(2) local viewer=a.join(1)
assert(a.call(viewer,"get").state.version==3)
assert(a.call(viewer,"negotiate",nil,3).ok and records.player_1.trade.version==4)
assert(records.player_1.exhibition.types.musicBox and records.player_1.trade.money==650)
a.send(again,"view") assert(not a.messages[again].own and #a.messages[viewer].items==0)
a.send(again,"show",1) assert(#a.messages[viewer].items==1 and a.messages[viewer].items[1].item=="pocketWatch")
a.leave(again) a.leave(viewer)
-- Confirmed previous wrapper cannot be read by the frozen PR49 v2 server.
local incompatible=old.join(1) assert(not old.call(incompatible,"get").ok) old.leave(incompatible)
-- Two stale sessions race: only one transition and one recorded type is committed.
records.player_3=sell("musicBox")
local x=a.join(3) local y=r.join(3)
assert(a.call(x,"display",nil,0).ok)
assert(not r.call(y,"display",nil,0).ok)
assert(records.player_3.exhibition.types.musicBox and records.player_3.trade.version==1)
a.leave(x) r.leave(y)
-- Error before commit and lost response are not interpreted as an outcome.
records.player_4=sell("pocketWatch") local z=a.join(4)
mode="before" assert(not a.call(z,"display",nil,0).ok and records.player_4.phase=="sell")
a.leave(z) mode="normal" z=a.join(4) assert(a.call(z,"get").state.phase=="sell")
mode="lost" assert(not a.call(z,"display",nil,0).ok and records.player_4.format=="curio-progress-envelope-v3")
assert(not a.call(z,"get").ok) a.leave(z) mode="normal" z=r.join(4)
local found=r.call(z,"get") assert(found.ok and found.state.phase=="closed" and found.state.version==1)
r.send(z,"view") assert(not r.messages[z].own) local t=r.join(5) r.send(z,"show",1)
assert(#r.messages[t].items==1 and r.messages[t].items[1].item=="pocketWatch")
assert(not r.call(z,"display",nil,0).ok) r.leave(z) r.leave(t)
-- Sharing is withdrawn if a new display may add a type, then requires renewed consent.
local known={version=1,historyUnknown=true,types={musicBox=true}}
records.player_11=assert(Persistent.encode(sell("pocketWatch"),{status="legacy"},Rules,nil,known))
local owner=a.join(11) local spectator=a.join(12)
a.send(owner,"show",0) assert(#a.messages[spectator].items==1)
mode="before" assert(not a.call(owner,"display",nil,0).ok and #a.messages[spectator].items==0)
assert(a.messages[owner].mine == "error")
a.leave(owner) mode="normal" owner=a.join(11)
a.send(owner,"view") assert(not a.messages[owner].own and #a.messages[owner].mine==1)
a.send(owner,"show",0) assert(#a.messages[spectator].items==1)
mode="lost" assert(not a.call(owner,"display",nil,0).ok and #a.messages[spectator].items==0)
assert(records.player_11.exhibition.types.musicBox and records.player_11.exhibition.types.pocketWatch)
a.leave(owner) mode="normal" owner=a.join(11)
a.send(owner,"view") assert(not a.messages[owner].own and #a.messages[owner].mine==2 and #a.messages[spectator].items==0)
a.send(owner,"show",1) assert(#a.messages[spectator].items==2)
a.send(owner,"show",1) assert(#a.messages[spectator].items==2)
a.leave(owner) a.leave(spectator)
-- Repeated types remain a set of known kinds, not an asserted instance count.
records.player_13=assert(Persistent.encode(sell("musicBox"),{status="legacy"},Rules,nil,known))
local duplicate=a.join(13) assert(a.call(duplicate,"display",nil,0).ok)
local count=0 for id in records.player_13.exhibition.types do if id=="musicBox" or id=="pocketWatch" then count+=1 end end
assert(count==1 and records.player_13.exhibition.types.musicBox) a.leave(duplicate)
-- If v3 wins first, an already-loaded checked v2 writer must not overwrite it.
records.player_14=sell("musicBox")
local oldLoaded=old.join(14) local newLoaded=a.join(14)
assert(a.call(newLoaded,"display",nil,0).ok)
assert(not old.call(oldLoaded,"display",nil,0).ok and records.player_14.format=="curio-progress-envelope-v3")
assert(records.player_14.exhibition.types.musicBox and records.player_14.trade.version==1)
old.leave(oldLoaded) a.leave(newLoaded)
-- Re-entry into UpdateAsync must not duplicate a committed display.
records.player_15=sell("pocketWatch") local retried=a.join(15)
mode="retry" assert(a.call(retried,"display",nil,0).ok) mode="normal"
assert(records.player_15.trade.version==1 and records.player_15.exhibition.types.pocketWatch)
assert(not a.call(retried,"display",nil,0).ok) a.leave(retried)
-- Checked v2 writer that commits first produces no inferable item history.
records.player_6=sell("musicBox") local stale=a.join(6) local prior=old.join(6)
assert(old.call(prior,"display",nil,0).ok) assert(not a.call(stale,"display",nil,0).ok)
a.leave(stale) old.leave(prior) local reload=a.join(6) local observer=a.join(7)
a.send(reload,"view") assert(a.messages[reload].unknown and #a.messages[observer].items==0)
a.send(reload,"show",1) assert(#a.messages[observer].items==0)
a.leave(reload) a.leave(observer)
-- Unknown fields and name collisions are preserved or rejected, never overwritten.
local trade=sell("musicBox") local priorV2=assert(Base.encode(trade,{status="legacy"},Rules))
priorV2.future={nested="envelope"} priorV2.progress.future={keep=true} priorV2.exhibition={unowned="collision"}
assert(not Persistent.decode(priorV2,Rules))
priorV2.exhibition=nil local st,progress,ledger=Persistent.decode(priorV2,Rules)
assert(ledger.historyUnknown and not ledger.types.musicBox)
ledger=assert(Persistent.record(ledger,"musicBox")) ledger.future={note="keep"} ledger.types.future={note="keep"}
local out=assert(Persistent.encode(st,progress,Rules,priorV2,ledger))
assert(out.future.nested=="envelope" and out.progress.future.keep and out.trade.future.nested.keep=="trade")
local st2,prog2,led2=Persistent.decode(out,Rules)
assert(led2.future.note=="keep" and led2.types.future.note=="keep")
local againLedger=assert(Persistent.record(led2,"musicBox"))
assert(againLedger.types.musicBox and not againLedger.types.pocketWatch and againLedger.types.future.note=="keep")
assert(not Base.decode(out,Rules) and Persistent.encode(st2,prog2,Rules,out,againLedger))
local bad=clone(out) bad.exhibition.types.musicBox=false assert(not Persistent.decode(bad,Rules))
-- A v1 current-day count is unknown; an already-bought item can still be displayed.
local v1=assert(Base.encode(sell("pocketWatch"), {status="active",day=1,customers=2,sales=0}, Rules))
v1.format="curio-progress-envelope-v1" v1.progress.sales=nil records.player_8=v1
local oldCount=r.join(8) assert(r.call(oldCount,"get").trial.sales=="unknown")
local oldDone=r.call(oldCount,"display",nil,0)
assert(oldDone.ok and oldDone.trial.sales=="unknown" and records.player_8.exhibition.types.pocketWatch)
assert(records.player_8.exhibition.historyUnknown and records.player_8.trade.money==650)
r.leave(oldCount)
-- A legacy in-flight transaction with no explicit ID is never used as evidence of a specific type.
records.player_9=sell("musicBox") records.player_9.itemId=nil
local idless=a.join(9) local witness=a.join(10)
assert(a.call(idless,"display",nil,0).ok)
a.send(idless,"show",1) assert(#a.messages[witness].items==0 and records.player_9.exhibition.historyUnknown)
a.leave(idless) a.leave(witness)
-- A genuinely empty key records its first item without inventing unknown history.
local newPlayer=a.join(16) local newViewer=a.join(17)
local sequence={{"start",nil},{"negotiate",nil},{"offer",350},{"observe",nil},{"store",nil},{"display",nil}}
for index, step in sequence do assert(a.call(newPlayer,step[1],step[2],index-1).ok) end
assert(records.player_16.format=="curio-progress-envelope-v3" and not records.player_16.exhibition.historyUnknown)
assert(records.player_16.exhibition.types.musicBox and records.player_16.trade.money==650 and records.player_16.trade.version==6)
a.send(newPlayer,"show",6) assert(#a.messages[newViewer].items==1 and not a.messages[newViewer].items[1].partial)
a.leave(newPlayer) a.leave(newViewer)
-- First-ever record is known empty, not inferred from old counts.
local fresh=Persistent.freshLedger() assert(not fresh.historyUnknown and not fresh.types.musicBox)
print("Persistent exhibition atomic records, unknown history, fencing and isolation passed")
