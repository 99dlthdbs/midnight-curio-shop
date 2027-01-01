local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local function module(name) return require(script.Parent:WaitForChild(name)) end
local D = {lantern=module("Lantern"), cup=module("Cup"), phone=module("Phone"), compass=module("Compass")}
local Stories=module("Stories")
local gui=Instance.new("ScreenGui")
gui.Name="NextFourPlanningReview"; gui.ResetOnSpawn=false
gui.Parent=Players.LocalPlayer:WaitForChild("PlayerGui")
local root=Instance.new("Frame"); root.Size=UDim2.fromScale(1,1); root.BackgroundTransparency=1; root.Parent=gui
local function label(parent,text)
    local x=Instance.new("TextLabel"); x.Text=text; x.TextWrapped=true; x.TextScaled=true
    x.TextColor3=Color3.fromRGB(255,245,222); x.BackgroundColor3=Color3.fromRGB(43,34,36); x.Parent=parent
    return x
end
-- Request and feedback stay outside the scrolling action list; no CanvasPosition writes.
local request=label(root,"공식 기획 미승인 · 검토할 사연을 골라 주세요.")
local feedback=label(root,"선택한 사연의 관찰과 결과가 여기에 표시돼요.")
local panel=Instance.new("ScrollingFrame")
panel.BackgroundColor3=Color3.fromRGB(43,34,36); panel.AutomaticCanvasSize=Enum.AutomaticSize.Y
panel.CanvasSize=UDim2.new(); panel.ScrollBarThickness=8; panel.Parent=root
local function layout()
    local w,h=root.AbsoluteSize.X,root.AbsoluteSize.Y
    local margin=h<=400 and (w>=500 and 144 or math.floor(w*.225)) or math.floor(w*.05)
    local width=math.max(1,w-2*margin)
    request.Position=UDim2.new(0,margin,0,0); request.Size=UDim2.new(0,width,0,72)
    panel.Position=UDim2.new(0,margin,0,76); panel.Size=UDim2.new(0,width,1,-148)
    feedback.Position=UDim2.new(0,margin,1,-68); feedback.Size=UDim2.new(0,width,0,68)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout); layout()
local list=Instance.new("UIListLayout"); list.SortOrder=Enum.SortOrder.LayoutOrder; list.Padding=UDim.new(0,6); list.Parent=panel
local descriptions={
 lantern="종이 등: 손님이 수리 목록을 정리하려고 이음새와 필요하면 불빛도 확인해 달래요.",
 cup="찻잔: 손님이 잔을 빈 상태로 전달하려고 물이 새는지 시험하고 비울지 정해 달래요.",
 phone="전화: 손님이 옮기기 전 전원 분리 표시를 확인하고 검토 화면의 연결 상태를 고르려 해요.",
 compass="나침반: 손님이 방향 그림을 돌려 보며 바늘의 방향을 확인하고 그림을 정리하려 해요."
}
local spec={
 lantern={{"이음새 살펴보기","seam"},{"이음새: 떨어짐","seamWrong"},{"이음새: 겹침","seamRight"},{"불빛 살펴보기","shade"},{"불빛: 한쪽 어두움","shadeWrong"},{"불빛: 고름","shadeRight"},{"이음새만 카드에 표시","seamOnly"},{"두 단서 카드에 표시","both"}},
 cup={{"물을 부어 보기","pour"},{"관찰: 물이 새요","wrong"},{"관찰: 물이 새지 않아요","right"},{"물을 담아 두기","keep"},{"물을 비우기","empty"}},
 phone={{"전원 분리 비교","unplug"},{"관찰: 표시가 켜지지 않아요","wrong"},{"관찰: 표시가 다시 켜져요","right"},{"검토 화면 분리 상태 유지","disconnected"},{"검토 화면 연결 상태로 되돌리기","connected"}},
 compass={{"덮개 열기","open"},{"덮개 화살표 살펴보기","lid"},{"바늘 살펴보기","needle"},{"두 방향이 같아요","wrong"},{"두 방향이 달라요","right"},{"방향 도식 오른쪽 90도 돌리기","turn"},{"돌린 바늘: 왼쪽","turnWrong"},{"돌린 바늘: 위쪽","turnRight"},{"돌린 도식 유지","keep"},{"도식 원래대로","reset"}}
}
local order=0; local state; local groups={}; local observed={}; local evidence
local function button(text,fn)
    local x=Instance.new("TextButton"); order+=1; x.LayoutOrder=order
    x.Size=UDim2.new(1,-8,0,48); x.Text=text; x.TextWrapped=true; x.TextScaled=true
    x.Selectable=true; x.Parent=panel; x.Activated:Connect(fn); return x
end
for _,id in {"lantern","cup","phone","compass"} do
    button(({lantern="종이 등 사연 선택",cup="찻잔 사연 선택",phone="전화 사연 선택",compass="나침반 사연 선택"})[id],function()
        state=Stories.new(D,id); observed={}; evidence.Text="살펴본 단서가 여기에 남아요."; request.Text=descriptions[id]; feedback.Text="아래에서 살펴볼 행동을 골라 주세요."
        for name,items in groups do for _,item in items do item.Visible=name==id end end
    end)
end
order+=1
evidence=label(panel,"살펴본 단서가 여기에 남아요.")
evidence.LayoutOrder=order; evidence.Size=UDim2.new(1,-8,0,90)
for _,id in {"lantern","cup","phone","compass"} do
    groups[id]={}
    for _,entry in spec[id] do
        local x=button(entry[1],function()
            if not state or state.id~=id then return end
            local ok,message=Stories.act(D,state,entry[2]); feedback.Text=message
            local action=entry[2]
            if ok and ((id=="lantern" and (action=="seam" or action=="shade")) or (id=="compass" and (action=="lid" or action=="needle"))) then
                observed[action]=message
                local a=id=="lantern" and "seam" or "lid"
                local b=id=="lantern" and "shade" or "needle"
                evidence.Text=(observed[a] or "첫 단서: 아직 미확인").."\n"..(observed[b] or "둘째 단서: 아직 미확인")
            elseif ok and ((id=="cup" and (action=="pour" or action=="empty")) or (id=="phone" and (action=="unplug" or action=="connected")) or (id=="compass" and (action=="turn" or action=="reset" or action=="keep"))) then
                evidence.Text=message
            end
        end)
        x.Visible=false; table.insert(groups[id],x)
    end
end
