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
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return true end},ReplicatedStorage={WaitForChild=function(_, n) return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end}}
 local position=setmetatable({}, {__sub=function() return {Magnitude=0} end})
 local part={Position=position,IsA=function(_,kind) return kind=="BasePart" end}
 local workspace={FindFirstChild=function() return {FindFirstChild=function() return part end} end}
 local env={game={GetService=function(_, n) return services[n] end},workspace=workspace,os={clock=function() return now end},task={spawn=function(f,...) f(...) end},require=function(name) return (name == "ReviewEnvelope" or name == "CurioIssuedEnvelope" or name == "CurioDeletionEnvelope" or name == "CurioLosslessEnvelope" or name == "CurioStoryEnvelope" or name == "CurioRetainedEnvelope" or name == "CurioEarlyCloseEnvelope" or name == "CurioCarryEnvelope" or name == "CurioPendingEnvelope" or name == "CurioInstanceEnvelope" or name == "CurioPersistentEnvelope") and codec or (name == "CurioPendingActions" and PendingActions) or (name == "CurioProgressEnvelope" and Base or (name == "CurioRecoveryProgress" and Recovery or Rules)) end,Instance={new=function(kind)
  if kind == "RemoteFunction" then remote={} return remote end
  return {OnServerEvent={Connect=function(_, f) handler=f end},FireClient=function(_, p, items, own, unknown, mine) messages[p]={items=clone(items),own=own,unknown=unknown,mine=clone(mine)} end}
 end}}
 luau.load(fs.readFile(path),{environment=env})()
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

local process=require("@lune/process")
local serialized=fs.readFile(assert(process.args[1]))
local requested={}
luau.load(serialized,{environment={game={GetService=function(_,name)
 table.insert(requested,name)
 assert(name=="RunService")
 return {IsStudio=function() return false end}
end}}})()
assert(#requested==1, "server must stop before accessing any other service outside Studio")
local app=server(assert(process.args[1]),Codec)
local p=app.join(4567) local w=app.join(7654)
local r=app.call(p,"get") assert(r.ok and r.state.itemId=="paperLantern" and r.state.phase=="waiting")
local witness=app.call(w,"get") assert(witness.ok and witness.state.itemId=="paperLantern")
r=app.call(p,"start",nil,r.state.version) assert(r.ok and r.trial.request.clue=="repair")
r=app.call(p,"answer",{clue="mark",answer="dot-diamond-dot"},r.state.version) assert(r.ok and r.state.discovered.mark and not r.trial.request.done)
r=app.call(p,"answer",{clue="repair",answer="1"},r.state.version) assert(r.ok and not r.state.discovered.repair)
r=app.call(p,"answer",{clue="repair",answer="3"},r.state.version) assert(r.ok and r.state.discovered.repair and r.trial.request.done)
r=app.call(p,"disclose","mark",r.state.version) assert(r.ok)
r=app.call(p,"disclose","repair",r.state.version) assert(r.ok)
r=app.call(p,"negotiate",nil,r.state.version) assert(r.ok)
r=app.call(p,"offer",350,r.state.version) assert(r.ok and r.state.owned)
r=app.call(p,"observe",nil,r.state.version) assert(r.ok)
r=app.call(p,"store",nil,r.state.version) assert(r.ok)
app.leave(p) p=app.join(4567) r=app.call(p,"get") assert(r.ok and r.state.phase=="sell" and r.state.owned)
r=app.call(p,"display",nil,r.state.version) assert(r.ok and r.state.result=="display")
assert(app.call(w,"get").state.version==witness.state.version)
print("Serialized guarded server: remote, new item, request, trade, display and reconnect passed")

-- Execute the actual linked client's remote dispatcher and answer callbacks against
-- the serialized guarded server, with lightweight GUI and remote stand-ins.
local clientSource=fs.readFile("review/sprint6/LinkedClient.client.luau")
assert(luau.load(clientSource),"linked client compiles")
local begin=assert(clientSource:find("local function invoke(action, value)",1,true))
local finish=assert(clientSource:find("local gui =",begin,true))
local answerBegin=assert(clientSource:find('one = button("", function()',1,true))
local answerEnd=assert(clientSource:find('button("질문 닫기"',answerBegin,true))
local player=app.join(8888)
local state={open=nil,found={seam=false,shade=false}}
local env={state=state,trade=nil,pending=false,locked=false,status={Text=""},refresh=function() end,
 Candidate=require("../review/sprint6/Candidate"),remote={InvokeServer=function(_, action,value,version) return app.call(player,action,value,version) end},
 button=function(_,callback) return {fn=callback} end}
local invoke,one,two=luau.load(clientSource:sub(begin,finish-1).."\n"..clientSource:sub(answerBegin,answerEnd-1).."\nreturn invoke,one,two",{environment=env})()
invoke("get") invoke("start")
env.Candidate.open(state,"seam") one.fn() assert(state.found.seam and state.open==nil)
env.Candidate.open(state,"shade") two.fn() assert(not state.found.shade and state.open=="shade")
one.fn() assert(state.found.shade and state.open==nil)
invoke("negotiate") invoke("offer",350) assert(app.call(player,"get").state.phase=="night")
print("Linked client dispatcher and answer callbacks reached serialized server")

local quota=app.join(9999) local q=app.call(quota,"get")
for round=1,2 do
 for _,step in {{"start"},{"negotiate"},{"offer",350},{"observe"},{"store"},{"sell","general"},{"next"}} do
  q=app.call(quota,step[1],step[2],q.state.version)
  assert(q.ok, "round "..round.." action "..step[1].." "..tostring(q.message))
 end
end
q=app.call(quota,"start",nil,q.state.version) assert(q.ok and q.trial.sales==2)
local blocked=app.call(quota,"negotiate",nil,q.state.version) assert(not blocked.ok and blocked.state.version==q.state.version)
print("Serialized guarded server: day-three two-sale limit passed")
