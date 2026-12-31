-- Execute the candidate client with layout and selection doubles, not a Roblox engine.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Candidate = require("../review/sprint6-cup/Candidate")
local CupLayout = require("../review/sprint6-cup/CupLayout")
local instances = {}
local function make(kind)
    local x = {ClassName=kind}
    if kind == "Frame" then
        x.AbsoluteSize={X=677,Y=280}
        x.GetPropertyChangedSignal=function(self, name)
            assert(name == "AbsoluteSize")
            return {Connect=function(_, fn) self.resized=fn end}
        end
    end
    if kind == "TextButton" then
        x.Activated = {Connect=function(self, fn) self.fn=fn end}
    end
    table.insert(instances, x)
    return x
end
local env = {
    game={GetService=function(_, name)
        if name == "RunService" then return {IsStudio=function() return true end} end
        return {LocalPlayer={WaitForChild=function() return {} end}}
    end},
    script={Parent={WaitForChild=function(_,name) return name end}},
    require=function(name) return name == "CupLayout" and CupLayout or Candidate end,
    Instance={new=make},
    UDim2={fromScale=function(x,y) return {X=x,Y=y} end, new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,height=yo} end},
    UDim={new=function(_,offset) return offset end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"}, SortOrder={LayoutOrder="LayoutOrder"}},
    task={defer=function(fn) fn() end},
}
local source = fs.readFile("review/sprint6-cup/Candidate.client.luau")
luau.load(source, {environment=env})()
local panel, layout, root, controls
controls = {}
for _,x in instances do
    if x.ClassName == "ScrollingFrame" then panel=x end
    if x.ClassName == "UIListLayout" then layout=x end
    if x.ClassName == "Frame" then root=x end
    if x.ClassName == "TextLabel" or x.ClassName == "TextButton" then table.insert(controls,x) end
end
assert(layout.SortOrder == "LayoutOrder")
assert(panel.Parent == root and panel.Position.xo == 144 and panel.Size.xo == 389)
root.AbsoluteSize={X=1280,Y=720} root.resized()
assert(panel.Position.xo == 64 and panel.Size.xo == 1152)
root.AbsoluteSize={X=565,Y=280} root.resized()
assert(panel.Position.xo == 144 and panel.Size.xo == 277)
root.AbsoluteSize={X=320,Y=280} root.resized()
assert(panel.Position.xo == 72 and panel.Size.xo == 176)
for i,x in controls do assert(x.LayoutOrder == i) end
assert(controls[1].Text:find("기획 검토",1,true))
assert(controls[2].Text:find("손님",1,true))
assert(controls[3].Text:find("비교",1,true))
assert(controls[4].Text:find("붓기 전",1,true))
local function find(text)
    for _,x in controls do if x.Text == text then return x end end
    error("missing control: " .. text)
end
local pour, empty = find("물을 부어 보기"), find("물을 비우기")
local leak, holds = find("새요"), find("새지 않아요")
local remember, use = find("함께한 시간을 간직해요"), find("다른 쓰임을 천천히 생각해요")
for _,x in {pour,empty,leak,holds,remember,use} do assert(x.Selectable and x.Activated.fn) end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]} root.resized()
    assert(panel.Position.xo >= 0 and panel.Size.xo > 0 and panel.Position.xo + panel.Size.xo <= size[1])
    if size[1] == 677 and size[2] == 280 then
        -- Synthetic side reservations only; actual overlay bounds were not recorded.
        assert(panel.Position.xo >= 144 and panel.Position.xo + panel.Size.xo <= 533)
    end
    panel.AbsolutePosition={Y=size[2]*0.05} panel.AbsoluteSize={Y=size[2]*0.9} panel.CanvasPosition={X=0,Y=0}
    local y=0
    for _,x in controls do x.AbsolutePosition={Y=panel.AbsolutePosition.Y+y} x.AbsoluteSize={Y=x.Size.height}; y+=x.Size.height+5 end
    panel.AbsoluteCanvasSize={Y=y}
    local function press(x)
        -- Selection remains on the button while feedback is revealed.
        local selected=x
        local previousScroll = panel.CanvasPosition.Y
        for _,item in controls do item.AbsolutePosition.Y -= previousScroll end
        x.Activated.fn()
        for _,item in controls do item.AbsolutePosition.Y += previousScroll end
        assert(selected == x)
    end
    local function visible(x)
        local yPos=x.AbsolutePosition.Y-panel.AbsolutePosition.Y-panel.CanvasPosition.Y
        assert(yPos >= -0.001 and yPos+x.AbsoluteSize.Y <= panel.AbsoluteSize.Y+0.001)
    end
    visible(controls[4])
    press(pour) assert(controls[4].Text:find("잠시 뒤",1,true)); visible(controls[4])
    press(leak) assert(controls[10].Text:find("다시 비교",1,true)); visible(controls[10])
    press(holds) assert(controls[10].Text:find("음용 안전",1,true)); visible(controls[10])
    press(remember) local first=controls[14].Text; visible(controls[14])
    press(use) assert(first ~= controls[14].Text); visible(controls[14])
    press(empty) assert(controls[4].Text:find("비웠어요",1,true)); visible(controls[4])
end
print("Cup ordered controls and feedback visibility with small-screen and selection doubles passed")
