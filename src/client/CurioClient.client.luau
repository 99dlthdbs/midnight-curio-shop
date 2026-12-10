-- Rojo keeps this script synchronized with the open Studio project.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("CurioAction")
local gui = Instance.new("ScreenGui")
gui.Name = "CurioPrototype"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local palette = {
	ink = Color3.fromRGB(55, 36, 27), cream = Color3.fromRGB(250, 235, 202),
	wood = Color3.fromRGB(103, 66, 45), gold = Color3.fromRGB(224, 171, 98),
	muted = Color3.fromRGB(221, 201, 163), teal = Color3.fromRGB(104, 163, 151),
}
local function rounded(node, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 12)
	corner.Parent = node
end
local function textLabel(parent, name, text)
	local node = Instance.new("TextLabel")
	node.Name = name
	node.BackgroundTransparency = 1
	node.Font = Enum.Font.GothamBold
	node.TextColor3 = palette.ink
	node.TextSize = 17
	node.TextWrapped = true
	node.Text = text
	node.Parent = parent
	return node
end
local function makeButton(parent, name, text, callback)
	local node = Instance.new("TextButton")
	node.Name = name
	node.BackgroundColor3 = palette.cream
	node.TextColor3 = palette.ink
	node.Font = Enum.Font.GothamBold
	node.TextSize = 16
	node.TextWrapped = true
	node.Text = text
	node.AutoButtonColor = true
	node.Parent = parent
	rounded(node)
	node.Activated:Connect(callback)
	return node
end

local start = makeButton(gui, "OpenAppraisal", "물건 살펴보기", function() end)
start.AnchorPoint = Vector2.new(0.5, 0)
start.Position = UDim2.new(0.5, 0, 0, 14)
start.Size = UDim2.new(0.65, 0, 0, 48)
local startLimit = Instance.new("UISizeConstraint")
startLimit.MaxSize = Vector2.new(300, 48)
startLimit.Parent = start
local intro = textLabel(gui, "CustomerLine", "손님: 이 오르골, 얼마에 사줄래요?")
intro.AnchorPoint = Vector2.new(0.5, 0)
intro.Position = UDim2.new(0.5, 0, 0, 70)
intro.Size = UDim2.new(0.7, 0, 0, 42)
intro.BackgroundTransparency = 0
intro.BackgroundColor3 = palette.cream
rounded(intro)
local introLimit = Instance.new("UISizeConstraint")
introLimit.MaxSize = Vector2.new(380, 42)
introLimit.Parent = intro

-- The shop remains visible: these controls occupy only the edges of the screen.
local stage = Instance.new("Frame")
stage.Name = "AppraisalPanel"
stage.Size = UDim2.fromScale(1, 1)
stage.BackgroundTransparency = 1
stage.Visible = false
stage.Parent = gui
local close = makeButton(stage, "CloseAppraisal", "← 가게", function() end)
close.Position = UDim2.new(0, 14, 0, 12)
close.Size = UDim2.fromOffset(88, 42)
local purse = textLabel(stage, "Money", "")
purse.AnchorPoint = Vector2.new(1, 0)
purse.Position = UDim2.new(1, -14, 0, 12)
purse.Size = UDim2.fromOffset(150, 42)
purse.BackgroundTransparency = 0
purse.BackgroundColor3 = palette.cream
rounded(purse)
local decline = makeButton(stage, "Decline", "안 살래요", function() end)
decline.Position = UDim2.new(0, 14, 0, 60)
decline.Size = UDim2.fromOffset(88, 40)
local speech = textLabel(stage, "Message", "")
speech.AnchorPoint = Vector2.new(0.5, 0)
speech.Position = UDim2.new(0.5, 0, 0, 10)
speech.Size = UDim2.new(0.42, 0, 0, 46)
speech.BackgroundTransparency = 0
speech.BackgroundColor3 = palette.cream
rounded(speech)
local speechLimit = Instance.new("UISizeConstraint")
speechLimit.MaxSize = Vector2.new(400, 46)
speechLimit.Parent = speech

