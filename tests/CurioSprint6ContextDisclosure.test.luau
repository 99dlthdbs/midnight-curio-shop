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


-- Run serialized UI creation and actual button Activated handlers against the
-- serialized server; geometry and services are lightweight doubles.
local client=fs.readFile(assert(process.args[2]))
local begin=assert(client:find("local function invoke(action, value)",1,true))
local finish=assert(client:find("local drag = PreviewDrag.new()",begin,true))
local function signal()
 local calls={}
 return {Connect=function(_,fn) table.insert(calls,fn) end,fire=function(_,...) for _,fn in calls do fn(...) end end}
end
local function boot(width,height,id,topInset,bottomInset)
 local safeHeight=height-topInset-bottomInset
 local all={} local panel
 local function node(kind)
  local data={ClassName=kind,Children={},Activated=signal(),signals={},Visible=true}
  if kind=="ScrollingFrame" then data.AbsoluteSize={X=width*0.9,Y=safeHeight*0.9-28} end
  local object={}
  setmetatable(object,{
   __index=function(_,k)
    if k=="GetPropertyChangedSignal" then return function(_,name) data.signals[name]=data.signals[name] or signal() return data.signals[name] end end
    return data[k]
   end,
   __newindex=function(_,k,v)
    data[k]=v
    if k=="Parent" and type(v)=="table" and v.Children then table.insert(v.Children,object) end
    if data.signals[k] then data.signals[k]:fire() end
   end})
  table.insert(all,object) if kind=="ScrollingFrame" then panel=object end return object
 end
 local player=app.join(id) local calls={} local lose=false
 local state={open=nil,found={seam=false,shade=false}}
 local env={state=state,trade=nil,pending=false,locked=false,handedOff=false,gui=nil,status=nil,
  Players={LocalPlayer={WaitForChild=function() return node("PlayerGui") end}},
  Instance={new=node},UDim2={fromScale=function(x,y) return {X=x,Y=y} end,new=function(xs,xo,ys,yo) return {X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end},
  UDim={new=function(a,b) return {a,b} end},Color3={fromRGB=function(...) return {...} end},
  Enum={SortOrder={LayoutOrder="LayoutOrder"},AutomaticSize={Y="Y"},ScreenInsets={CoreUISafeInsets="core"},HorizontalAlignment={Center="center"}},Vector3={new=function(...) return {...} end,zero={}},
  CFrame={lookAt=function() return {} end},PaperLanternModel={create=function() return node("Model"),{},{},{} end},
  Candidate=require("../review/sprint6/Candidate"),handoff={Fire=function() end}}
 env.remote={InvokeServer=function(_,action,value,version)
  local result=app.call(player,action,value,version)
  table.insert(calls,{action=action,value=value,version=version,result=result})
  if lose and action=="disclose" then lose=false error("lost") end
  return result
 end}
 local invoke=luau.load(client:sub(begin,finish-1).."\nreturn invoke",{environment=env})()
 local function findButton(text)
  for _,item in all do if item.ClassName=="TextButton" and item.Text==text then return item end end
  error("missing "..text)
 end
 return {panel=panel,all=all,find=findButton,invoke=invoke,calls=calls,lose=function() lose=true end}
end
for i,dimensions in {{320,240,36,0},{320,568,36,0},{565,338,58,0},{677,338,58,0},{1280,720,36,0}} do
 local c=boot(dimensions[1],dimensions[2],9100+i,dimensions[3],dimensions[4])
 local elements={} local layout
 for _,n in c.panel.Children do
  if n.ClassName=="UIListLayout" then layout=n else table.insert(elements,n) end
 end
 assert(layout.SortOrder=="LayoutOrder" and layout.HorizontalAlignment=="center")
 local screenGui=c.panel.Parent
 assert(screenGui.ScreenInsets=="core")
 local safeHeight=dimensions[2]-dimensions[3]-dimensions[4]
 local panelTop=dimensions[3]+c.panel.Position.Y.Scale*safeHeight+c.panel.Position.Y.Offset
 local bannerBottom=dimensions[3]+28
 assert(panelTop>=bannerBottom,"panel overlaps review banner")
 assert(c.panel.Size.Y.Offset==-28 and c.panel.Position.Y.Offset==28)
 table.sort(elements,function(a,b) return a.LayoutOrder<b.LayoutOrder end)
 assert(elements[1].ClassName=="TextLabel" and elements[1].Text:find("손님",1,true))
 assert(elements[4].ClassName=="ViewportFrame")
 local bottom=0
 for j=1,4 do assert(elements[j].LayoutOrder==j) bottom+=elements[j].Size.Y.Offset+4 end
 local previewTop=bottom-4-elements[4].Size.Y.Offset
 assert(previewTop<c.panel.AbsoluteSize.Y,"initial preview starts outside simulated panel")
 if dimensions[2]>=338 then assert(bottom-4<=c.panel.AbsoluteSize.Y,"initial preview clipped in simulated geometry") end
 for _,n in elements do
  assert(n.Size.X.Offset==-16,"content must leave room for scrollbar")
 end
 assert(elements[2].TextScaled and elements[2].TextWrapped and elements[2].Size.Y.Offset>=56)
 assert(#elements[2].Children==1 and elements[2].Children[1].ClassName=="UITextSizeConstraint" and elements[2].Children[1].MaxTextSize==18)
 for j=2,#elements do assert(elements[j-1].LayoutOrder<elements[j].LayoutOrder) end
 -- Model the LayoutOrder stack and a scroll that places the button in view.
 -- This checks calculated coordinates only; Activated below is a separate event.
 local markY=0
 for _,n in elements do
  if n.Text=="이음새 공개하기" then break end
  if n.Visible then markY+=n.Size.Y.Offset+4 end
 end
 local scroll=math.max(0,markY-(c.panel.AbsoluteSize.Y-44)/2)
 local markCenter=markY-scroll+22
 local statusCenter=markY-scroll-40
 assert(markCenter>=0 and markCenter<c.panel.AbsoluteSize.Y)
 assert(statusCenter>=0 and statusCenter<c.panel.AbsoluteSize.Y)
 local start=c.find("손님 맞기") start.Activated:fire()
 local function positionOf(text)
  local y=0
  for _,n in elements do
   if n.Text==text then return y end
   if n.Visible then y+=n.Size.Y.Offset+4 end
  end
  error("missing coordinate target")
 end
 local beforeQuestion=positionOf("이음새 공개하기")
 c.find("이음새 살펴보기").Activated:fire()
 local afterQuestion=positionOf("이음새 공개하기")
 assert(afterQuestion-beforeQuestion==96,"two answer rows move subsequent buttons")
 c.find("질문 닫기").Activated:fire()
 assert(positionOf("이음새 공개하기")==beforeQuestion)
 local mark=c.find("이음새 공개하기") local shade=c.find("불빛 공개하기")
 shade.Activated:fire()
 local rejected=c.calls[#c.calls] assert(rejected.action=="disclose" and rejected.value=="repair" and not rejected.result.ok)
 assert(shade.Text=="불빛 공개하기")
 c.invoke("answer",{clue="mark",answer="dot-diamond-dot"})
 local prev=c.calls[#c.calls].result.state.version
 local beforeResponse=positionOf("이음새 공개하기")
 mark.Activated:fire() local ok=c.calls[#c.calls]
 assert(ok.action=="disclose" and ok.value=="mark" and ok.version==prev and ok.result.ok and ok.result.state.disclosed.mark)
 assert(mark.Text=="이음새 공개 중 · 공개 취소")
 assert(positionOf(mark.Text)==beforeResponse,"response text must not move the button")
 local responseLabel
 for _,n in elements do if n.ClassName=="TextLabel" and n.Text==ok.result.message then responseLabel=n end end
 assert(responseLabel and responseLabel.LayoutOrder+1==mark.LayoutOrder,"response must be next to controls")
 assert(responseLabel.Size.Y.Offset==72 and responseLabel.TextScaled and responseLabel.TextWrapped)
 assert(#responseLabel.Children==1 and responseLabel.Children[1].MaxTextSize==18)
 mark.Activated:fire() assert(not c.calls[#c.calls].result.state.disclosed.mark and mark.Text=="이음새 공개하기")
 c.lose() local n=#c.calls mark.Activated:fire() assert(#c.calls==n+1)
 assert(mark.Text=="이음새 공개하기")
 local errorLabel
 for _,x in elements do if x.ClassName=="TextLabel" and x.Text:find("결과를 확인하지 못했어요",1,true) then errorLabel=x end end
 assert(errorLabel and errorLabel.LayoutOrder+1==mark.LayoutOrder)
 mark.Activated:fire() assert(#c.calls==n+1,"unknown result must block repeat mutation")
end
print("Lantern UI: ordered context, five simulated sizes and disclosure activation/request/response/unknown passed")

-- Separate exhibition sharing boundary: server event and per-user projection.
local owner=app.join(12001) local viewer=app.join(12002)
local result=app.call(owner,"get")
for _,step in {{"start"},{"negotiate"},{"offer",350},{"observe"},{"store"},{"display"}} do
 result=app.call(owner,step[1],step[2],result.state.version)
 assert(result.ok,tostring(result.message))
end
app.send(owner,"show",result.state.version-1)
assert(not app.messages[owner].own and #app.messages[viewer].items==0)
app.send(owner,"show",result.state.version)
assert(app.messages[owner].own and #app.messages[viewer].items==1 and app.messages[viewer].items[1].item=="paperLantern")
assert(app.messages[owner].mine[1].item=="paperLantern")
app.send(owner,"hide")
assert(not app.messages[owner].own and #app.messages[viewer].items==0)
print("Exhibition server: stale/confirmed show and hide projections passed")
