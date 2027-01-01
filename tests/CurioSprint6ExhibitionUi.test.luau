-- Execute the real panel wiring with service and UI doubles, not a rendered Studio view.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile(assert(require("@lune/process").args[1]))
local marker = assert(source:find("-- Same-server, opt-in view:", 1, true))
local function signal()
    local callbacks = {}
    return {Connect = function(_, fn) table.insert(callbacks, fn) end, fire = function(_, ...) for _, fn in callbacks do fn(...) end end}
end
local function node(kind)
    local data = {kind=kind, children={}, Activated=signal(), SelectionGained=signal(), signals={}}
    local object = {}
    return setmetatable(object, {
        __index = function(_, key)
            if key == "GetPropertyChangedSignal" then return function(_, name) data.signals[name] = data.signals[name] or signal() return data.signals[name] end end
            if key == "IsDescendantOf" then return function(_, ancestor) local at=data.Parent while at do if at == ancestor then return true end at=at.Parent end return false end end
            if key == "IsA" then return function(_, class) return data.kind == class or (class == "GuiObject" and (data.kind == "TextButton" or data.kind == "Frame")) end end
            if key == "GetChildren" then return function() return table.clone(data.children) end end
            if key == "_add" then return function(_, child) table.insert(data.children, child) end end
            if key == "_remove" then return function(_, child) for i=#data.children,1,-1 do if data.children[i] == child then table.remove(data.children,i) end end end end
            if key == "FindFirstChild" then return function(_, name) for _, child in data.children do if child.Name == name then return child end end end end
            if key == "Destroy" then return function() data.destroyed = true; if data.Parent then data.Parent:_remove(object) end end end
            return data[key]
        end,
        __newindex = function(_, key, value)
            data[key] = value
            if key == "Parent" and value and value._add then value:_add(object) end
            if data.signals[key] then data.signals[key]:fire() end
        end,
    })
end
local stop=assert(source:find("-- Private pending purchases",marker,true))
local function boot()
 local gui,stage,help,change=node("ScreenGui"),node("ScrollingFrame"),node("TextButton"),signal()
 help.Visible=false stage.Size={X={Scale=1,Offset=0},Y={Scale=1,Offset=-58}}
 stage.Visible,stage.ClipsDescendants,stage.CanvasPosition=true,false,{X=0,Y=25}
 local intro=node("TextLabel") intro.Position={Y={Offset=70}} intro.Size={Y={Offset=42}}
 local viewport={AbsoluteSize={X=677,Y=338},AbsolutePosition={X=0,Y=0},GetPropertyChangedSignal=function() return change end}
 local purse=node("TextLabel") purse.AbsolutePosition={X=866,Y=70} purse.AbsoluteSize={X=400,Y=42}
 local events,remote={}, {OnClientEvent=signal()}
 local guiService,figma,state={SelectedObject=nil},{mode=false},{version=7,phase="inspect"}
 local transfers,navigations={},{}
 function remote:FireServer(...) table.insert(events,{...}) end
 local function taggedModel(tag)
  local x=node("Model") x.Tag=tag x.GetBoundingBox=function() return {Position=0} end return x
 end
 local musicModel={Clone=function() return taggedModel("music") end}
 local watchModel={Clone=function() return taggedModel("watch") end}
 local paperFactory={create=function() return taggedModel("paper") end}
 local vector=setmetatable({}, {__index=function() return 1 end,__mul=function() return 1 end})
 local env={task={spawn=function(fn) fn() end,defer=function(fn) fn() end},ReplicatedStorage={WaitForChild=function(_,name) return name=="CurioExhibition" and remote or name end},require=function(name) assert(name=="PaperLanternModel") return paperFactory end,
 Instance={new=node},gui=gui,stage=stage,help=help,intro=intro,purse=purse,viewportMeasure=viewport,palette={cream=1,ink=2,muted=3},GuiService=guiService,figma=figma,state=state,
 keyboardEntry={transfer=function(_,a,b) table.insert(transfers,{a,b}) end,selectionGained=function(_,n,v) table.insert(navigations,{n,v}) end},musicModel=musicModel,watchModel=watchModel,
 Vector2={new=function(x,y) return {X=x,Y=y} end},Vector3={new=function() return vector end},CFrame={lookAt=function() return {} end},
 TextService={GetTextSize=function(_,text,size,font,bounds) return {Y=math.max(1,math.ceil(utf8.len(text)*size/bounds.X))*20} end},
 Enum={GuiNavigationDirection={None="None"}},UDim={new=function(x,y) return {x=x,y=y} end},
 UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo,X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end,
 fromOffset=function(x,y) return {xs=0,xo=x,ys=0,yo=y,X={Scale=0,Offset=x},Y={Scale=0,Offset=y}} end}}
 luau.load(source:sub(marker,stop-1),{environment=env})()
 local panel=assert(gui:FindFirstChild("ExhibitionPanel")) local open=assert(gui:FindFirstChild("ExhibitionOpen"))
 return {panel=panel,open=open,stage=stage,intro=intro,purse=purse,viewport=viewport,change=change,remote=remote,events=events,selection=guiService,figma=figma,state=state,transfers=transfers}
end
local a,b=boot(),boot()
for _,c in {a,b} do
 assert(c.open.Size.yo==44 and c.panel:FindFirstChild('Share').Size.yo==44 and c.panel:FindFirstChild('Hide').Size.yo==44)
 c.open.Activated:fire() assert(c.panel.Visible and c.stage.Size.X.Offset==-220)
