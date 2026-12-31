-- Actual candidate servers, isolated in-memory store and two-user event projections.
local fs, luau, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/serde")

-- Test-only adaptations of existing sources; never loaded by a game project.
local function replace(source, old, new)
 local at=source:find(old, 1, true)
 assert(at, "fixture source anchor missing: "..old)
 return source:sub(1,at-1)..new..source:sub(at+#old)
end
local function fixture(path)
 local s=fs.readFile(path)
 if path:find("CurioRules.luau",1,true) then
  s=replace(s, 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch"', 's.itemId ~= "musicBox" and s.itemId ~= "pocketWatch" and s.itemId ~= "paperLantern"')
 elseif path:find("CurioPersistentEnvelope.luau",1,true) then
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'id == "musicBox" or id == "pocketWatch"', 'id == "musicBox" or id == "pocketWatch" or id == "paperLantern"')
 elseif path:find("CurioInstanceEnvelope.luau",1,true) then
  s=replace(s, 'r.item ~= "musicBox" and r.item ~= "pocketWatch"', 'r.item ~= "musicBox" and r.item ~= "pocketWatch" and r.item ~= "paperLantern"')
  s=replace(s, 'item ~= "musicBox" and item ~= "pocketWatch"', 'item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern"')
 elseif path:find("CurioPendingEnvelope.luau",1,true) then
  s=replace(s, 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch"', 'r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch" and r.origin.itemId ~= "paperLantern"')
 elseif path:find("CurioPendingActions.luau",1,true) then
  s=replace(s, 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch"', 'state.itemId ~= "musicBox" and state.itemId ~= "pocketWatch" and state.itemId ~= "paperLantern"')
 elseif path:find("CurioStoryEnvelope.luau",1,true) then
  s=replace(s, 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch"', 'trade.itemId=="musicBox" or trade.itemId=="pocketWatch" or trade.itemId=="paperLantern"')
 elseif path:find("CurioIssuedEnvelope.luau",1,true) then
  s=replace(s, 'e.item~="musicBox" and e.item~="pocketWatch"', 'e.item~="musicBox" and e.item~="pocketWatch" and e.item~="paperLantern"')
 elseif path:find("CurioInstanceActive.server.luau",1,true) or path:find("CurioInstanceRecovery.server.luau",1,true) then
  s=replace(s, '{musicBox = 0, pocketWatch = 0}, {musicBox = 0, pocketWatch = 0}', '{musicBox = 0, pocketWatch = 0, paperLantern = 0}, {musicBox = 0, pocketWatch = 0, paperLantern = 0}')
  s=replace(s, '{"musicBox", "pocketWatch"}', '{"musicBox", "pocketWatch", "paperLantern"}')
  s=replace(s, 'session.exhibitionLedger.types.pocketWatch or #session.exhibitionLedger.instances.records', 'session.exhibitionLedger.types.pocketWatch or session.exhibitionLedger.types.paperLantern or #session.exhibitionLedger.instances.records')
  s=replace(s, 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch"', 'nextState.itemId == "musicBox" or nextState.itemId == "pocketWatch" or nextState.itemId == "paperLantern"')
 end
 return s
end

local BaseRules = luau.load(fixture("src/shared/CurioRules.luau"))()
local Rules = luau.load(fixture("src/server/CurioPendingRules.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "rules" end} end}, require=function() return BaseRules end}})()
local Base = require("../src/server/CurioProgressEnvelope")
local Recovery = require("../src/server/CurioRecoveryProgress")
local PendingActions = luau.load(fixture("src/server/CurioPendingActions.luau"))()
local Persistent = luau.load(fixture("src/server/CurioPersistentEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "base" end} end}, require=function() return Base end}})()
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
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return (name == "ReviewEnvelope" or name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fixture(path),{environment=env})()
 return {join=function(id) local p={UserId=id,DisplayName="P"..id,Character={FindFirstChild=function() return part end,FindFirstChildOfClass=function() return {Health=100} end}} added(p) return p end,leave=function(p) removed(p) end,
  call=function(p,a,v,version) now+=3 return remote.OnServerInvoke(p,a,v,version) end,
  send=function(p,a,version) now+=2 handler(p,a,version) end, messages=messages}
end
local InstanceCodec = luau.load(fixture("src/server/CurioInstanceEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "persistent" end} end}, require=function() return Persistent end}})()
local V5Codec = luau.load(fixture("src/server/CurioPendingEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "instance" end} end}, require=function() return InstanceCodec end}})()
local V6Codec = luau.load(fixture("src/server/CurioCarryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v5" end} end}, require=function() return V5Codec end}})()
local V7Codec = luau.load(fixture("src/server/CurioEarlyCloseEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v6" end} end}, require=function() return V6Codec end}})()
local V8Codec = luau.load(fixture("src/server/CurioRetainedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v7" end} end}, require=function() return V7Codec end}})()
local V9Codec = luau.load(fixture("src/server/CurioStoryEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v8" end} end}, require=function() return V8Codec end}})()
local V10Codec = luau.load(fixture("src/server/CurioLosslessEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v9" end} end}, require=function() return V9Codec end}})()
local V11Codec = luau.load(fixture("src/server/CurioDeletionEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v10" end} end}, require=function() return V10Codec end}})()
local Codec = luau.load(fixture("src/server/CurioIssuedEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "v11" end} end}, require=function() return V11Codec end}})()
local PreviousCodec = Codec
Codec = luau.load(fs.readFile("review/sprint6/ReviewEnvelope.luau"), {environment={game={GetService=function() return {WaitForChild=function() return "previous" end} end},require=function() return PreviousCodec end}})()
local active=server('src/server/CurioInstanceActive.server.luau',Codec)
local recovery=server('src/server/CurioInstanceRecovery.server.luau',Codec)

local id=800000
for _,first in {active,recovery} do
 local second=first==active and recovery or active
 for _,case in {"before","lost","conflict","retry"} do
  id+=1 local key="player_"..id
  local state=Rules.newState(false) state.itemId="paperLantern" state.future={unknown={keep=true}}
  assert(Rules.apply(state,"negotiate")) assert(Rules.apply(state,"offer",300))
  assert(state.phase=="counter") assert(Rules.apply(state,"counterAccept"))
  records[key]=assert(Codec.encode(state,{status="active",day=1,customers=0,sales=0},Rules,nil,Codec.freshLedger()))
  records[key].outerFuture={keep=true}
  local p=first.join(id) local q=second.join(id) local witness=first.join(id+100000)
  local w=first.call(witness,"get") local before=first.call(p,"get") local stale=second.call(q,"get")
  assert(before.ok and stale.ok and before.state.phase=="night")
  local held
  if case=="conflict" then
   held=second.call(q,"hold",nil,stale.state.version) assert(held.ok)
   held=first.call(p,"hold",nil,before.state.version) assert(not held.ok)
  else
   mode=case held=first.call(p,"hold",nil,before.state.version) mode="normal"
   assert(held.ok==(case=="retry"))
  end
  first.leave(p) second.leave(q) p=second.join(id) local recovered=second.call(p,"get") assert(recovered.ok)
  assert(recovered.state.future.unknown.keep and records[key].outerFuture.keep)
  assert(#recovered.pending==(case=="before" and 0 or 1))
  assert((recovered.state.phase=="night")==(case=="before"))
  assert(first.call(witness,"get").state.version==w.state.version)
  first.leave(witness) second.leave(p)
 end
end
print("New lantern hold: prewrite failure, lost reply, stale conflict, retry and cross-server recovery passed")
