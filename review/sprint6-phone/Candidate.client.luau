local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local Layout = require(script.Parent:WaitForChild("PhoneLayout"))
local state = Candidate.new()
local gui = Instance.new("ScreenGui")
gui.Name = "PhonePlanningCandidate"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = gui
local panel = Instance.new("ScrollingFrame")
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 8
panel.Parent = root
local function updateLayout()
    local margin, width = Layout.panel(root.AbsoluteSize.X, root.AbsoluteSize.Y)
    panel.Size = UDim2.new(0, width, 0.9, 0)
    panel.Position = UDim2.new(0, margin, 0.05, 0)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateLayout)
updateLayout()
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 6)
list.Parent = panel
local order = 0
local function add(class, text, height)
    local x = Instance.new(class)
    order += 1
    x.LayoutOrder = order
    x.Size = UDim2.new(1, -8, 0, height)
    x.Text, x.TextWrapped, x.TextScaled = text, true, true
    x.Parent = panel
    return x
end
local function label(text, height)
    local x = add("TextLabel", text, height)
    x.TextColor3 = Color3.fromRGB(255, 245, 222)
    x.BackgroundTransparency = 1
    return x
end
local function button(text, action)
    local x = add("TextButton", text, 48)
    x.Selectable = true
    x.Activated:Connect(action)
end
local function feedback(target, message)
    target.Text = message
    task.defer(function()
        local y = target.AbsolutePosition.Y - panel.AbsolutePosition.Y + panel.CanvasPosition.Y
        local bottom = y + target.AbsoluteSize.Y
        local maxY = math.max(0, panel.AbsoluteCanvasSize.Y - panel.AbsoluteSize.Y)
        panel.CanvasPosition = Vector2.new(0, math.clamp(bottom - panel.AbsoluteSize.Y + 8, 0, maxY))
    end)
end
label("기획 미승인 검토 후보 · 발신자 없는 탁상전화", 42)
label("손님: 이 전화의 벨 그림 표시가 전원 없이도 켜지는지 궁금해요. 남겨진 말을 찾고 싶어요.", 70)
local view = label("전원이 연결된 상태: 벨 그림 표시가 켜졌다 꺼져요.", 64)
button("전원선을 뽑아 보기", function() feedback(view, Candidate.disconnect(state)) end)
label("전원 분리 뒤 벨 그림 표시는 어떻게 되었나요?", 48)
local observation
button("다시 켜졌어요", function() local _, msg = Candidate.answer(state, "rings"); feedback(observation, msg) end)
button("켜지지 않았어요", function() local _, msg = Candidate.answer(state, "silent"); feedback(observation, msg) end)
observation = label("먼저 전원을 분리해 비교해 주세요.", 70)
label("기록 장치를 켤까요? 이 화면에서 두 선택을 다시 살펴볼 수 있어요.", 58)
local response
button("기록 장치를 켜요", function() local _, msg = Candidate.respond(state, "record"); feedback(response, msg) end)
button("켜지 않고 기다려요", function() local _, msg = Candidate.respond(state, "wait"); feedback(response, msg) end)
response = label("관찰을 확인한 뒤 선택해 주세요.", 84)
