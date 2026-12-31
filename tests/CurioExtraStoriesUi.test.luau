-- UI doubles: no Roblox rendering, native keyboard traversal or physical touch.
local fs,luau=require("@lune/fs"),require("@lune/luau")
local Stories=require("../review/extra-stories/Stories")
local Rules=require("../src/shared/CurioRules")
local objects={}
local scroll={X=0,Y=0}; local scrollWrites=0
local function make(kind)
    local x={ClassName=kind}
    if kind=="ScrollingFrame" then
        setmetatable(x,{__index=function(_,key) if key=="CanvasPosition" then return scroll end end,
            __newindex=function(t,key,value) if key=="CanvasPosition" then scroll=value; scrollWrites+=1 else rawset(t,key,value) end end})
    end
    if kind=="Frame" then
        x.AbsoluteSize={X=677,Y=280}
        x.GetPropertyChangedSignal=function(self,name) assert(name=="AbsoluteSize"); return {Connect=function(_,fn) self.resized=fn end} end
    end
    if kind=="TextButton" then x.Activated={Connect=function(self,fn) self.fn=fn end} end
    table.insert(objects,x); return x
end
local keyboard={SelectedObject=nil}
local env={game={GetService=function(_,name)
        if name=="RunService" then return {IsStudio=function() return true end} end
        if name=="GuiService" then return keyboard end
        return {LocalPlayer={WaitForChild=function() return {} end}}
    end},
    script={Parent={WaitForChild=function(_,name) return name end}},
    require=function(name) return name=="Rules" and Rules or Stories end,
    Instance={new=make},UDim2={fromScale=function(x,y) return {X=x,Y=y} end,new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end},
    UDim={new=function(_,v) return v end},Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"},SortOrder={LayoutOrder="LayoutOrder"}}}
luau.load(fs.readFile("review/extra-stories/Review.client.luau"),{environment=env})()
local root,panel,labels,buttons=nil,nil,{},{}
for _,x in objects do
    if x.ClassName=="Frame" then root=x end
    if x.ClassName=="ScrollingFrame" then panel=x end
    if x.ClassName=="TextLabel" then table.insert(labels,x) end
    if x.ClassName=="TextButton" then buttons[x.Text]=x end
end
local intro,result,clue=labels[1],labels[2],labels[4]
assert(intro.Parent==root and result.Parent==root and clue.Parent==panel)
local function press(name)
    local b=assert(buttons[name],name); assert(b.Selectable and b.Activated.fn and b.Size.yo>=44)
    keyboard.SelectedObject=b
    local oldY,oldWrites=scroll.Y,scrollWrites
    b.Activated.fn()
    assert(scroll.Y==oldY and scrollWrites==oldWrites and keyboard.SelectedObject==b)
end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]}; root.resized()
    assert(intro.Position.xo>=0 and intro.Position.xo+intro.Size.xo<=size[1])
    assert(intro.Position.yo+intro.Size.yo<=panel.Position.yo)
    assert(size[2]+panel.Size.yo+panel.Position.yo<=size[2]+result.Position.yo)
    assert(size[2]+panel.Size.yo>0 and result.Size.yo==68)
    scroll={X=0,Y=0}
    press("오르골: 수리 기록 부탁"); assert(intro.Text:find("수리 기록",1,true) and intro.Text:find("수선 자국",1,true))
    assert(scroll.Y==0 and result.Text:find("수선 부위",1,true))
    scroll={X=0,Y=788} -- Simulate a later user scroll, not a programmatic assignment.
    press("오르골 수선 알리기 / 시계 표시만 알리기"); assert(result.Text:find("먼저",1,true))
    press("수선: 3줄"); assert(result.Text:find("먼저",1,true))
    press("수선 자국 살펴보기"); assert(clue.Text:find("│",1,true))
    press("수선: 1줄"); assert(result.Text:find("다시",1,true))
    press("수선: 3줄"); press("오르골 수선 알리기 / 시계 표시만 알리기"); assert(result.Text:find("공개 켜짐",1,true))
    press("오르골 수선 보류 / 시계 표시와 수선 알리기"); assert(result.Text:find("공개 꺼짐",1,true))
    scroll={X=0,Y=0}
    press("회중시계: 두 시계 구별"); assert(intro.Text:find("두 시계",1,true) and intro.Text:find("표시",1,true))
    assert(scroll.Y==0 and result.Text:find("표시를 선택",1,true))
    scroll={X=0,Y=463}
    press("수선 자국 살펴보기"); assert(result.Text:find("먼저",1,true))
    press("시계 표시 살펴보기"); assert(clue.Text:find("★",1,true))
    press("표시: 원"); assert(result.Text:find("다시",1,true))
    press("표시: 별"); press("오르골 수선 보류 / 시계 표시와 수선 알리기"); assert(result.Text:find("수선 부위",1,true))
    press("오르골 수선 알리기 / 시계 표시만 알리기"); assert(result.Text:find("표시만 공개",1,true))
    press("수선 자국 살펴보기"); press("수선: 1줄"); assert(result.Text:find("다시",1,true))
    press("수선: 3줄"); press("오르골 수선 보류 / 시계 표시와 수선 알리기"); assert(result.Text:find("표시와 수선 공개",1,true))
    press("오르골 수선 알리기 / 시계 표시만 알리기"); assert(result.Text:find("표시만 공개",1,true))
end
assert(scrollWrites==0)
local count=#objects
env.game.GetService=function(_,name) assert(name=="RunService"); return {IsStudio=function() return false end} end
luau.load(fs.readFile("review/extra-stories/Review.client.luau"),{environment=env})(); assert(#objects==count)
print("Extra stories context, scroll/focus preservation, actions and Studio guard passed")
