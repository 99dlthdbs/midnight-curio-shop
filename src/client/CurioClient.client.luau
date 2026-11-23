local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("CurioAction")
local gui = Instance.new("ScreenGui")
gui.Name = "CurioPrototype"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local openButton = Instance.new("TextButton")
openButton.Name = "OpenAppraisal"
openButton.AnchorPoint = Vector2.new(0.5, 0)
openButton.Position = UDim2.fromScale(0.5, 0.03)
openButton.Size = UDim2.new(0.8, 0, 0, 52)
openButton.BackgroundColor3 = Color3.fromRGB(175, 126, 71)
openButton.TextColor3 = Color3.fromRGB(35, 28, 23)
openButton.Font = Enum.Font.GothamBold
openButton.TextSize = 18
openButton.TextWrapped = true
openButton.Text = "카운터의 오르골 감정하기"
openButton.Parent = gui
local openLimit = Instance.new("UISizeConstraint")
openLimit.MaxSize = Vector2.new(400, 52)
openLimit.Parent = openButton

local panel = Instance.new("Frame")
panel.Name = "AppraisalPanel"
panel.Visible = false
panel.Size = UDim2.fromScale(0.96, 0.94)
panel.Position = UDim2.fromScale(0.02, 0.03)
panel.BackgroundColor3 = Color3.fromRGB(39, 34, 29)
panel.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(1100, 1000)
limit.Parent = panel
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel
local function setAppraisalOpen(open)
	panel.Visible = open
	openButton.Visible = not open
end
openButton.Activated:Connect(function() setAppraisalOpen(true) end)
task.spawn(function()
	local object = workspace:WaitForChild("MusicBox")
	local body = object:WaitForChild("Body")
	local prompt = body:WaitForChild("InspectPrompt")
	prompt.Triggered:Connect(function() setAppraisalOpen(true) end)
end)

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.fromScale(1, 1)
content.BackgroundTransparency = 1
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.CanvasSize = UDim2.new()
content.ScrollBarThickness = 6
content.Parent = panel
local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 20)
padding.PaddingBottom = UDim.new(0, 20)
padding.PaddingLeft = UDim.new(0, 22)
padding.PaddingRight = UDim.new(0, 22)
padding.Parent = content
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 10)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = content

local order = 0
local function label(text, size)
	order += 1
	local node = Instance.new("TextLabel")
	node.LayoutOrder = order
	node.Size = UDim2.new(1, 0, 0, size or 44)
	node.BackgroundTransparency = 1
	node.TextColor3 = Color3.fromRGB(240, 230, 210)
	node.TextSize = 18
	node.Font = Enum.Font.Gotham
	node.TextWrapped = true
	node.TextXAlignment = Enum.TextXAlignment.Left
	node.Text = text
	node.Parent = content
	return node
end

local title = label("심야 골동품점  |  첫 거래", 44)
title.TextSize = 24
title.Font = Enum.Font.GothamBold
local closeButton = Instance.new("TextButton")
order += 1
closeButton.LayoutOrder = order
closeButton.Size = UDim2.new(1, 0, 0, 38)
closeButton.BackgroundColor3 = Color3.fromRGB(91, 74, 58)
closeButton.TextColor3 = Color3.fromRGB(240, 230, 210)
closeButton.Font = Enum.Font.Gotham
closeButton.TextSize = 16
closeButton.Text = "가게로 돌아가기"
closeButton.Parent = content
closeButton.Activated:Connect(function() setAppraisalOpen(false) end)
local preview = Instance.new("ViewportFrame")
preview.Name = "ItemPreview"
order += 1
preview.LayoutOrder = order
preview.Size = UDim2.new(1, 0, 0, 360)
preview.BackgroundColor3 = Color3.fromRGB(67, 52, 42)
preview.Ambient = Color3.fromRGB(185, 166, 140)
preview.LightColor = Color3.fromRGB(255, 215, 160)
preview.Parent = content
local model = Instance.new("Model")
model.Parent = preview
local function part(name, size, position, color)
	local node = Instance.new("Part")
	node.Name = name
	node.Anchored = true
	node.Size = size
	node.Position = position
	node.Color = color
	node.Material = Enum.Material.Wood
	node.Parent = model
	return node
