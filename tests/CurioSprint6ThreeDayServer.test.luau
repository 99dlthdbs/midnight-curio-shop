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
 local services={Players=players,DataStoreService={GetDataStore=function() return store end},RunService={IsStudio=function() return true end},ReplicatedStorage={WaitForChild=function(_, n) if n=="Sprint6Modules" then return {WaitForChild=function(_, child) return child end} end return n end},HttpService={GenerateGUID=function() guid += 1 return tostring(guid) .. "-" .. tostring(now) end}}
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

local p=app.join(501) local other=app.join(502)
local witness=app.call(other,"get") local r=app.call(p,"get")
assert(r.ok and r.state.itemId=="paperLantern" and r.trial.day==1)
local function act(name,value)
 r=app.call(p,name,value,r.state.version)
 assert(r.ok, name..": "..tostring(r.message))
 return r
end
act("start")
act("answer",{clue="mark",answer="dot-diamond-dot"})
act("answer",{clue="repair",answer="3"})
act("negotiate") act("offer",300)
assert(r.state.phase=="counter")
act("counterReject") assert(r.state.phase=="negotiate")
act("offer",300) assert(r.state.phase=="counter")
act("counterAccept") assert(r.state.phase=="night" and r.state.owned)
act("hold") assert(r.state.result=="held" and #r.pending==1 and r.pending[1].trade.itemId=="paperLantern")
local heldId=r.pending[1].id
act("next") assert(r.state.itemId=="musicBox" and r.state.phase=="waiting" and r.trial.customers==1)
app.leave(p) p=app.join(501) r=app.call(p,"get")
assert(r.ok and r.state.itemId=="musicBox" and #r.pending==1 and r.pending[1].id==heldId)
-- Finish the remaining two customers of day one, then all customers in days two and three.
for day=1,3 do
 local first=day==1 and 2 or 1
 for customer=first,3 do
  act("start")
  assert(r.state.itemId=="musicBox" or r.state.itemId=="pocketWatch")
  local token=r.storyToken
  assert(type(token)=="string")
  if day==1 and customer==2 then
   app.leave(p) p=app.join(501) r=app.call(p,"get")
   assert(r.ok and r.storyToken==token and r.storyPersisted)
   act("negotiate") act("offer",350) act("observe") act("store") act("sell","general")
  else act("decline") end
  if day~=3 or customer~=3 then act("next") end
 end
end
assert(r.trial.status=="complete" and r.trial.day==3 and r.trial.customers==3)
assert(#r.pending==1 and r.pending[1].ready)
local finalVersion=r.state.version
assert(not app.call(p,"start",nil,finalVersion).ok)
act("restart") assert(r.trial.day==1 and r.trial.customers==0 and r.state.phase=="waiting")
assert(#r.pending==1 and r.pending[1].id==heldId)
assert(app.call(other,"get").state.version==witness.state.version)
print("Three-day serialized server: counter reject/accept, hold, legacy customers, story, restart and isolation passed")

-- Execute this candidate's real client dispatcher and button callbacks against
-- the serialized server, including counter, hold and the confirmed handoff.
local client=fs.readFile(assert(process.args[2]))
assert(luau.load(client))
local begin=assert(client:find("local function invoke(action, value)",1,true))
local finish=assert(client:find('gui = Instance.new("ScreenGui")',begin,true))
local buttonsBegin=assert(client:find('one = button("", function()',1,true))
local buttonsEnd=assert(client:find('refresh()\ninvoke("get")',buttonsBegin,true))
local function startClient(id, loseNext)
 local player=app.join(id) local state={open=nil,found={seam=false,shade=false}}
 local calls, handoffs=0,0 local buttons={}
 local env={state=state,trade=nil,pending=false,locked=false,handedOff=false,gui={Enabled=true},status={Text=""},refresh=function() end,
  Candidate=require("../review/sprint6/Candidate"),handoff={Fire=function() handoffs+=1 end}}
 env.remote={InvokeServer=function(_,action,value,version)
  calls+=1 local result=app.call(player,action,value,version)
  if loseNext and action=="next" then loseNext=false error("simulated lost response") end
  return result
 end}
 env.constrainStatus=function() end
 env.label=function(text) return {Text=text} end
 env.button=function(name,fn) local button={fn=fn,Text=name} buttons[name]=button return button end
 local invoke,one,two=luau.load(client:sub(begin,finish-1).."\n"..client:sub(buttonsBegin,buttonsEnd-1).."\nreturn invoke,one,two",{environment=env})()
 return {invoke=invoke,one=one,two=two,buttons=buttons,state=state,env=env,counts=function() return calls,handoffs end,player=player}
end
local function playUntilHold(c)
 c.invoke("get") c.buttons["손님 맞기"].fn()
 c.env.Candidate.open(c.state,"seam") c.one.fn() assert(c.state.found.seam)
 c.env.Candidate.open(c.state,"shade") c.two.fn() assert(not c.state.found.shade) c.one.fn() assert(c.state.found.shade)
 c.buttons["가격 정하기"].fn() c.buttons["시험 제안 300"].fn()
 assert(app.call(c.player,"get").state.phase=="counter")
 c.buttons["역제안 거절"].fn() c.buttons["시험 제안 300"].fn() c.buttons["역제안 수락"].fn()
 assert(app.call(c.player,"get").state.phase=="night")
 c.buttons["거래 물건 보관"].fn() assert(app.call(c.player,"get").state.result=="held")
end
local c=startClient(503,false) playUntilHold(c)
c.buttons["다음 손님"].fn() local n, h=c.counts() assert(h==1 and not c.env.gui.Enabled)
c.buttons["손님 맞기"].fn() local n2,h2=c.counts() assert(n2==n and h2==1)
local lost=startClient(504,true) playUntilHold(lost)
lost.buttons["다음 손님"].fn() local before,handed=lost.counts() assert(handed==0 and lost.env.gui.Enabled)
lost.buttons["손님 맞기"].fn() local after=lost.counts() assert(after==before)
lost.buttons["다시 확인"].fn() local _,confirmed=lost.counts() assert(confirmed==1 and not lost.env.gui.Enabled)
print("Client counter/hold and confirmed-only handoff, including lost reply, passed")

local legacy=fs.readFile(assert(process.args[3]))
assert(luau.load(legacy),"serialized legacy client compiles")
assert(legacy:find('entry.item == "paperLantern" and "종이 등"',1,true))
assert(legacy:find('entry.itemId == "paperLantern" and "종이 등"',1,true))
assert(legacy:find('entry.item == "musicBox" and musicModel or nil',1,true),"no legacy model for paper lantern")
local launch=fs.readFile(assert(process.args[4])) assert(luau.load(launch))
assert(launch:find('gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets',1,true))
assert(launch:find('banner.Size = UDim2.new(1, 0, 0, 28)',1,true))
local routeStart=assert(launch:find('local busy, legacyLoaded, lanternLoaded',1,true))
local routeEnd=assert(launch:find('retry.Activated:Connect(route)',routeStart,true))
local current="paperLantern" local launches={} local fail=false
local routeEnv={retry={},script={Parent={}},remote={InvokeServer=function()
 if fail then error("unavailable") end
 return {ok=true,state={itemId=current}}
end},ReplicatedStorage={WaitForChild=function(_,name)
 return {Clone=function() launches[name]=(launches[name] or 0)+1 return {} end}
end}}
local route=luau.load(launch:sub(routeStart,routeEnd-1).."\nreturn route",{environment=routeEnv})()
fail=true route() assert(routeEnv.retry.Visible and not next(launches))
fail=false route() assert(launches.Sprint6LanternTemplate==1)
current="unknown" route() assert(routeEnv.retry.Visible and not launches.Sprint6LegacyTemplate)
current=nil route() assert(routeEnv.retry.Visible and not launches.Sprint6LegacyTemplate)
current="musicBox" route() assert(launches.Sprint6LegacyTemplate==1)
route() assert(launches.Sprint6LegacyTemplate==1)
print("Serialized launcher routes confirmed item once and blocks unknown or unavailable state")