local preview = Instance.new("ViewportFrame")
preview.Name = "ItemPreview"
preview.AnchorPoint = Vector2.new(0.5, 0.5)
preview.Position = UDim2.fromScale(0.5, 0.49)
preview.Size = UDim2.fromScale(0.55, 0.52)
preview.BackgroundTransparency = 1
preview.Ambient = Color3.fromRGB(220, 203, 180)
preview.LightColor = Color3.fromRGB(255, 225, 180)
preview.Active = true
preview.Parent = stage
local model = Instance.new("Model")
model.Parent = preview
local function part(name, size, pos, color)
	local node = Instance.new("Part")
	node.Name = name
	node.Anchored = true
	node.Size = size
	node.Position = pos
	node.Color = color
	node.Material = Enum.Material.Wood
	node.Parent = model
	return node
end
part("MusicBox", Vector3.new(4, 1.5, 2.6), Vector3.zero, Color3.fromRGB(103, 61, 37))
part("Lid", Vector3.new(4.2, 0.3, 2.8), Vector3.new(0, 0.9, 0), Color3.fromRGB(130, 80, 47))
part("Latch", Vector3.new(0.5, 0.55, 0.15), Vector3.new(0, 0.45, 1.34), Color3.fromRGB(210, 165, 87))
for index = 1, 3 do
	local mark = part("Mark" .. index, Vector3.new(0.22, 0.08, 0.22), Vector3.new((index - 2) * 0.48, 1.08, 0), Color3.fromRGB(230, 190, 110))
	mark.Material = Enum.Material.Metal
	if index ~= 2 then mark.Shape = Enum.PartType.Ball else mark.Orientation = Vector3.new(0, 45, 0) end
end
local repairMarks = {}
for index = 1, 3 do
	local mark = part("RepairMark" .. index, Vector3.new(0.09, 0.48, 0.04), Vector3.new(0.7 + index * 0.18, -0.1, 1.32), Color3.fromRGB(126, 218, 214))
	mark.Material = Enum.Material.Neon
	mark.Transparency = 1
	table.insert(repairMarks, mark)
end
local previewCamera = Instance.new("Camera")
previewCamera.Name = "AppraisalCamera"
previewCamera.FieldOfView = 50
previewCamera.CFrame = CFrame.lookAt(Vector3.new(6, 4.5, 7), Vector3.zero)
previewCamera.Parent = preview
preview.CurrentCamera = previewCamera
local dragInput, previousX
preview.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
		previousX = input.Position.X
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragInput and (input == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
		local delta = input.Position.X - previousX
		previousX = input.Position.X
		model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(delta * 0.5), 0))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragInput then dragInput = nil end
end)

local tip = textLabel(stage, "Tip", "옆으로 밀어서 돌려봐요")
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Position = UDim2.new(0.5, 0, 0.76, 0)
tip.Size = UDim2.new(0.55, 0, 0, 26)
tip.TextColor3 = palette.cream
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.AnchorPoint = Vector2.new(0.5, 1)
actions.Position = UDim2.new(0.5, 0, 1, -12)
actions.Size = UDim2.new(0.96, 0, 0, 72)
actions.BackgroundTransparency = 1
actions.Parent = stage
local actionLimit = Instance.new("UISizeConstraint")
actionLimit.MaxSize = Vector2.new(820, 72)
actionLimit.Parent = actions
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = actions

local controls, cameraState
local function setOpen(open)
	stage.Visible = open
	start.Visible = not open
	intro.Visible = not open
	local camera = workspace.CurrentCamera
	if open and camera then
		cameraState = { cameraType = camera.CameraType, subject = camera.CameraSubject, cframe = camera.CFrame }
		camera.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(camera, TweenInfo.new(0.45), { CFrame = CFrame.lookAt(Vector3.new(0, 7, 2), Vector3.new(0, 4, -10)) }):Play()
	elseif camera and cameraState then
		camera.CameraType = cameraState.cameraType
		camera.CameraSubject = cameraState.subject
		camera.CFrame = cameraState.cframe
		cameraState = nil
	end
	if controls then if open then controls:Disable() else controls:Enable() end end
