-- Layout and interactions use doubles, not Roblox rendering or real touch controls.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Candidate = require("../review/sprint6-compass/Candidate")
local Layout = require("../review/sprint6-compass/CompassLayout")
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
    if kind == "TextButton" then x.Activated={Connect=function(self, fn) self.fn=fn end} end
    table.insert(instances,x)
    return x
end
local env = {
    game={GetService=function(_,name)
        if name == "RunService" then return {IsStudio=function() return true end} end
        return {LocalPlayer={WaitForChild=function() return {} end}}
    end},
    script={Parent={WaitForChild=function(_,name) return name end}},
    require=function(name) return name == "CompassLayout" and Layout or Candidate end,
    Instance={new=make},
    UDim2={fromScale=function(x,y) return {X=x,Y=y} end, new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,height=yo} end},
    UDim={new=function(_,offset) return offset end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"}, SortOrder={LayoutOrder="LayoutOrder"}},
    task={defer=function(fn) fn() end},
}
luau.load(fs.readFile("review/sprint6-compass/Candidate.client.luau"),{environment=env})()
local panel,root,layout
local controls={}
for _,x in instances do
    if x.ClassName == "ScrollingFrame" then panel=x end
    if x.ClassName == "Frame" then root=x end
    if x.ClassName == "UIListLayout" then layout=x end
    if x.ClassName == "TextLabel" or x.ClassName == "TextButton" then table.insert(controls,x) end
end
assert(panel.Parent == root and layout.SortOrder == "LayoutOrder")
for i,x in controls do assert(x.LayoutOrder == i) end
local function find(t)
    for _,x in controls do if x.Text == t then return x end end
    error("missing "..t)
end
local open=find("덮개 열기")
local lid=find("덮개 화살표 살펴보기")
local needle=find("바늘 살펴보기")
local correct=find("서로 달라요")
local wrong=find("같아요")
local tell=find("두 방향을 말해 줘요")
local together=find("동생과 다시 보자고 해요")
for _,x in {open,lid,needle,correct,wrong,tell,together} do assert(x.Selectable and x.Activated.fn and x.Size.height >= 44) end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]} root.resized()
    assert(panel.Position.xo >= 0 and panel.Size.xo > 0 and panel.Position.xo+panel.Size.xo <= size[1])
    panel.AbsolutePosition={Y=size[2]*0.05} panel.AbsoluteSize={Y=size[2]*0.9} panel.CanvasPosition={X=0,Y=0}
    local y=0
    for _,x in controls do x.AbsolutePosition={Y=panel.AbsolutePosition.Y+y} x.AbsoluteSize={Y=x.Size.height}; y+=x.Size.height+6 end
    panel.AbsoluteCanvasSize={Y=y}
    local function press(x)
        local prev=panel.CanvasPosition.Y
        for _,item in controls do item.AbsolutePosition.Y-=prev end
        x.Activated.fn()
        for _,item in controls do item.AbsolutePosition.Y+=prev end
    end
    local function visible(x)
        local top=x.AbsolutePosition.Y-panel.AbsolutePosition.Y-panel.CanvasPosition.Y
        assert(top >= -0.001 and top+x.AbsoluteSize.Y <= panel.AbsoluteSize.Y+0.001)
    end
    press(open) assert(not controls[3].Text:find("달라",1,true)); visible(controls[3])
    press(lid) assert(controls[5].Text:find("↑",1,true) and controls[5].Text:find("위쪽",1,true)); visible(controls[5])
    press(needle) assert(controls[7].Text:find("←",1,true) and controls[7].Text:find("왼쪽",1,true)); visible(controls[7])
    press(wrong) assert(controls[12].Text:find("다시 비교",1,true)); visible(controls[12])
    press(correct) assert(controls[12].Text:find("확인하지 못했어요",1,true)); visible(controls[12])
    press(tell) local first=controls[16].Text; assert(first:find("나: 덮개",1,true)); visible(controls[16])
    press(together) assert(controls[16].Text:find("나: 동생과",1,true) and first ~= controls[16].Text); visible(controls[16])
    press(tell) assert(controls[16].Text == first); visible(controls[16])
end
-- The actual client exits before creating UI outside Studio.
local before=#instances
env.game.GetService=function(_,name) assert(name == "RunService"); return {IsStudio=function() return false end} end
luau.load(fs.readFile("review/sprint6-compass/Candidate.client.luau"),{environment=env})()
assert(#instances == before)
print("Compass synthetic layout, clues, scroll and Studio guard passed")
