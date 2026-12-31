local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local state = Candidate.new()
local gui = Instance.new("ScreenGui")
gui.Name = "CupPlanningCandidate"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local panel = Instance.new("ScrollingFrame")
panel.Size = UDim2.fromScale(0.9, 0.9)
panel.Position = UDim2.fromScale(0.05, 0.05)
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.CanvasSize = UDim2.new()
panel.ScrollBarThickness = 6
panel.BackgroundColor3 = Color3.fromRGB(43, 34, 36)
panel.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 5)
list.Parent = panel
local function label(text, height)
    local x = Instance.new("TextLabel")
    x.Size = UDim2.new(1, 0, 0, height)
    x.Text, x.TextWrapped, x.TextScaled = text, true, true
    x.TextColor3 = Color3.fromRGB(255, 245, 222)
    x.BackgroundTransparency = 1
    x.Parent = panel
    return x
end
local function button(text, action)
    local x = Instance.new("TextButton")
    x.Size = UDim2.new(1, 0, 0, 48)
    x.Text, x.TextWrapped, x.TextScaled = text, true, true
    x.Parent = panel
    x.Activated:Connect(action)
end
label("기획 검토 전 후보 · 금 간 찻잔", 38)
label("손님: 떠난 친구와 함께 쓰던 잔이에요. 금이 갔는데 다시 차를 담아도 될까요?", 64)
local view = label("빈 잔: 안쪽에 금이 있고 받침은 말라 있어요.", 56)
local status = label("물을 부어 높이와 받침을 비교해 보세요.", 50)
button("물을 부어 보기", function() view.Text = Candidate.pour(state) end)
button("물을 비우기", function() view.Text = Candidate.empty(state) end)
label("관찰: 금이 간 잔에서 물이 새나요?", 40)
button("새지 않아요", function() local _, msg = Candidate.answer(state, "holds"); status.Text = msg end)
button("새요", function() local _, msg = Candidate.answer(state, "leaks"); status.Text = msg end)
label("손님에게 어떤 말을 건넬까요? 두 선택은 서로 다른 반응을 보여 줍니다.", 52)
button("함께한 시간을 간직해요", function() local _, msg = Candidate.respond(state, "remember"); status.Text = msg end)
button("다시 차를 마셔 봐요", function() local _, msg = Candidate.respond(state, "use"); status.Text = msg end)
