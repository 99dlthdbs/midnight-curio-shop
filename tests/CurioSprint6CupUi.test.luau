-- Execute the candidate client with layout and selection doubles, not a Roblox engine.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Candidate = require("../review/sprint6-cup/Candidate")
local instances = {}
local function make(kind)
    local x = {ClassName=kind}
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
    script={Parent={WaitForChild=function() return {} end}},
    require=function() return Candidate end,
    Instance={new=make},
    UDim2={fromScale=function(x,y) return {X=x,Y=y} end, new=function(_,_,_,height) return {height=height} end},
    UDim={new=function(_,offset) return offset end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"}, SortOrder={LayoutOrder="LayoutOrder"}},
    task={defer=function(fn) fn() end},
}
local source = fs.readFile("review/sprint6-cup/Candidate.client.luau")
luau.load(source, {environment=env})()
local panel, layout, controls
controls = {}
for _,x in instances do
    if x.ClassName == "ScrollingFrame" then panel=x end
    if x.ClassName == "UIListLayout" then layout=x end
    if x.ClassName == "TextLabel" or x.ClassName == "TextButton" then table.insert(controls,x) end
end
assert(layout.SortOrder == "LayoutOrder")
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
for _,size in {{320,280},{677,338}} do
    panel.AbsolutePosition={Y=0} panel.AbsoluteSize={Y=size[2]*0.9} panel.CanvasPosition={X=0,Y=0}
    local y=0
    for _,x in controls do x.AbsolutePosition={Y=y} x.AbsoluteSize={Y=x.Size.height}; y+=x.Size.height+5 end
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
        local yPos=x.AbsolutePosition.Y-panel.CanvasPosition.Y
        assert(yPos >= 0 and yPos+x.AbsoluteSize.Y <= panel.AbsoluteSize.Y)
    end
    press(pour) assert(controls[4].Text:find("잠시 뒤",1,true)); visible(controls[4])
    press(leak) assert(controls[10].Text:find("다시 비교",1,true)); visible(controls[10])
    press(holds) assert(controls[10].Text:find("음용 안전",1,true)); visible(controls[10])
    press(remember) local first=controls[14].Text; visible(controls[14])
    press(use) assert(first ~= controls[14].Text); visible(controls[14])
    press(empty) assert(controls[4].Text:find("비웠어요",1,true)); visible(controls[4])
end
print("Cup ordered controls and feedback visibility with small-screen and selection doubles passed")
