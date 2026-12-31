local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Rules = require(script.Parent:WaitForChild("Rules"))
local Stories = require(script.Parent:WaitForChild("Stories"))
local state
local gui = Instance.new("ScreenGui")
gui.Name = "ExtraStoriesPlanningReview"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = gui
-- Context and response stay visible while the player scrolls the action list.
local function fixedLabel(text)
    local x=Instance.new("TextLabel")
    x.Text=text; x.TextWrapped=true; x.TextScaled=true
    x.TextColor3=Color3.fromRGB(255,245,222)
    x.BackgroundColor3=Color3.fromRGB(43,34,36); x.Parent=root
    return x
end
local intro=fixedLabel("공식 기획 미승인 후보 · 사연을 골라 주세요.")
local result=fixedLabel("선택하면 이 화면에 반응이 표시돼요.")
local panel = Instance.new("ScrollingFrame")
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 8
panel.Parent = root
local function layout()
    local w, h = root.AbsoluteSize.X, root.AbsoluteSize.Y
    local margin = h <= 400 and (w >= 500 and 144 or math.floor(w * .225)) or math.floor(w * .05)
    local width=math.max(1,w-2*margin)
    intro.Position=UDim2.new(0,margin,0,0); intro.Size=UDim2.new(0,width,0,72)
    panel.Position=UDim2.new(0,margin,0,76); panel.Size=UDim2.new(0,width,1,-148)
    result.Position=UDim2.new(0,margin,1,-68); result.Size=UDim2.new(0,width,0,68)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()
local list=Instance.new("UIListLayout")
list.SortOrder=Enum.SortOrder.LayoutOrder
list.Padding=UDim.new(0,6)
list.Parent=panel
local n=0
local function add(kind, text, height)
    local x=Instance.new(kind)
    n+=1; x.LayoutOrder=n; x.Size=UDim2.new(1,-8,0,height)
    x.Text=text; x.TextWrapped=true; x.TextScaled=true; x.Parent=panel
    if kind == "TextLabel" then x.BackgroundTransparency=1; x.TextColor3=Color3.fromRGB(255,245,222) end
    return x
end
local function button(text, fn)
    local x=add("TextButton",text,48)
    x.Selectable=true; x.Activated:Connect(fn)
end
local clue
local function show(target, message)
    target.Text=message
end
add("TextLabel","공식 기획 미승인 · 사연 검토",42)
button("오르골: 수리 기록 부탁",function()
    state=Stories.new(Rules,"musicRepair")
    intro.Text="기획 미승인 · 손님: 오르골 수리 기록을 위해 수선 자국의 줄 수를 알려 주세요."
    clue.Text="아직 부위를 살펴보지 않았어요."
    show(result,"오르골 수선 부위를 선택해 주세요.")
end)
button("회중시계: 두 시계 구별",function()
    state=Stories.new(Rules,"watchSort")
    intro.Text="기획 미승인 · 손님: 닮은 두 시계를 구별하게 표시와 필요하면 수선도 봐 주세요."
    clue.Text="아직 부위를 살펴보지 않았어요."
    show(result,"회중시계 표시를 선택해 주세요.")
end)
clue=add("TextLabel","아직 부위를 살펴보지 않았어요.",64)
local function inspect(part)
    if not state then show(result,"먼저 사연을 골라 주세요."); return end
    local ok,msg=Stories.inspect(state,part)
    show(ok and clue or result,msg)
end
button("시계 표시 살펴보기",function() inspect("mark") end)
button("수선 자국 살펴보기",function() inspect("repair") end)
add("TextLabel","표시 모양 또는 수선 자국 줄 수를 골라요.",52)
local function answer(part,value)
    if not state then show(result,"먼저 사연을 골라 주세요."); return end
    local _,msg=Stories.answer(Rules,state,part,value); show(result,msg)
end
button("표시: 별",function() answer("mark","star") end)
button("표시: 원",function() answer("mark","circle") end)
for _,value in {"1","2","3"} do button("수선: "..value.."줄",function() answer("repair",value) end) end
add("TextLabel","오르골: 수선 공개 여부를 선택해요. 시계: 표시만 알리거나 수선도 확인한 뒤 둘 다 알려요.",84)
local function choose(music,watch)
    if not state then show(result,"먼저 사연을 골라 주세요."); return end
    local _,msg=Stories.choose(Rules,state,state.id == "musicRepair" and music or watch)
    show(result,msg)
end
button("오르골 수선 알리기 / 시계 표시만 알리기",function() choose("share","markOnly") end)
button("오르골 수선 보류 / 시계 표시와 수선 알리기",function() choose("hold","both") end)