end
local function list(c) for _,x in c.panel:GetChildren() do if x:IsA("ScrollingFrame") then return x end end error('no list') end
local function labels(c) local out={} for _,x in list(c):GetChildren() do if x:IsA('Frame') then table.insert(out,x:FindFirstChild('ItemLabel').Text) end end return out end
local ownA={name='내 전시',item='musicBox',ordinal=1,quantity=2}
local ownB={name='내 전시',item='pocketWatch',ordinal=1,quantity=2}
local otherA={name='Player1',item='musicBox',ordinal=1,quantity=2}
local otherB={name='Player2',item='pocketWatch',ordinal=1,quantity=2}
a.remote.OnClientEvent:fire({},false,true,{ownA}) b.remote.OnClientEvent:fire({},false,true,{ownB})
assert(#labels(a)==1 and #labels(b)==1)
a.panel:FindFirstChild('Share').Activated:fire() assert(a.events[#a.events][1]=='show' and a.events[#a.events][2]==7)
b.remote.OnClientEvent:fire({otherA},false,true,{ownB})
assert(#labels(b)==2 and labels(b)[1]=='Player1: 오르골 #1 · 새 기록 2개')
b.panel:FindFirstChild('Share').Activated:fire() a.remote.OnClientEvent:fire({otherB},true,true,{ownA})
assert(labels(a)[1]=='Player2: 회중시계 #1 · 새 기록 2개')
a.panel:FindFirstChild('Hide').Activated:fire() assert(a.events[#a.events][1]=='hide')
b.remote.OnClientEvent:fire({},true,true,{ownB}) assert(#labels(b)==1)
for _,c in {a,b} do
 local old=c.stage.CanvasPosition.Y
 for _,size in {{565,280},{565,338},{677,280},{677,338},{1280,662},{1280,720}} do
  c.viewport.AbsoluteSize={X=size[1],Y=size[2]} c.change:fire()
  assert(c.stage.CanvasPosition.Y==old)
  local count,total=0,0 for _,row in list(c):GetChildren() do if row:IsA('Frame') then count+=1 total+=row.Size.yo+4 end end
  assert(list(c).CanvasSize.yo==total and count>=1)
 end
 local tool=node('TextButton') tool.Visible,tool.Active,tool.Selectable,tool.Parent=true,true,true,c.stage
 c.open.Activated:fire() c.selection.SelectedObject=tool c.open.Activated:fire() assert(c.selection.SelectedObject==c.open)
 c.open.Activated:fire() assert(c.selection.SelectedObject==tool)
 c.stage.Visible=false
 assert(c.open.Position.xo==-282, 'wide entry keeps the exhibition opener left of appraisal')
 c.open.Activated:fire() assert(c.panel.Visible and c.open.Position.xo==-282)
 assert(c.panel.Position.xo==-282, 'wide panel must stay before the greeting')
 c.viewport.AbsoluteSize={X=900,Y=338} c.change:fire()
 list(c).CanvasPosition={Y=28}
 c.intro.Size={Y={Offset=92}}
 assert(c.panel.Position.yo>=170, 'greeting resize must reflow the fallback panel')
 assert(list(c).CanvasPosition.Y==28, 'reflow must not explicitly reset the list scroll')
 c.intro.Size={Y={Offset=42}}
 assert(c.panel.Position.yo>=120)
 c.stage.Visible=true assert(c.open.Position.xo==-12, 'compact trade preserves the previous opener position')
 c.viewport.AbsoluteSize={X=1280,Y=720} c.change:fire()
 assert(c.open.Position.xo==-422 and c.panel.Position.yo>=120)
 c.purse.AbsolutePosition={X=866,Y=110}
 assert(c.panel.Position.yo>=160, 'purse movement must reflow the open panel')
end
print('Instance exhibition UI: two player payloads, show/hide, resize, scroll and focus passed with doubles')

-- The generated legacy UI must render the supplied identity, including own and
-- other users, without substituting an unknown kind with an existing model.
local c=boot()
local paper={name="내 전시",item="paperLantern",ordinal=1,quantity=1}
local remotePaper={name="다른 손님",item="paperLantern",ordinal=1,quantity=1}
local unknown={name="미상",item="unknown",ordinal=1,quantity=1}
c.remote.OnClientEvent:fire({remotePaper,unknown},false,false,{ownA,ownB,paper})
local rows={} for _,row in list(c):GetChildren() do if row:IsA("Frame") then table.insert(rows,row) end end
assert(#rows==5)
local expected={"paper",false,"music","watch","paper"}
for i,row in ipairs(rows) do
 local view=row:FindFirstChild("ItemView") local actual
 for _,child in view:GetChildren() do if child:IsA("Model") then assert(not actual) actual=child.Tag end end
 assert(actual==expected[i] or (actual==nil and expected[i]==false),"wrong model at "..i)
 assert((view.CurrentCamera~=nil)==(expected[i]~=false))
end
assert(rows[1]:FindFirstChild("ItemLabel").Text:find("종이 등",1,true))
assert(rows[2]:FindFirstChild("ItemLabel").Text:find("종류 확인 안 됨",1,true))
assert(rows[5]:FindFirstChild("ItemLabel").Text:find("종이 등",1,true))
c.remote.OnClientEvent:fire({},false,true,{paper})
local after={} for _,row in list(c):GetChildren() do if row:IsA("Frame") then table.insert(after,row) end end
assert(#after==1 and after[1]~=rows[5],"updates replace old row")
print("Serialized exhibition UI: own/other lantern, legacy types and unknown row passed")