end
part("MusicBox", Vector3.new(4, 1.5, 2.6), Vector3.new(0, 0, 0), Color3.fromRGB(103, 61, 37))
part("Lid", Vector3.new(4.2, 0.3, 2.8), Vector3.new(0, 0.9, 0), Color3.fromRGB(130, 80, 47))
part("Latch", Vector3.new(0.5, 0.55, 0.15), Vector3.new(0, 0.45, 1.34), Color3.fromRGB(210, 165, 87))
local gold = Color3.fromRGB(230, 190, 110)
local leftMark = part("MarkLeft", Vector3.new(0.2, 0.08, 0.2), Vector3.new(-0.48, 1.08, 0), gold)
leftMark.Shape = Enum.PartType.Ball
leftMark.Material = Enum.Material.Metal
local centerMark = part("MarkCenter", Vector3.new(0.25, 0.08, 0.25), Vector3.new(0, 1.08, 0), gold)
centerMark.Orientation = Vector3.new(0, 45, 0)
centerMark.Material = Enum.Material.Metal
local rightMark = part("MarkRight", Vector3.new(0.2, 0.08, 0.2), Vector3.new(0.48, 1.08, 0), gold)
rightMark.Shape = Enum.PartType.Ball
rightMark.Material = Enum.Material.Metal
local repairMarks = {}
for index = 1, 3 do
	local mark = part("RepairMark" .. index, Vector3.new(0.09, 0.48, 0.04), Vector3.new(0.7 + index * 0.18, -0.1, 1.32), Color3.fromRGB(126, 218, 214))
	mark.Material = Enum.Material.Neon
	mark.Transparency = 1
	table.insert(repairMarks, mark)
end
local camera = Instance.new("Camera")
camera.Name = "AppraisalCamera"
camera.FieldOfView = 50
camera.CFrame = CFrame.lookAt(Vector3.new(6, 4.5, 7), Vector3.new(0, 0, 0))
camera.Parent = preview
preview.CurrentCamera = camera
preview.Active = true
local zoomControls = Instance.new("Frame")
order += 1
zoomControls.LayoutOrder = order
zoomControls.Size = UDim2.new(1, 0, 0, 48)
zoomControls.BackgroundTransparency = 1
zoomControls.Parent = content
local zoomLayout = Instance.new("UIListLayout")
zoomLayout.FillDirection = Enum.FillDirection.Horizontal
zoomLayout.Padding = UDim.new(0, 10)
zoomLayout.Parent = zoomControls
local function changeZoom(delta)
	camera.FieldOfView = math.clamp(camera.FieldOfView + delta, 28, 70)
end
local function zoomButton(name, text, delta)
	local node = Instance.new("TextButton")
	node.Name = name
	node.Size = UDim2.new(0.5, -5, 1, 0)
	node.BackgroundColor3 = Color3.fromRGB(115, 90, 65)
	node.TextColor3 = Color3.fromRGB(250, 239, 218)
	node.Font = Enum.Font.GothamBold
	node.TextSize = 18
	node.Text = text
	node.Parent = zoomControls
	node.Activated:Connect(function() changeZoom(delta) end)
end
zoomButton("ZoomIn", "＋ 확대", -8)
zoomButton("ZoomOut", "－ 축소", 8)
local dragging = false
local previousX
preview.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		previousX = input.Position.X
	end
end)
preview.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		changeZoom(-input.Position.Z * 4)
	elseif dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position.X - previousX
		previousX = input.Position.X
		model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(delta * 0.5), 0))
	end
end)
preview.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)
label("드래그로 회전하고 버튼이나 마우스 휠로 확대·축소합니다.", 40)
local summary = label("", 55)
local reference = label("도감 비교 자료  ·  제작자 표식\n점  /  마름모  /  점\n뚜껑의 무늬와 순서를 비교하세요.", 100)
reference.Name = "MarkReference"
local evidence = label("", 150)
evidence.Name = "EvidenceRecord"
local message = label("연결 중...", 52)
local actions = Instance.new("Frame")
order += 1
actions.LayoutOrder = order
actions.Size = UDim2.new(1, 0, 0, 0)
actions.AutomaticSize = Enum.AutomaticSize.Y
actions.BackgroundTransparency = 1
actions.Parent = content
local actionLayout = Instance.new("UIListLayout")
actionLayout.Padding = UDim.new(0, 8)
actionLayout.Parent = actions

local state
local pending = false
local render
local function invoke(action, value)
	if pending then return end
	pending = true
	local success, result = pcall(function()
		return remote:InvokeServer(action, value, state and state.version)
	end)
	pending = false
	if not success or type(result) ~= "table" then
		message.Text = "서버에 연결하지 못했습니다. 다시 시도하세요."
		if action == "get" then task.delay(2, function() invoke("get") end) end
		return
	end
	if result.state then state = result.state end
	message.Text = result.message or ""
	if action == "get" and not state and result.message == "잠시 후 다시 시도하세요." then
		task.delay(1, function() invoke("get") end)
	end
	if state then render() end
