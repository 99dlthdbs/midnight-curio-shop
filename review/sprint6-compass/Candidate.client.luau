local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local Layout = require(script.Parent:WaitForChild("CompassLayout"))
local state = Candidate.new()
local gui = Instance.new("ScreenGui")
gui.Name = "CompassPlanningCandidate"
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
label("기획 미승인 검토 후보 · 접이식 나침반", 42)
label("손님: 동생과 방향을 비교해 보고 싶어요. 덮개 안쪽 화살표와 바늘을 살펴봐 주세요.", 70)
local view = label("닫힌 나침반: 덮개 안쪽은 아직 보이지 않아요.", 64)
button("덮개 안쪽 살펴보기", function() feedback(view, Candidate.open(state)) end)
label("바늘과 덮개 안쪽 화살표의 방향은 어떤가요?", 48)
local observation
button("서로 달라요", function() local _, msg = Candidate.answer(state, "different"); feedback(observation, msg) end)
button("같아요", function() local _, msg = Candidate.answer(state, "same"); feedback(observation, msg) end)
observation = label("먼저 덮개 안쪽을 살펴보세요.", 70)
label("손님의 부탁에 어떻게 응할까요? 두 선택을 다시 살펴볼 수 있어요.", 58)
local response
button("두 방향을 그려 보여 주기", function() local _, msg = Candidate.respond(state, "sketch"); feedback(response, msg) end)
button("닫고 함께 다시 보기", function() local _, msg = Candidate.respond(state, "close"); feedback(response, msg) end)
response = label("관찰을 확인한 뒤 선택해 주세요.", 84)
