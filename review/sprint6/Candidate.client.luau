local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Candidate = require(script.Parent:WaitForChild("Candidate"))
local PreviewDrag = require(script.Parent:WaitForChild("PreviewDrag"))
local UserInputService = game:GetService("UserInputService")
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
label("종이 등을 돌리고 보이는 이음새와 불빛을 눌러 보세요.", 36)
local preview = Instance.new("ViewportFrame")
preview.Size = UDim2.new(1, 0, 0, 230)
preview.BackgroundColor3 = Color3.fromRGB(35, 30, 35)
preview.Ambient = Color3.fromRGB(180, 180, 180)
preview.LightColor = Color3.fromRGB(255, 240, 205)
preview.Parent = panel
local world = Instance.new("WorldModel")
world.Parent = preview
local model = Instance.new("Model")
model.Parent = world
local function part(name, size, position, color, material)
    local x = Instance.new("Part")
    x.Name, x.Anchored, x.Size, x.CFrame = name, true, size, CFrame.new(position)
    x.Color, x.Material, x.Parent = color, material, model
    return x
end
local body = part("Paper", Vector3.new(2.8, 3, 1.8), Vector3.zero, Color3.fromRGB(237, 208, 156), Enum.Material.SmoothPlastic)
local seam = part("Seam", Vector3.new(0.18, 1.5, 0.12), Vector3.new(-0.65, 0.25, 0.96), Color3.fromRGB(151, 102, 65), Enum.Material.SmoothPlastic)
local light = part("Light", Vector3.new(0.65, 0.65, 0.12), Vector3.new(0.65, -0.25, 0.96), Color3.fromRGB(255, 240, 138), Enum.Material.Neon)
light.Shape = Enum.PartType.Ball
part("Top", Vector3.new(3, 0.18, 2), Vector3.new(0, 1.58, 0), Color3.fromRGB(88, 60, 48), Enum.Material.Wood)
part("Base", Vector3.new(3, 0.18, 2), Vector3.new(0, -1.58, 0), Color3.fromRGB(88, 60, 48), Enum.Material.Wood)
local camera = Instance.new("Camera")
camera.FieldOfView = 50
camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, 7), Vector3.zero)
camera.Parent = preview
preview.CurrentCamera = camera
local prompt = label("", 36)
local one, two
local function refresh()
    local clue = state.open
    local found = clue and state.found[clue]
    prompt.Text = found and (clue == "seam" and "다시 보기: 종이 이음새가 겹쳐 있어요." or "다시 보기: 빛이 고르게 나와요.") or (clue == "seam" and "이음새는 어떻게 놓였나요?" or clue == "shade" and "불빛은 어떻게 보이나요?" or "살펴볼 곳을 고르세요.")
    one.Visible, two.Visible = clue ~= nil and not found, clue ~= nil and not found
    if clue then
        one.Text = clue == "seam" and "겹쳐 있어요" or "빛이 고르게 나와요"
        two.Text = clue == "seam" and "떨어져 있어요" or "한쪽이 어두워요"
    end
end
-- Alternative buttons remain available for keyboard users.
button("이음새 살펴보기", function() Candidate.open(state, "seam"); refresh() end)
button("불빛 살펴보기", function() Candidate.open(state, "shade"); refresh() end)
one = button("", function() local _, message = Candidate.answer(state, one.Text); status.Text = message; refresh() end)
two = button("", function() local _, message = Candidate.answer(state, two.Text); status.Text = message; refresh() end)
button("질문 닫기", function() Candidate.cancel(state); status.Text = "질문을 닫았어요."; refresh() end)
refresh()

local drag = PreviewDrag.new()
local pointer, oldScroll
local function stopDrag()
    drag:cancel()
    pointer = nil
    if oldScroll ~= nil then panel.ScrollingEnabled = oldScroll; oldScroll = nil end
end
local function inside(p)
    local a, z, c, d = preview.AbsolutePosition, preview.AbsoluteSize, panel.AbsolutePosition, panel.AbsoluteSize
    return p.X >= a.X and p.X < a.X + z.X and p.Y >= a.Y and p.Y < a.Y + z.Y
        and p.X >= c.X and p.X < c.X + d.X and p.Y >= c.Y and p.Y < c.Y + d.Y
end
local function selectAt(p)
    if state.open then return end
    local a, c, d = preview.AbsolutePosition, panel.AbsolutePosition, panel.AbsoluteSize
    local clip = {left=c.X-a.X, top=c.Y-a.Y, right=c.X-a.X+d.X, bottom=c.Y-a.Y+d.Y}
    local function hit(target)
        return PreviewDrag.contains(camera, preview.AbsoluteSize, world, target, body, -target.CFrame.LookVector, p.X-a.X, p.Y-a.Y, clip)
    end
    local s, l = hit(seam), hit(light)
    if s == l then return end
    Candidate.open(state, s and "seam" or "shade")
    refresh()
end
preview.InputBegan:Connect(function(input)
    if state.open or not inside(input.Position) then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    if not drag:begin(input, input.Position.X, input.Position.Y) then return end
    pointer, oldScroll = input, panel.ScrollingEnabled
    panel.ScrollingEnabled = false
end)
UserInputService.InputChanged:Connect(function(input)
    if not pointer then return end
    local mouse = pointer.UserInputType == Enum.UserInputType.MouseButton1
    if input ~= pointer and not (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
    if input.UserInputState == Enum.UserInputState.Cancel or state.open then stopDrag(); return end
    local dx, dy = drag:move(pointer, input.Position.X, input.Position.Y)
    if not dx then stopDrag(); return end
    local pivot = model:GetPivot()
    local rotation = CFrame.fromAxisAngle(camera.CFrame.UpVector, math.rad(dx * 0.5)) * CFrame.fromAxisAngle(camera.CFrame.RightVector, math.rad(dy * 0.5))
    model:PivotTo(CFrame.new(pivot.Position) * rotation * (pivot - pivot.Position))
end)
UserInputService.InputEnded:Connect(function(input)
    if input ~= pointer then return end
    local p = input.Position
    local tapped = not drag.moved and (p.X-drag.startX)^2 + (p.Y-drag.startY)^2 <= 8^2
        and input.UserInputState ~= Enum.UserInputState.Cancel and inside(p)
    stopDrag()
    if tapped then selectAt(p) end
end)
UserInputService.WindowFocusReleased:Connect(stopDrag)
