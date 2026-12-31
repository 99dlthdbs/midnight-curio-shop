-- Execute the real panel wiring with service and UI doubles, not a rendered Studio view.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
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
local gui, stage, help, change = node("ScreenGui"), node("ScrollingFrame"), node("TextButton"), signal()
help.Visible = false
stage.Size = {X={Scale=1,Offset=0},Y={Scale=1,Offset=-58}}
stage.Visible, stage.ClipsDescendants, stage.CanvasPosition = true, false, {X=0,Y=25}
local viewport = {AbsoluteSize={X=677,Y=316}, GetPropertyChangedSignal=function() return change end}
local events, remote = {}, {OnClientEvent=signal()}
local guiService, figma, state = {SelectedObject=nil}, {mode=false}, {version=7,phase="closed"}
local transfers, navigations = {}, {}
function remote:FireServer(...) table.insert(events, {...}) end
local model = {Clone=function()
    local x=node("Model")
    x.GetBoundingBox=function() return {Position=0} end
    return x
end}
local vector = setmetatable({}, {__index=function() return 1 end})
local env = {
    task={spawn=function(fn) fn() end, defer=function(fn) fn() end}, ReplicatedStorage={WaitForChild=function() return remote end},
    Instance={new=node}, gui=gui, stage=stage, help=help, viewportMeasure=viewport,
    palette={cream=1,ink=2,muted=3}, GuiService=guiService, figma=figma, state=state, keyboardEntry={transfer=function(_, a, b) table.insert(transfers, {a,b}) end, selectionGained=function(_, node, navigated) table.insert(navigations,{node,navigated}) end}, musicModel=model, watchModel=model,
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Vector3={new=function() return vector end}, CFrame={lookAt=function() return {} end},
    Enum={GuiNavigationDirection={None="None"}},
    UDim={new=function(x,y) return {x=x,y=y} end},
    UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo,X={Scale=xs,Offset=xo},Y={Scale=ys,Offset=yo}} end, fromOffset=function(x,y) return {xs=0,xo=x,ys=0,yo=y,X={Scale=0,Offset=x},Y={Scale=0,Offset=y}} end},
}
setmetatable(vector, {__index=function() return 1 end, __mul=function() return 1 end})
luau.load(source:sub(marker), {environment=env})()
local panel, open = gui:FindFirstChild("ExhibitionPanel"), gui:FindFirstChild("ExhibitionOpen")
assert(panel and open and not panel.Visible)
local show, hide = panel:FindFirstChild("Share"), panel:FindFirstChild("Hide")
assert(show and hide and show.Size.yo == 44 and hide.Size.yo == 44)
assert(figma.exhibitionOpen == open and figma.exhibitionPanel == panel)
show.SelectionGained:fire("Down") assert(navigations[#navigations][1] == show and navigations[#navigations][2])
assert(open.Size.yo == 44 and open.Position.yo == 21)
open.Activated:fire({UserInputType="Touch"}) assert(panel.Visible and events[#events][1] == "view")
assert(stage.Size.X.Offset == -220 and stage.ClipsDescendants and panel.Position.xo == -12)
assert(stage.CanvasPosition.Y == 25) -- the split does not reset trade scroll
stage.Size = env.UDim2.new(1, 0, 1, -82) -- a header reflow cannot erase the reserved pane
assert(stage.Size.X.Offset == -220 and stage.Size.Y.Offset == -82)
stage.Visible = false
assert(stage.Size.X.Offset == 0 and not stage.ClipsDescendants)
stage.Visible = true
assert(stage.Size.X.Offset == -220 and stage.ClipsDescendants)
show.Activated:fire({UserInputType="MouseButton1"}) assert(events[#events][1] == "show" and events[#events][2] == 7)
hide.Activated:fire({UserInputType="Touch"}) assert(events[#events][1] == "hide")
remote.OnClientEvent:fire({{name="A",item="musicBox"},{name="B",item="pocketWatch"}}, true)
local list
for _, child in panel:GetChildren() do if child:IsA("ScrollingFrame") then list = child end end
assert(list and list.CanvasSize.yo == 128 and list.Position.yo == 80)
assert(panel.Size.yo + list.Size.yo == 72) -- one 60px item row fits
local count = 0
for _, row in list:GetChildren() do
    if row:IsA("Frame") then
        count += 1
        assert(row.Size.yo == 60 and row:FindFirstChild("ItemLabel") and row:FindFirstChild("ItemView"))
    end
end
assert(count == 2)
viewport.AbsoluteSize = {X=565,Y=260} change:fire()
help.Visible = true
assert(open.Position.yo == 60 and open.Size.yo == 44 and panel.Position.yo == 109)
assert(panel.Size.yo == 143 and list.Position.yo == 80 and panel.Size.yo + list.Size.yo == 55)
for _, row in list:GetChildren() do if row:IsA("Frame") then assert(row.Size.yo == 55) end end
assert(open.Position.yo >= 56 and open.Position.yo + open.Size.yo <= panel.Position.yo)
help.Visible = false
viewport.AbsoluteSize = {X=565,Y=338} change:fire()
-- Closed-trade result content begins below the 60px header plus 12px inset.
assert(open.Position.yo + open.Size.yo <= 60 + 12)
assert(565 - 12 - open.Size.xo > 14 + 88) -- opener is clear of the left return control
assert(stage.Size.X.Offset == -220 and panel.Position.xo == -12)
assert(565 + stage.Size.X.Offset + 8 == 565 + panel.Position.xo - panel.Size.xo)
viewport.AbsoluteSize = {X=677,Y=338} change:fire()
assert(open.Position.yo + open.Size.yo <= 60 + 12)
assert(677 - 12 - open.Size.xo > 14 + 88)
assert(677 + stage.Size.X.Offset + 8 == 677 + panel.Position.xo - panel.Size.xo)
assert(list.CanvasSize.yo == 128 and stage.CanvasPosition.Y == 25)
viewport.AbsoluteSize = {X=1200,Y=800} change:fire()
assert(list.CanvasSize.yo == 168 and stage.Size.X.Offset == 0 and not stage.ClipsDescendants)
remote.OnClientEvent:fire({}, false) assert(list.CanvasSize.yo == 0)
-- Confirmed own types are visible before consent and older history remains explicitly unknown.
local payload = {{name="A",item="musicBox",partial=true}}
remote.OnClientEvent:fire(payload, false, true, {"pocketWatch"})
assert(#payload == 1 and list.CanvasSize.yo == 168)
local labels = {}
for _, item in list:GetChildren() do
    if item:IsA("Frame") then table.insert(labels, item:FindFirstChild("ItemLabel").Text) end
end
assert(#labels == 2 and labels[1]:find("이전 전시 미상",1,true) and labels[2]:find("내 전시",1,true))
local status
for _, child in panel:GetChildren() do if child:IsA("TextLabel") then status=child end end
assert(status.Text == "비공개 · 이전 전시 미상")
remote.OnClientEvent:fire({}, false, false, false) assert(status.Text == "전시 확인 중")
remote.OnClientEvent:fire({}, false, false, "error") assert(status.Text == "다시 접속해 주세요")
remote.OnClientEvent:fire({}, false) assert(status.Text == "내 전시 비공개") -- older server compatibility
open.Activated:fire() assert(not panel.Visible and stage.Size.X.Offset == 0 and stage.Size.Y.Offset == -82)
viewport.AbsoluteSize = {X=565,Y=338} change:fire()
stage.Size, stage.ClipsDescendants = env.UDim2.new(0.8, -4, 1, -82), true
open.Activated:fire() assert(stage.Size.X.Scale == 1 and stage.Size.X.Offset == -220)
open.Activated:fire() assert(stage.Size.X.Scale == 0.8 and stage.Size.X.Offset == -4 and stage.ClipsDescendants)
-- A previously focused inspection tool must not stay behind the opened pane.
local tool = node("TextButton")
tool.Visible, tool.Active, tool.Selectable, tool.Parent = true, true, true, stage
state.phase, figma.mode, guiService.SelectedObject = "inspect", true, tool
figma.syncExhibition() assert(open.Position.yo == 60)
open.Activated:fire() assert(guiService.SelectedObject == open and stage.Size.X.Offset == -220)
open.Activated:fire() assert(guiService.SelectedObject == tool and stage.Size.X.Offset == -4)
assert(transfers[1][1] == tool and transfers[1][2] == open and transfers[2][1] == open and transfers[2][2] == tool)
-- Never steal a changed selection when the panel closes.
guiService.SelectedObject = tool open.Activated:fire()
local other = node("TextButton") guiService.SelectedObject = other
open.Activated:fire() assert(guiService.SelectedObject == other)
guiService.SelectedObject = tool tool.Visible = true open.Activated:fire()
tool.Visible = false open.Activated:fire() assert(guiService.SelectedObject == open)
local group = node("Frame") group.Visible, group.Parent = true, stage
local nested = node("TextButton") nested.Visible, nested.Active, nested.Selectable, nested.Parent = true, true, true, group
guiService.SelectedObject = nested open.Activated:fire()
group.Visible = false open.Activated:fire() assert(guiService.SelectedObject == open)
print("Exhibition panel controls, two item rows, resize and clear passed with UI doubles")
