-- Layout and interactions use doubles, not Roblox rendering or real touch controls.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Stories = require("../review/extra-stories/Stories")
local Rules = require("../src/shared/CurioRules")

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
    require=function(name) return name == "Rules" and Rules or Stories end,
    Instance={new=make},
    UDim2={fromScale=function(x,y) return {X=x,Y=y} end, new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,height=yo} end},
    UDim={new=function(_,offset) return offset end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"}, SortOrder={LayoutOrder="LayoutOrder"}},
    task={defer=function(fn) fn() end},
}
luau.load(fs.readFile("review/extra-stories/Review.client.luau"),{environment=env})()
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
local music=find("오르골: 수리 기록 부탁")
local watch=find("회중시계: 두 시계 구별")
local mark=find("시계 표시 살펴보기")
local repair=find("수선 자국 살펴보기")
local star=find("표시: 별")
local circle=find("표시: 원")
local one=find("수선: 1줄")
local three=find("수선: 3줄")
local first=find("오르골 수선 알리기 / 시계 표시만 알리기")
local second=find("오르골 수선 보류 / 시계 표시와 수선 알리기")
for _,x in {music,watch,mark,repair,star,circle,one,three,first,second} do assert(x.Selectable and x.Activated.fn and x.Size.height >= 44) end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]}; root.resized()
    assert(panel.Position.xo >= 0 and panel.Size.xo > 0 and panel.Position.xo+panel.Size.xo <= size[1])
    panel.AbsolutePosition={Y=size[2]*.05}; panel.AbsoluteSize={Y=size[2]*.9}; panel.CanvasPosition={X=0,Y=0}
    local y=0
    for _,x in controls do x.AbsolutePosition={Y=panel.AbsolutePosition.Y+y}; x.AbsoluteSize={Y=x.Size.height}; y+=x.Size.height+6 end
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
    press(music); press(repair); assert(controls[5].Text:find("│",1,true)); visible(controls[5])
    press(one); assert(controls[17].Text:find("다시",1,true)); visible(controls[17])
    press(three); press(first); assert(controls[17].Text:find("공개 켜짐",1,true)); visible(controls[17])
    press(second); assert(controls[17].Text:find("공개 꺼짐",1,true))
    press(watch); press(mark); assert(controls[5].Text:find("★",1,true)); visible(controls[5])
    press(circle); assert(controls[17].Text:find("다시",1,true))
    press(star); press(second); assert(controls[17].Text:find("수선 부위",1,true))
    press(first); assert(controls[17].Text:find("표시만 공개",1,true))
    press(repair); press(three); press(second); assert(controls[17].Text:find("표시와 수선 공개",1,true)); visible(controls[17])
end
local count=#instances
env.game.GetService=function(_,name) assert(name == "RunService"); return {IsStudio=function() return false end} end
luau.load(fs.readFile("review/extra-stories/Review.client.luau"),{environment=env})()
assert(#instances==count)
print("Extra stories synthetic UI sizes, actions and Studio guard passed")
