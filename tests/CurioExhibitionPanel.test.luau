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
    local data = {kind=kind, children={}, Activated=signal()}
    local object = {}
    return setmetatable(object, {
        __index = function(_, key)
            if key == "IsA" then return function(_, class) return data.kind == class end end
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
        end,
    })
end
local gui, change = node("ScreenGui"), signal()
local viewport = {AbsoluteSize={X=677,Y=316}, GetPropertyChangedSignal=function() return change end}
local events, remote = {}, {OnClientEvent=signal()}
function remote:FireServer(...) table.insert(events, {...}) end
local model = {Clone=function()
    local x=node("Model")
    x.GetBoundingBox=function() return {Position=0} end
    return x
end}
local vector = setmetatable({}, {__index=function() return 1 end})
local env = {
    task={spawn=function(fn) fn() end}, ReplicatedStorage={WaitForChild=function() return remote end},
    Instance={new=node}, gui=gui, viewportMeasure=viewport,
    palette={cream=1,ink=2,muted=3}, state={version=7}, musicModel=model, watchModel=model,
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Vector3={new=function() return vector end}, CFrame={lookAt=function() return {} end},
    UDim={new=function(x,y) return {x=x,y=y} end},
    UDim2={new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end, fromOffset=function(x,y) return {xs=0,xo=x,ys=0,yo=y} end},
}
setmetatable(vector, {__index=function() return 1 end, __mul=function() return 1 end})
luau.load(source:sub(marker), {environment=env})()
local panel, open = gui:FindFirstChild("ExhibitionPanel"), gui:FindFirstChild("ExhibitionOpen")
assert(panel and open and not panel.Visible)
local show, hide = panel:FindFirstChild("Share"), panel:FindFirstChild("Hide")
assert(show and hide)
open.Activated:fire() assert(panel.Visible and events[#events][1] == "view")
show.Activated:fire() assert(events[#events][1] == "show" and events[#events][2] == 7)
hide.Activated:fire() assert(events[#events][1] == "hide")
remote.OnClientEvent:fire({{name="A",item="musicBox"},{name="B",item="pocketWatch"}}, true)
local list
for _, child in panel:GetChildren() do if child:IsA("ScrollingFrame") then list = child end end
assert(list and list.CanvasSize.yo == 128)
local count = 0
for _, row in list:GetChildren() do
    if row:IsA("Frame") then
        count += 1
        assert(row.Size.yo == 60 and row:FindFirstChild("ItemLabel") and row:FindFirstChild("ItemView"))
    end
end
assert(count == 2)
viewport.AbsoluteSize = {X=1200,Y=800} change:fire()
assert(list.CanvasSize.yo == 168)
remote.OnClientEvent:fire({}, false) assert(list.CanvasSize.yo == 0)
open.Activated:fire() assert(not panel.Visible)
print("Exhibition panel controls, two item rows, resize and clear passed with UI doubles")
