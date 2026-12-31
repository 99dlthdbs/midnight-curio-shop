local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local CupLayout = require(script.Parent:WaitForChild("CupLayout"))
local state = Candidate.new()
local gui = Instance.new("ScreenGui")
gui.Name = "CupPlanningCandidate"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Name = "AvailableGuiArea"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = gui
local panel = Instance.new("ScrollingFrame")
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 6
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.Parent = root
local function updatePanelLayout()
    local margin, width = CupLayout.panel(root.AbsoluteSize.X, root.AbsoluteSize.Y)
    panel.Size = UDim2.new(0, width, 0.9, 0)
    panel.Position = UDim2.new(0, margin, 0.05, 0)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePanelLayout)
updatePanelLayout()
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 5)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = panel
local order = 0
local function place(x)
    order += 1
    x.LayoutOrder = order
    x.Parent = panel
end
local function label(text, height)
    local x = Instance.new("TextLabel")
    x.Size = UDim2.new(1, 0, 0, height)
    x.Text, x.TextWrapped, x.TextScaled = text, true, true
    x.TextColor3 = Color3.fromRGB(255, 245, 222)
    x.BackgroundTransparency = 1
    place(x)
    return x
end
local function button(text, action)
    local x = Instance.new("TextButton")
    x.Size = UDim2.new(1, 0, 0, 48)
    x.Text, x.TextWrapped, x.TextScaled = text, true, true
    x.Selectable = true
    place(x)
    x.Activated:Connect(action)
end
-- Keep the activated button selected; reveal feedback without relying on focus changes.
local function showFeedback(target, message)
    target.Text = message
    task.defer(function()
        local top = target.AbsolutePosition.Y - panel.AbsolutePosition.Y + panel.CanvasPosition.Y
        local bottom = top + target.AbsoluteSize.Y
        local maxScroll = math.max(0, panel.AbsoluteCanvasSize.Y - panel.AbsoluteSize.Y)
        local nextY = math.clamp(bottom - panel.AbsoluteSize.Y + 8, 0, maxScroll)
        if top < panel.CanvasPosition.Y then nextY = math.clamp(top, 0, maxScroll) end
        panel.CanvasPosition = Vector2.new(panel.CanvasPosition.X, nextY)
    end)
end
label("기획 검토 전 후보 · 금 간 찻잔", 38)
label("손님: 떠난 친구와 함께 쓰던 잔이에요. 금이 갔는데 물이 새는지 살펴봐 주실래요?", 64)
label("물을 부은 직후와 잠시 뒤의 수위와 받침을 비교해 보세요.", 50)
local view = label("붓기 전: 빈 잔 안쪽에 금이 있고 받침은 말라 있어요.", 58)
button("물을 부어 보기", function() showFeedback(view, Candidate.pour(state)) end)
button("물을 비우기", function() showFeedback(view, Candidate.empty(state)) end)
label("관찰: 금이 간 잔에서 물이 새나요?", 40)
local observationFeedback
button("새지 않아요", function() local _, msg = Candidate.answer(state, "holds"); showFeedback(observationFeedback, msg) end)
button("새요", function() local _, msg = Candidate.answer(state, "leaks"); showFeedback(observationFeedback, msg) end)
observationFeedback = label("두 모습을 비교한 뒤 골라 주세요.", 58)
label("손님에게 어떤 말을 건넬까요? 두 선택은 서로 다른 반응을 보여 줍니다.", 52)
local responseFeedback
button("함께한 시간을 간직해요", function() local _, msg = Candidate.respond(state, "remember"); showFeedback(responseFeedback, msg) end)
button("다른 쓰임을 천천히 생각해요", function() local _, msg = Candidate.respond(state, "use"); showFeedback(responseFeedback, msg) end)
responseFeedback = label("관찰을 마친 뒤 말을 골라 주세요.", 68)
