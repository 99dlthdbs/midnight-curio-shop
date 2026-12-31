local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local state = Candidate.new()
local gui = Instance.new("ScreenGui")
gui.Name = "Sprint6Review"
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
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = panel
local function label(text, height)
    local x = Instance.new("TextLabel")
    x.Size = UDim2.new(1, 0, 0, height)
    x.Text = text
    x.TextWrapped = true
    x.TextScaled = true
    x.TextColor3 = Color3.fromRGB(255, 245, 222)
    x.BackgroundTransparency = 1
    x.Parent = panel
    return x
end
local function button(text, callback)
    local x = Instance.new("TextButton")
    x.Size = UDim2.new(1, 0, 0, 44)
    x.Text = text
    x.TextScaled = true
    x.TextWrapped = true
    x.Parent = panel
    x.Activated:Connect(callback)
    return x
end
label("검토 후보 · 종이 등과 손님", 32)
label("손님: 빛이 고르게 나오는지 살펴봐 줄래요?", 36)
local status = label("종이 등에서 살펴볼 곳을 골라 주세요.", 40)
label("╭──── 종이 등 ────╮\n아래 그림의 부위를 눌러 살펴보세요.", 48)
local prompt = label("", 36)
local one, two
local function refresh()
    local clue = state.open
    prompt.Text = clue == "seam" and "이음새는 어떻게 놓였나요?" or clue == "shade" and "불빛은 어떻게 보이나요?" or "살펴볼 곳을 고르세요."
    one.Visible, two.Visible = clue ~= nil, clue ~= nil
    if clue then
        one.Text = clue == "seam" and "겹쳐 있어요" or "빛이 고르게 나와요"
        two.Text = clue == "seam" and "떨어져 있어요" or "한쪽이 어두워요"
    end
end
button("│ ░░░░ 겹친 종이 이음새 ░░░░ │", function() Candidate.open(state, "seam"); refresh() end)
button("│ ☼     ☼     ☼ 불빛 │", function() Candidate.open(state, "shade"); refresh() end)
one = button("", function() local _, message = Candidate.answer(state, one.Text); status.Text = message; refresh() end)
two = button("", function() local _, message = Candidate.answer(state, two.Text); status.Text = message; refresh() end)
button("질문 닫기", function() Candidate.cancel(state); status.Text = "질문을 닫았어요."; refresh() end)
refresh()
