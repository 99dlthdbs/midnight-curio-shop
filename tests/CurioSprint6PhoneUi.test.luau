-- Layout and interactions use doubles, not Roblox rendering or real touch controls.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Candidate = require("../review/sprint6-phone/Candidate")
local Layout = require("../review/sprint6-phone/PhoneLayout")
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
    require=function(name) return name == "PhoneLayout" and Layout or Candidate end,
    Instance={new=make},
    UDim2={fromScale=function(x,y) return {X=x,Y=y} end, new=function(xs,xo,ys,yo) return {xs=xs,xo=xo,ys=ys,height=yo} end},
    UDim={new=function(_,offset) return offset end},
    Vector2={new=function(x,y) return {X=x,Y=y} end},
    Color3={fromRGB=function(...) return {...} end},
    Enum={AutomaticSize={Y="Y"}, SortOrder={LayoutOrder="LayoutOrder"}},
    task={defer=function(fn) fn() end},
}
luau.load(fs.readFile("review/sprint6-phone/Candidate.client.luau"),{environment=env})()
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
local disconnect=find("전원선을 뽑아 보기")
local correct=find("다시 켜졌어요")
local wrong=find("켜지지 않았어요")
local record=find("기록 장치를 켜요")
local wait=find("켜지 않고 기다려요")
for _,x in {disconnect,correct,wrong,record,wait} do assert(x.Selectable and x.Activated.fn and x.Size.height >= 44) end
for _,size in {{320,280},{565,280},{677,280},{677,338},{1280,720}} do
    root.AbsoluteSize={X=size[1],Y=size[2]} root.resized()
    assert(panel.Position.xo >= 0 and panel.Size.xo > 0 and panel.Position.xo+panel.Size.xo <= size[1])
    if size[1] == 677 and size[2] == 280 then assert(panel.Position.xo == 144 and panel.Size.xo == 389) end
    if size[1] == 1280 then assert(panel.Position.xo == 64 and panel.Size.xo == 1152) end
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
    press(disconnect) assert(controls[3].Text:find("다시 켜졌어요",1,true)); visible(controls[3])
    press(wrong) assert(controls[8].Text:find("다시 살펴보세요",1,true)); visible(controls[8])
    press(correct) assert(controls[8].Text:find("확인하지 못했어요",1,true)); visible(controls[8])
    press(record) local first=controls[12].Text; assert(first:find("예시 메시지",1,true)); visible(controls[12])
    press(wait) assert(controls[12].Text:find("표시되지 않아요",1,true) and first ~= controls[12].Text); visible(controls[12])
    press(record) assert(controls[12].Text == first); visible(controls[12])
end
print("Phone synthetic layout, scroll and interactions passed")
