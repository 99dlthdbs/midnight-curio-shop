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
label("공식 기획 미승인 후보 · 접이식 나침반", 42)
label("손님: 동생과 산책길을 정하려는데 서로 기억하는 방향이 달라요. 덮개 화살표와 바늘을 살펴봐 주세요.", 84)
local view = label("닫힌 나침반: 덮개 안쪽은 아직 보이지 않아요.", 64)
button("덮개 열기", function() feedback(view, Candidate.open(state)) end)
local lid = label("덮개 화살표: 아직 살펴보지 않았어요.", 64)
button("덮개 화살표 살펴보기", function() local _, msg = Candidate.inspect(state, "lid"); feedback(lid, msg) end)
local needle = label("바늘 끝: 아직 살펴보지 않았어요.", 64)
button("바늘 살펴보기", function() local _, msg = Candidate.inspect(state, "needle"); feedback(needle, msg) end)
label("두 방향은 어떤가요? 기호와 글을 비교해 보세요.", 58)
local observation
button("서로 달라요", function() local _, msg = Candidate.answer(state, "different"); feedback(observation, msg) end)
button("같아요", function() local _, msg = Candidate.answer(state, "same"); feedback(observation, msg) end)
observation = label("두 곳을 살펴본 뒤 비교해 주세요.", 70)
label("손님에게 무엇을 말할까요? 두 선택을 다시 살펴볼 수 있어요.", 58)
local response
button("두 방향을 말해 줘요", function() local _, msg = Candidate.respond(state, "tell"); feedback(response, msg) end)
button("동생과 다시 보자고 해요", function() local _, msg = Candidate.respond(state, "together"); feedback(response, msg) end)
response = label("관찰을 확인한 뒤 선택해 주세요.", 84)