end
start.Activated:Connect(function() if not stage.Visible then setOpen(true) end end)
close.Activated:Connect(function() if stage.Visible then setOpen(false) end end)
task.spawn(function()
	local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
	local ok, result = pcall(require, module)
	if ok then controls = result:GetControls() if stage.Visible then controls:Disable() end end
end)
task.spawn(function()
	local prompt = workspace:WaitForChild("MusicBox"):WaitForChild("Body"):WaitForChild("InspectPrompt")
	prompt.Triggered:Connect(function() if not stage.Visible then setOpen(true) end end)
end)

local state, pending
local offer = 320
local render
local function invoke(action, value)
	if pending then return end
	pending = true
	local success, result = pcall(function() return remote:InvokeServer(action, value, state and state.version) end)
	pending = false
	if not success or type(result) ~= "table" then
		speech.Text = "연결이 안 됐어요. 다시 눌러주세요."
		if action == "get" then task.delay(2, function() invoke("get") end) end
		return
	end
	if result.state then state = result.state end
	speech.Text = result.message or ""
	if action == "get" and not state and result.message == "잠시 후 다시 시도하세요." then
		task.delay(1, function() invoke("get") end)
	end
	if state then render() end
end
decline.Activated:Connect(function() invoke("decline") end)
local function button(name, text, callback, accent)
	local node = makeButton(actions, name, text, callback)
	node.Size = UDim2.new(0.31, -6, 1, 0)
	node.BackgroundColor3 = accent and palette.gold or palette.cream
	return node
end
render = function()
	for _, node in actions:GetChildren() do if node:IsA("GuiObject") then node:Destroy() end end
	purse.Text = "내 돈  " .. state.money
	decline.Visible = state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter"
	for _, mark in repairMarks do mark.Transparency = state.discovered.repair and 0 or 1 end
	preview.Visible = state.phase == "inspect"
	tip.Visible = state.phase == "inspect"
	if state.phase == "inspect" then
		local function clue(key, name, initial, share)
			local found, shared = state.discovered[key], state.disclosed[key]
			local caption = not found and initial or (shared and (share .. " ✓") or (share .. " 알리기"))
			button(name, caption, function() invoke(found and "disclose" or "discover", key) end, shared)
		end
		clue("mark", "MarkTool", "🔎 표시 찾기", "표시")
		clue("repair", "RepairTool", "✦ 자국 찾기", "자국")
		button("Negotiate", "가격 정하기 →", function() invoke("negotiate") end, true)
	elseif state.phase == "negotiate" then
		button("OfferDown", "− 10", function() offer = math.max(10, offer - 10) render() end)
		button("Offer", offer .. "코인에 살래요", function() invoke("offer", offer) end, true)
		button("OfferUp", "+ 10", function() offer = math.min(state.money, offer + 10) render() end)
	elseif state.phase == "counter" then
		button("CounterAccept", state.counter .. "코인에 살래요", function() invoke("counterAccept") end, true)
		button("CounterReject", "다른 가격 말하기", function() invoke("counterReject") end)
	elseif state.phase == "night" then
		if not state.observed then
			button("Observe", "뚜껑 열기", function() invoke("observe") end, true)
		else
			button("Store", "진열장에 넣기", function() invoke("store") end, true)
		end
	elseif state.phase == "sell" then
		button("SellGeneral", "손님에게 팔기\n350코인", function() invoke("sell", "general") end)
		button("SellCollector", "수집가에게 팔기\n500코인", function() invoke("sell", "collector") end, true)
		button("Display", "가게에 전시", function() invoke("display") end)
	else
		button("Done", "가게로 돌아가기", function() setOpen(false) end, true)
	end
end
invoke("get")