end

local function button(text, callback)
	local node = Instance.new("TextButton")
	node.Size = UDim2.new(1, 0, 0, 44)
	node.BackgroundColor3 = Color3.fromRGB(175, 126, 71)
	node.TextColor3 = Color3.fromRGB(35, 28, 23)
	node.Font = Enum.Font.GothamBold
	node.TextSize = 17
	node.TextWrapped = true
	node.Text = text
	node.Parent = actions
	local rounded = Instance.new("UICorner")
	rounded.CornerRadius = UDim.new(0, 6)
	rounded.Parent = node
	node.Activated:Connect(callback)
end

render = function()
	for _, child in actions:GetChildren() do
		if child:IsA("GuiObject") then child:Destroy() end
	end
	local estimate = state.estimate and (state.estimate .. "코인") or "미입력"
	summary.Text = string.format("%d일차  ·  소지금 %d코인  ·  제안 %d/3\n손님 희망가 350코인  ·  나의 추정액 %s", state.day, state.money, state.offers, estimate)
	local mark = state.discovered.mark
		and "제작 각인 확인: 뚜껑의 점·마름모·점 무늬가 도감의 제작자 표식과 일치합니다."
		or "제작 각인 미확인: 뚜껑의 무늬를 확대경으로 살펴보세요."
	local repair = state.discovered.repair
		and "수선 흔적 확인: 자외선에 세 줄의 자국이 드러납니다. 수선 이력이 있어 추가 비용이 들 수 있습니다."
		or "수선 흔적 미확인: 자외선등으로 표면을 확인해 보세요."
	evidence.Text = mark .. "\n" .. repair .. "\n추정액은 나만의 기록이며 손님에게 공개되지 않습니다."
	for _, repairMark in repairMarks do
		repairMark.Transparency = state.discovered.repair and 0 or 1
	end
	if state.phase == "inspect" then
		button(state.discovered.mark and "각인 확인됨" or "확대경으로 각인 확인", function() invoke("discover", "mark") end)
		button(state.discovered.repair and "수선 흔적 확인됨" or "자외선등으로 수선 흔적 확인", function() invoke("discover", "repair") end)
		if state.discovered.mark then button("각인 " .. (state.disclosed.mark and "공개 중" or "숨김 중"), function() invoke("disclose", "mark") end) end
		if state.discovered.repair then button("수선 흔적 " .. (state.disclosed.repair and "공개 중" or "숨김 중"), function() invoke("disclose", "repair") end) end
		local input = Instance.new("TextBox")
		input.Size = UDim2.new(1, 0, 0, 46)
		input.BackgroundColor3 = Color3.fromRGB(238, 228, 210)
		input.TextColor3 = Color3.fromRGB(35, 28, 23)
		input.PlaceholderText = "나의 가치 추정액 입력"
		input.Text = state.estimate and tostring(state.estimate) or ""
		input.TextSize = 18
		input.ClearTextOnFocus = false
		input.Parent = actions
		button("추정액 기록", function() invoke("estimate", tonumber(input.Text)) end)
		button("흥정 시작", function() invoke("negotiate") end)
	elseif state.phase == "negotiate" then
		local input = Instance.new("TextBox")
		input.Size = UDim2.new(1, 0, 0, 46)
		input.BackgroundColor3 = Color3.fromRGB(238, 228, 210)
		input.TextColor3 = Color3.fromRGB(35, 28, 23)
		input.PlaceholderText = "제안할 코인"
		input.Text = ""
		input.TextSize = 18
		input.ClearTextOnFocus = false
		input.Parent = actions
		button("가격 제안", function() invoke("offer", tonumber(input.Text)) end)
	elseif state.phase == "counter" then
		button(state.counter .. "코인 역제안 수락", function() invoke("counterAccept") end)
		button("역제안 거절", function() invoke("counterReject") end)
	elseif state.phase == "night" then
		button("오르골 뚜껑 열기", function() invoke("observe") end)
		button("닫힌 진열함에 보관", function() invoke("store") end)
	elseif state.phase == "sell" then
		button("일반 구매자에게 판매 · 350코인", function() invoke("sell", "general") end)
		button("특수 수집가에게 판매 · 500코인", function() invoke("sell", "collector") end)
		button("가게에 전시", function() invoke("display") end)
	elseif state.phase == "closed" then
		button("첫 거래 완료", function() end)
	end
	if state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter" then
		button("거래 종료", function() invoke("decline") end)
	end
end

invoke("get")
