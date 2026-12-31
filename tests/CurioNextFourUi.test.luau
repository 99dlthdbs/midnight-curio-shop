-- UI doubles: no Roblox rendering, keyboard traversal or physical touch.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local D={Lantern=require("../review/next-four/Lantern"),Cup=require("../review/next-four/Cup"),Phone=require("../review/next-four/Phone"),Compass=require("../review/next-four/Compass"),Stories=require("../review/next-four/Stories")}
local objects={}
local function make(kind)
    local x={ClassName=kind}
    if kind=="Frame" then x.AbsoluteSize={X=677,Y=280}; x.GetPropertyChangedSignal=function(self) return {Connect=function(_,fn) self.resized=fn end} end end
    if kind=="TextButton" then x.Activated={Connect=function(self,fn) self.fn=fn end} end
    table.insert(objects,x); return x
end
local guiService={SelectedObject=nil}
local env={game={GetService=function(_,name) if name=="RunService" then return {IsStudio=function() return true end} end return {LocalPlayer={WaitForChild=function() return {} end}} end},
 script={Parent={WaitForChild=function(_,name) return name end}},require=function(name) return assert(D[name]) end,
 Instance={new=make},UDim2={fromScale=function(x,y) return {X=x,Y=y} end,new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,yo=yo} end},
 UDim={new=function(_,v) return v end},Color3={fromRGB=function(...) return {...} end},
 Enum={AutomaticSize={Y="Y"},SortOrder={LayoutOrder="LayoutOrder"}}}
luau.load(fs.readFile("review/next-four/Review.client.luau"),{environment=env})()
local root,panel,labels,buttons=nil,nil,{},{}
for _,x in objects do
    if x.ClassName=="Frame" then root=x end
    if x.ClassName=="ScrollingFrame" then panel=x end
    if x.ClassName=="TextLabel" then table.insert(labels,x) end
    if x.ClassName=="TextButton" then buttons[x.Text]=x end
end
local request,feedback,evidence=labels[1],labels[2],labels[3]
assert(request.Parent==root and feedback.Parent==root and evidence.Parent==panel)
local function press(name)
    local b=assert(buttons[name],name); assert(b.Selectable and b.Size.yo>=44 and b.Visible~=false)
    guiService.SelectedObject=b; local before=panel.CanvasPosition
    b.Activated.fn(); assert(panel.CanvasPosition==before and guiService.SelectedObject==b)
end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]}; root.resized()
    assert(request.Position.xo>=0 and request.Position.xo+request.Size.xo<=size[1])
    assert(panel.Size.yo==-148 and size[2]+panel.Size.yo>0 and feedback.Size.yo==68)
    panel.CanvasPosition={X=0,Y=62}
    press("종이 등 사연 선택"); assert(request.Text:find("이음새",1,true)); assert(not buttons["물을 부어 보기"].Visible)
    press("불빛 살펴보기"); press("불빛: 한쪽 어두움"); assert(feedback.Text:find("다시",1,true))
    press("불빛: 고름"); assert(feedback.Text:find("이음새 확인이 남았어요",1,true) and not feedback.Text:find("부탁을 확인",1,true))
    press("두 단서 카드에 표시"); assert(feedback.Text:find("먼저 이음새",1,true))
    press("이음새 살펴보기"); press("이음새: 떨어짐"); assert(feedback.Text:find("다시",1,true))
    press("이음새: 겹침"); assert(feedback.Text:find("이음새 부탁을 확인",1,true))
    press("두 단서 카드에 표시"); assert(feedback.Text:find("불빛이 고름",1,true))
    press("이음새만 카드에 표시"); assert(feedback.Text:find("넣지 않았어요",1,true))
    press("두 단서 카드에 표시"); assert(feedback.Text:find("불빛이 고름",1,true))
    press("찻잔 사연 선택"); assert(request.Text:find("빈 상태",1,true)); press("물을 부어 보기"); press("관찰: 물이 새지 않아요"); press("물을 비우기"); assert(feedback.Text:find("비웠어요",1,true))
    press("전화 사연 선택"); assert(request.Text:find("전원 분리",1,true)); press("전원 분리 비교"); press("관찰: 표시가 다시 켜져요"); press("검토 화면 연결 상태로 되돌리기"); assert(feedback.Text:find("재확인",1,true))
    press("나침반 사연 선택"); assert(request.Text:find("방향 그림",1,true)); press("덮개 열기"); press("덮개 화살표 살펴보기"); press("바늘 살펴보기"); assert(evidence.Text:find("↑",1,true) and evidence.Text:find("←",1,true))
    press("두 방향이 달라요"); press("방향 도식 오른쪽 90도 돌리기"); press("돌린 바늘: 위쪽"); press("도식 원래대로"); assert(feedback.Text:find("원래대로",1,true))
end
local count=#objects; env.game.GetService=function(_,name) assert(name=="RunService"); return {IsStudio=function() return false end} end
luau.load(fs.readFile("review/next-four/Review.client.luau"),{environment=env})(); assert(#objects==count)
print("Next four synthetic UI: persistent context, scroll/focus preservation and Studio guard passed")
