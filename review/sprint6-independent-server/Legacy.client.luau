-- Rojo keeps this script synchronized with the open Studio project.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer
local remote
local Rules = table.clone(require(ReplicatedStorage:WaitForChild("CurioRules")))
local Layout = require(ReplicatedStorage:WaitForChild("CurioLayout"))
local figma = {layout = require(ReplicatedStorage:WaitForChild("CurioFigmaLayout")), mode = false}
figma.sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
figma.syncPresentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
remote = figma.sync.client(script)
figma.priceView = require(script.Parent:WaitForChild("Sprint6PriceView"))
figma.confirmedCurrent, figma.confirmedPending = nil, {}
function Rules.priceInfo(_state) return figma.priceView.info(figma.confirmedCurrent) end
local PreviewDrag = require(ReplicatedStorage:WaitForChild("CurioPreviewDrag"))
local RotationMode = require(ReplicatedStorage:WaitForChild("CurioRotationMode"))
local CameraFit = require(ReplicatedStorage:WaitForChild("CurioCameraFit"))
local KeyboardEntry = require(ReplicatedStorage:WaitForChild("CurioKeyboardEntry"))
local Arrival = require(ReplicatedStorage:WaitForChild("CurioArrival"))
local PromptBinding = require(ReplicatedStorage:WaitForChild("CurioPromptBinding"))
local gui = Instance.new("ScreenGui")
gui.Name = "CurioPrototype"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local palette = {
	ink = Color3.fromRGB(55, 36, 27), cream = Color3.fromRGB(250, 235, 202),
	wood = Color3.fromRGB(103, 66, 45), gold = Color3.fromRGB(224, 171, 98),
	muted = Color3.fromRGB(221, 201, 163), teal = Color3.fromRGB(104, 163, 151),
}
local pending, recovering = false, false
local helpReading = false
local rotationBackHandled = {}
local state, invoke, stage, preview, keyboardEntry, updateHeaderNotice, recoveryNotice, focusMessage, rotationMode, helpPanel, reflow, stopDrag
local selectedClue, viewportMeasure
local scrollRevision, initialScrollRevision, viewScrollRevision, viewEpoch = 0, nil, nil, 0
local selectionRevision, sizeRevision, helpRefocusGeneration = 0, 0, 0
local focusContextRevision, baselineGeneration = 0, 0
local selectedScrollBaseline, resizeFocusCandidate
local queueHelpFocus
local displayConfirmed = false
local arrivalMessage = "손님: 안녕하세요! 이 물건 좀 봐 주실래요?"
local statusMessage, recoveryDetail, retainedSpeech = "", "", nil
-- Transient only: a confirmed customer story belongs to this trade session.
local customerStory
local trial
local function quotaBlocked()
	return trial and trial.status == "active" and (trial.sales == 2 or trial.sales == "unknown")
end
local function quotaReason()
	return trial and trial.sales == "unknown" and "오늘 판매 기록을 확인할 수 없어요. 살펴보고 안 살래요를 눌러요."
		or "오늘 판매 기회를 다 썼어요. 살펴보고 안 살래요를 눌러요."
end
local function trialText()
	if not trial then return "" end
	if trial.status == "legacy" then return "이전 기록 확인 중" end
	if trial.status == "complete" then return "3일 끝 · " .. (type(trial.completedTotal) == "number" and ("완료 손님 " .. tostring(trial.completedTotal) .. "명") or "완료 손님 수 확인 안 됨") end
	return trial.day .. "일 · 손님 " .. trial.customers .. "/3 · 판매 " .. (trial.sales == "unknown" and "확인 안 됨" or (tostring(trial.sales) .. "/2"))
end
local function recordSelectionScroll(node, retainPrior, guardScroll)
	baselineGeneration = (baselineGeneration or 0) + 1
	local generation = baselineGeneration
	if not retainPrior then selectedScrollBaseline, resizeFocusCandidate = nil, nil end
	if not node or not stage or not stage.Visible or not node:IsDescendantOf(stage) then return end
	local position, size, view, selection, sizeVersion = stage.CanvasPosition, stage.AbsoluteSize, viewEpoch, selectionRevision, sizeRevision
	local context, scroll = focusContextRevision or 0, scrollRevision
	local snapshot, phase = state, state and state.phase
	task.defer(function()
		if baselineGeneration ~= generation or (focusContextRevision or 0) ~= context or (guardScroll and scrollRevision ~= scroll)
			or GuiService.SelectedObject ~= node or selectionRevision ~= selection or sizeRevision ~= sizeVersion
			or not stage.Visible or stage.CanvasPosition ~= position or stage.AbsoluteSize ~= size
			or viewEpoch ~= view or state ~= snapshot or not state or state.phase ~= phase or pending or recovering then return end
		local helpToComplete = resizeFocusCandidate
		selectedScrollBaseline = {node = node, position = position, size = size, view = view, state = snapshot,
			phase = phase, selection = selection, sizeVersion = sizeVersion, scroll = scrollRevision, context = context, generation = generation}
		resizeFocusCandidate = nil
		if helpToComplete and helpToComplete.helpPending and helpToComplete.node == node
			and helpReading == helpToComplete.helpExpected and stage.CanvasPosition == helpToComplete.position
			and (scrollRevision == helpToComplete.scroll or (helpToComplete.resizeMoved and scrollRevision == helpToComplete.scroll + 1))
			and queueHelpFocus then queueHelpFocus(selectedScrollBaseline, helpToComplete.helpExpected) end
	end)
end
local captureResizeFocus
local function captureHelpFocus()
	local saved = selectedScrollBaseline
	if saved and GuiService.SelectedObject == saved.node and stage.Visible and not pending and not recovering
		and saved.node.Visible and saved.node.Active and saved.node.Selectable and saved.node.Parent
		and saved.node:IsDescendantOf(stage) and state == saved.state and state and state.phase == saved.phase
		and viewEpoch == saved.view and selectionRevision == saved.selection and sizeRevision == saved.sizeVersion
		and (focusContextRevision or 0) == saved.context and baselineGeneration == saved.generation
		and stage.AbsoluteSize == saved.size and stage.CanvasPosition == saved.position and scrollRevision == saved.scroll then return saved end
	local candidate = captureResizeFocus and captureResizeFocus()
	if not candidate or candidate ~= resizeFocusCandidate or not candidate.baseline
		or GuiService.SelectedObject ~= candidate.node or not stage.Visible or pending or recovering
		or not candidate.node.Visible or not candidate.node.Active or not candidate.node.Selectable or not candidate.node.Parent
		or not candidate.node:IsDescendantOf(stage) or state ~= candidate.state or not state or state.phase ~= candidate.phase
		or viewEpoch ~= candidate.view or selectionRevision ~= candidate.selection
		or (focusContextRevision or 0) ~= candidate.context or stage.CanvasPosition ~= candidate.position then return nil end
	return {node = candidate.node, position = stage.CanvasPosition, size = stage.AbsoluteSize, view = viewEpoch,
		state = state, phase = state.phase, selection = selectionRevision, sizeVersion = sizeRevision,
		scroll = scrollRevision, context = focusContextRevision or 0, generation = baselineGeneration,
		baseline = candidate.baseline, allowResizeAdvance = candidate.resizeMoved and scrollRevision == candidate.scroll}
end
queueHelpFocus = function(saved, expectedHelp)
	helpRefocusGeneration += 1
	local generation = helpRefocusGeneration
	if not saved then
		if resizeFocusCandidate then resizeFocusCandidate.helpPending = false end
		return
	end
	local base = selectedScrollBaseline
	if base and selectedScrollBaseline == base then
		local candidate = resizeFocusCandidate
		if not candidate or candidate.baseline ~= base or candidate.position ~= saved.position then
			candidate = {baseline = base, node = saved.node, selection = saved.selection, view = saved.view,
				state = saved.state, phase = saved.phase, context = saved.context, position = saved.position}
			resizeFocusCandidate = candidate
		end
		candidate.scroll, candidate.resizeMoved = saved.scroll, saved.allowResizeAdvance
		candidate.helpPending, candidate.helpExpected = true, expectedHelp
	end
	task.defer(function()
		if generation ~= helpRefocusGeneration or helpReading ~= expectedHelp or not stage.Visible or pending or recovering
			or (focusContextRevision or 0) ~= saved.context or baselineGeneration ~= saved.generation
			or GuiService.SelectedObject ~= saved.node or selectionRevision ~= saved.selection or sizeRevision ~= saved.sizeVersion
			or viewEpoch ~= saved.view or state ~= saved.state or not state or state.phase ~= saved.phase
			or stage.AbsoluteSize ~= saved.size or stage.CanvasPosition ~= saved.position
			or (scrollRevision ~= saved.scroll and not (saved.allowResizeAdvance and scrollRevision == saved.scroll + 1))
			or not saved.node.Visible or not saved.node.Active or not saved.node.Selectable or not saved.node.Parent
			or not saved.node:IsDescendantOf(stage) then return end
		local top = saved.node.AbsolutePosition.Y - stage.AbsolutePosition.Y + stage.CanvasPosition.Y
		local bottom = top + saved.node.AbsoluteSize.Y
		local offset = stage.CanvasPosition.Y
		if top < offset or bottom - top > stage.AbsoluteSize.Y then offset = top
		elseif bottom > offset + stage.AbsoluteSize.Y then offset = bottom - stage.AbsoluteSize.Y end
		offset = math.clamp(offset, 0, math.max(0, stage.CanvasSize.Y.Offset - stage.AbsoluteSize.Y))
		if resizeFocusCandidate and resizeFocusCandidate.baseline == base then resizeFocusCandidate.helpPending = false end
		if offset ~= stage.CanvasPosition.Y then
			stage.CanvasPosition = Vector2.new(stage.CanvasPosition.X, offset)
			viewScrollRevision = scrollRevision
			resizeFocusCandidate = {baseline = selectedScrollBaseline, node = saved.node,
				selection = saved.selection, view = saved.view, state = saved.state, phase = saved.phase, context = saved.context,
				position = stage.CanvasPosition, scroll = scrollRevision, resizeMoved = true}
			recordSelectionScroll(saved.node, true)
		elseif saved.baseline then
			recordSelectionScroll(saved.node, true, true)
		else
			resizeFocusCandidate = nil
		end
	end)
end
captureResizeFocus = function()
	local saved = resizeFocusCandidate and resizeFocusCandidate.baseline == selectedScrollBaseline and resizeFocusCandidate or selectedScrollBaseline
	if not saved or not stage.Visible or pending or recovering or GuiService.SelectedObject ~= saved.node
		or selectionRevision ~= saved.selection or viewEpoch ~= saved.view or (focusContextRevision or 0) ~= saved.context
		or state ~= saved.state or not state or state.phase ~= saved.phase
		or (scrollRevision ~= saved.scroll and not (saved.resizeMoved and scrollRevision == saved.scroll + 1))
		or stage.CanvasPosition ~= saved.position or not saved.node.Visible or not saved.node.Active
		or not saved.node.Selectable or not saved.node.Parent or not saved.node:IsDescendantOf(stage) then return nil end
	return saved
end
local function refreshFocusAfterResize(saved)
	if not saved then resizeFocusCandidate = nil return end
	local position, size, version = stage.CanvasPosition, stage.AbsoluteSize, sizeRevision
	local scroll, generation, helpGeneration = scrollRevision, baselineGeneration, helpRefocusGeneration
	local moved = position ~= saved.position
	local base = saved.baseline or saved
	local candidate = {baseline = base, node = saved.node, selection = saved.selection, view = saved.view,
		state = saved.state, phase = saved.phase, context = saved.context, position = position, scroll = scroll, resizeMoved = moved,
		helpPending = saved.helpPending, helpExpected = saved.helpExpected}
	resizeFocusCandidate = candidate
	task.defer(function()
		-- A resize can emit one deferred scroll signal for its own adjustment.
		local advance = scrollRevision - scroll
		if resizeFocusCandidate ~= candidate or selectedScrollBaseline ~= base or baselineGeneration ~= generation or sizeRevision ~= version
			or helpRefocusGeneration ~= helpGeneration or (focusContextRevision or 0) ~= saved.context
			or not stage.Visible or pending or recovering or GuiService.SelectedObject ~= saved.node
			or selectionRevision ~= saved.selection or viewEpoch ~= saved.view or state ~= saved.state
			or not state or state.phase ~= saved.phase or stage.CanvasPosition ~= position or stage.AbsoluteSize ~= size
			or (advance ~= 0 and not (moved and advance == 1)) or not saved.node.Visible or not saved.node.Active
			or not saved.node.Selectable or not saved.node.Parent or not saved.node:IsDescendantOf(stage) then return end
		if candidate.helpPending and helpReading == candidate.helpExpected then
			local ticket = captureHelpFocus()
			if ticket then queueHelpFocus(ticket, candidate.helpExpected) end
		else
			recordSelectionScroll(saved.node, true, true)
		end
	end)
end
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
	node.Activated:Connect(function(input)
		if helpReading and node:GetAttribute("AnswerClue") then
			-- Explicit pointer activation remains available; a keyboard selection
			-- displaced by device resizing must not submit behind the information pane.
			local kind = input and input.UserInputType
			if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
		end
		if node.Active and not pending and not recovering then callback() end
	end)
	node.SelectionGained:Connect(function(direction)
		if keyboardEntry then keyboardEntry:selectionGained(node, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None) end
		if not stage or not stage.Visible or not node:IsDescendantOf(stage) then return end
		local top = node.AbsolutePosition.Y - stage.AbsolutePosition.Y + stage.CanvasPosition.Y
		local bottom = top + node.AbsoluteSize.Y
		local scroll = stage.CanvasPosition.Y
		if node.AbsoluteSize.Y > stage.AbsoluteSize.Y then scroll = top
		elseif top < scroll then scroll = top elseif bottom > scroll + stage.AbsoluteSize.Y then scroll = bottom - stage.AbsoluteSize.Y end
		stage.CanvasPosition = Vector2.new(0, math.clamp(scroll, 0, math.max(0, stage.CanvasSize.Y.Offset - stage.AbsoluteSize.Y)))
		if recordSelectionScroll then recordSelectionScroll(node) end
	end)
	return node
end
-- Small native shapes avoid font-dependent symbol glyphs and remain non-interactive.
figma.drawIcon = function(parent, kind)
	local holder = Instance.new("Frame")
	holder.Name = "NativeIcon"
	holder.BackgroundTransparency, holder.BorderSizePixel = 1, 0
	holder.Active, holder.Selectable, holder.ZIndex = false, false, 11
	holder.Size, holder.Position = UDim2.fromOffset(18, 18), UDim2.new(0.5, -9, 0, 2)
	holder.Parent = parent
	local function piece(name, x, y, w, h, color, rotation, round)
		local part = Instance.new("Frame")
		part.Name, part.Position, part.Size = name, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		part.BackgroundColor3, part.BorderSizePixel = color, 0
		part.Rotation, part.ZIndex, part.Active, part.Selectable, part.Parent = rotation or 0, 11, false, false, holder
		if round then rounded(part, round) end
	end
	if kind == "inspect" then
		piece("LensRim", 1, 1, 12, 12, palette.wood, 0, 6)
		piece("LensGlass", 4, 4, 6, 6, palette.cream, 0, 3)
		piece("Handle", 11, 12, 6, 3, palette.wood, 45, 1)
	elseif kind == "mark" then
		piece("Tag", 2, 4, 14, 10, palette.teal, 0, 2)
		piece("TagHole", 4, 7, 3, 3, palette.cream, 0, 2)
		piece("TagLine", 9, 8, 5, 2, palette.wood, 0, 1)
	elseif kind == "repair" then
		piece("WrenchHead", 2, 1, 9, 9, palette.wood, 0, 4)
		piece("WrenchInset", 5, 1, 4, 5, palette.cream, 0, 2)
		piece("WrenchHandle", 8, 9, 8, 3, palette.wood, 45, 1)
	elseif kind == "price" then
		holder.Size = UDim2.fromOffset(26, 26)
		piece("CoinRim", 1, 1, 24, 24, palette.wood, 0, 12)
		piece("CoinFace", 4, 4, 18, 18, palette.gold, 0, 9)
		piece("CoinGlint", 7, 7, 5, 2, palette.cream, 0, 1)
		piece("CoinEdgeGlint", 7, 21, 12, 1, palette.cream, 0, 1)
	elseif kind == "story" then
		piece("BookCover", 1, 3, 16, 12, palette.wood, 0, 2)
		piece("BookLeft", 3, 5, 5, 8, palette.cream, 0, 1)
		piece("BookRight", 10, 5, 5, 8, palette.cream, 0, 1)
	elseif kind == "missing" then
		piece("EmptyRing", 3, 3, 12, 12, palette.wood, 0, 6)
		piece("RingCenter", 6, 6, 6, 6, palette.cream, 0, 3)
	elseif kind == "found" then
		piece("CheckShort", 2, 9, 7, 3, palette.wood, 45, 1)
		piece("CheckLong", 6, 7, 10, 3, palette.wood, -45, 1)
	elseif kind == "close" then
		piece("CloseSlash", 3, 8, 12, 3, palette.wood, 45, 1)
		piece("CloseBackslash", 3, 8, 12, 3, palette.wood, -45, 1)
	elseif kind == "back" then
		piece("ArrowStem", 3, 8, 12, 2, palette.wood, 0, 1)
		piece("ArrowTop", 2, 5, 7, 2, palette.wood, -45, 1)
		piece("ArrowBottom", 2, 11, 7, 2, palette.wood, 45, 1)
	end
	return holder
end
local function compactVisual(node, label, accent)
	node:SetAttribute("CompactVisual", true)
	node.BackgroundTransparency = 1
	node.TextTransparency = 1
	local face = textLabel(node, "CompactFace", label)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromOffset(32, 32)
	face.TextSize = 10
	if figma and figma.drawIcon then
		local kind = ({InspectTool = "inspect", MarkTool = "mark", RepairTool = "repair", Negotiate = "price", FigmaPrice = "price", AppraisalHelp = "story"})[node.Name]
		if kind then
			local icon = figma.drawIcon(face, kind)
			if node.Name == "AppraisalHelp" then
				local closeIcon = figma.drawIcon(face, "close")
				closeIcon.Name, closeIcon.Visible = "CloseIcon", false
				closeIcon.Position = UDim2.new(0.5, -9, 0, 2)
			end
			icon.Position = UDim2.new(0.5, kind == "price" and -13 or -9, 0.5, kind == "price" and -13 or -9)
			face.Text = ""
			if label:find("공개", 1, true) then face.Text = "공개" icon.Position = UDim2.new(0.5, -9, 0, 2) end
			if label:find("취소", 1, true) then face.Text = "취소" icon.Position = UDim2.new(0.5, -9, 0, 2) end
			local effect = node:GetAttribute("PriceEffect")
			if effect then
				face.Text = string.format("%+d코인", effect)
				face.Size = UDim2.fromOffset(40, 32)
				icon.Position = UDim2.new(0.5, -9, 0, 1)
			end
			face.TextSize = effect and 10 or 9
			if effect and node:GetAttribute("CustomerRequested") then
				icon.Visible = false
				face.Text = (node.Name == "MarkTool" and "표시 요청" or "자국 요청") .. "\n" .. string.format("%+d코인", effect)
				face.TextSize = 9
			end
			face.TextYAlignment = Enum.TextYAlignment.Bottom
		end
	end
	face.BackgroundTransparency = 0
	face.BackgroundColor3 = accent and palette.gold or palette.cream
	face.ZIndex = node.ZIndex + 1
	rounded(face, 8)
	if node.Name == "InspectTool" or node.Name == "MarkTool" or node.Name == "RepairTool" then
		local rim = Instance.new("UIStroke")
		rim.Name, rim.Color, rim.Thickness, rim.Transparency = "ToolRim", palette.wood, 1, 0.35
		rim.ApplyStrokeMode, rim.Parent = Enum.ApplyStrokeMode.Border, face
	end
	if figma and figma.installToolHint and (node.Name == "MarkTool" or node.Name == "RepairTool") then
		figma.installToolHint(node)
	end
end
local function compactAnswer(node, hasSymbols)
	node:SetAttribute("CompactVisual", true)
	node.BackgroundTransparency = 1
	node.TextTransparency = 1
	local face = textLabel(node, "CompactFace", node.Text)
	face.Position = UDim2.fromOffset(0, 0)
	face.Size = UDim2.new(1, 0, 1, 0)
	face.TextSize = node.TextSize
	face.TextYAlignment = hasSymbols and Enum.TextYAlignment.Bottom or Enum.TextYAlignment.Center
	face.BackgroundTransparency = 0
	face.BackgroundColor3 = palette.cream
	face.ZIndex = node.ZIndex + 1
	rounded(face)
end

-- The full TextButton.Text remains the action name. This small, noninteractive
-- hint appears only on selection or hover and never claims focus or scroll.
if figma then
figma.refreshToolHint = function()
	if figma.focusedToolHint and not figma.focusedToolHint.node.Parent then figma.focusedToolHint = nil end
	if figma.hoveredToolHint and not figma.hoveredToolHint.node.Parent then figma.hoveredToolHint = nil end
	if figma.touchedToolHint and not figma.touchedToolHint.node.Parent then figma.touchedToolHint = nil end
	local candidate = figma.focusedToolHint or figma.touchedToolHint or figma.hoveredToolHint
	if figma.activeToolHint then
		if figma.activeToolHint.Parent then figma.activeToolHint.Visible = false end
		figma.activeToolHint = nil
	end
	if candidate and figma.canShowToolHint and figma.canShowToolHint(candidate.node) then
		if candidate.node.AbsolutePosition and candidate.node.AbsolutePosition.X < 76 then
			candidate.hint.AnchorPoint = Vector2.new(0, 0.5)
			candidate.hint.Position = UDim2.new(1, 4, 0.5, 0)
		else
			candidate.hint.AnchorPoint = Vector2.new(1, 0.5)
			candidate.hint.Position = UDim2.new(0, -4, 0.5, 0)
		end
		candidate.hint.Visible = true
		figma.activeToolHint = candidate.hint
	end
end
figma.installToolHint = function(node)
	local hint = textLabel(node, "ToolHint", node:GetAttribute("ToolHintText") or node.Text)
	hint.AnchorPoint = Vector2.new(1, 0.5)
	hint.Position = UDim2.new(0, -4, 0.5, 0)
	hint.Size = UDim2.fromOffset(68, 36)
	hint.TextSize, hint.ZIndex = 11, 12
	hint.BackgroundTransparency, hint.BackgroundColor3 = 0, palette.cream
	hint.Active, hint.Selectable, hint.Visible = false, false, false
	rounded(hint, 6)
	local candidate = {node = node, hint = hint}
	node.SelectionGained:Connect(function() figma.focusedToolHint = candidate figma.refreshToolHint() end)
	node.SelectionLost:Connect(function()
		if figma.focusedToolHint == candidate then figma.focusedToolHint = nil end
		figma.refreshToolHint()
	end)
	node.MouseEnter:Connect(function() figma.hoveredToolHint = candidate figma.refreshToolHint() end)
	node.MouseLeave:Connect(function()
		if figma.hoveredToolHint == candidate then figma.hoveredToolHint = nil end
		figma.refreshToolHint()
	end)
	node.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then figma.touchedToolHint = candidate figma.refreshToolHint() end
	end)
	node.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and figma.touchedToolHint == candidate then
			figma.touchedToolHint = nil figma.refreshToolHint()
		end
	end)
end
end

local start = makeButton(gui, "OpenAppraisal", "물건 살펴보기", function() end)
start.Active = false
start.Selectable = false
start.AutoButtonColor = false
start.BackgroundTransparency = 0.5
start.TextTransparency = 0.45
start.AnchorPoint = Vector2.new(1, 0)
start.Position = UDim2.new(1, -14, 0, 14)
start.Size = UDim2.new(0.45, 0, 0, 48)
do
	local startLimit = Instance.new("UISizeConstraint")
	startLimit.MaxSize = Vector2.new(260, 48)
	startLimit.Parent = start
end
local intro = textLabel(gui, "CustomerLine", "손님: 안녕하세요! 이 물건 좀 봐 주실래요?")
intro.AnchorPoint = Vector2.new(1, 0)
intro.Position = UDim2.new(1, -14, 0, 70)
intro.Size = UDim2.new(0.45, 0, 0, 42)
intro.BackgroundTransparency = 0
intro.BackgroundColor3 = palette.cream
rounded(intro)
do
	local introLimit = Instance.new("UISizeConstraint")
	introLimit.MaxSize = Vector2.new(260, 1000)
	introLimit.Parent = intro
end
local function resizeIntro()
	local width = intro.AbsoluteSize.X
	if width < 1 then return end
	local height = math.max(42, TextService:GetTextSize(intro.Text, intro.TextSize, intro.Font, Vector2.new(math.max(1, width - 12), 10000)).Y + 12)
	if intro.Size.Y.Offset ~= height then intro.Size = UDim2.new(0.45, 0, 0, height) end
end
intro:GetPropertyChangedSignal("Text"):Connect(resizeIntro)
intro:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeIntro)

-- The shop remains visible: these controls occupy only the edges of the screen.
stage = Instance.new("ScrollingFrame")
stage.Name = "AppraisalPanel"
stage.Position = UDim2.fromOffset(0, Layout.headerHeight)
stage.Size = UDim2.new(1, 0, 1, -Layout.headerHeight)
stage.BackgroundTransparency = 1
stage.BorderSizePixel = 0
stage.CanvasSize = UDim2.fromOffset(0, 0)
stage.ScrollingDirection = Enum.ScrollingDirection.Y
stage.ScrollBarThickness = 8
stage.ScrollBarImageColor3 = palette.gold
stage.Visible = false
stage.Parent = gui
local close = makeButton(gui, "CloseAppraisal", "가게", function() end)
close.Position = UDim2.new(0, 14, 0, 12)
close.Size = UDim2.fromOffset(88, 44)
close.ZIndex = 10
close.Visible = false
figma.drawIcon(close, "back").Position = UDim2.fromOffset(8, 13)
local showHelp
local dismissHelp
local help = makeButton(gui, "AppraisalHelp", "가격·사연·후속 부탁", function() if showHelp then showHelp() end end)
help.AnchorPoint = Vector2.new(1, 0)
help.Position = UDim2.new(1, -14, 0, 12)
help.Size = UDim2.fromOffset(44, 44)
help.TextSize = 12
help.ZIndex = 10
help.Visible = false
compactVisual(help, "가격\n사연", false)

helpPanel = Instance.new("ScrollingFrame")
helpPanel.Name = "PriceHelpPanel"
helpPanel.Position = UDim2.fromOffset(12, 64)
helpPanel.Size = UDim2.new(0.2, 0, 1, -76)
helpPanel.BackgroundColor3 = palette.cream
helpPanel.BorderSizePixel = 0
helpPanel.ScrollBarThickness = 4
helpPanel.ScrollingDirection = Enum.ScrollingDirection.Y
helpPanel.Active = true
helpPanel.Selectable = true
helpPanel.Visible = false
helpPanel.ZIndex = 12
helpPanel.Parent = gui
rounded(helpPanel)
do
	local helpPanelLimit = Instance.new("UISizeConstraint")
	helpPanelLimit.MinSize = Vector2.new(108, 44)
	helpPanelLimit.MaxSize = Vector2.new(160, 220)
	helpPanelLimit.Parent = helpPanel
end
local helpPanelText = textLabel(helpPanel, "Text", "")
helpPanelText.Position = UDim2.fromOffset(6, 6)
helpPanelText.Size = UDim2.new(1, -12, 0, 0)
helpPanelText.TextSize = 14
helpPanelText.TextXAlignment = Enum.TextXAlignment.Left
helpPanelText.TextYAlignment = Enum.TextYAlignment.Top
helpPanelText.ZIndex = 13
figma.followupEntry = makeButton(helpPanel,"FollowupEntry","후속 부탁 보기",function()
    if state and state.phase=="inspect" and not pending and not recovering and not figma.sync.openFollowup(figma.followupEntry) then statusMessage="후속 부탁을 준비하고 있어요." if updateHeaderNotice then updateHeaderNotice() end end
end)
figma.followupEntry.Visible=false
figma.followupEntry.SelectionGained:Connect(function()
    local target=figma.followupEntry
    local top=target.AbsolutePosition.Y-helpPanel.AbsolutePosition.Y+helpPanel.CanvasPosition.Y
    local bottom=top+target.AbsoluteSize.Y local y=helpPanel.CanvasPosition.Y
    if top<y then y=top elseif bottom>y+helpPanel.AbsoluteSize.Y then y=bottom-helpPanel.AbsoluteSize.Y end
    helpPanel.CanvasPosition=Vector2.new(helpPanel.CanvasPosition.X,math.clamp(y,0,math.max(0,helpPanel.CanvasSize.Y.Offset-helpPanel.AbsoluteSize.Y)))
end)
local function resizeHelpPanel()
	local width = helpPanel.AbsoluteSize.X
	if width < 1 then return end
	local firstY = 6
	if figma and figma.mode and figma.decline and figma.decline.Parent == helpPanel and figma.decline.Visible then
		figma.decline.AnchorPoint = Vector2.zero
		figma.decline.Position, figma.decline.Size = UDim2.fromOffset(6, 6), UDim2.fromOffset(math.max(1, width - 12), 44)
		figma.decline.ZIndex = 13
		firstY = 58
	end
	helpPanelText.Position = UDim2.fromOffset(6, firstY)
	local height = math.ceil(TextService:GetTextSize(helpPanelText.Text, helpPanelText.TextSize, helpPanelText.Font, Vector2.new(math.max(1, width - 12), 10000)).Y)
	helpPanelText.Size = UDim2.new(1, -12, 0, height)
	local bottom = firstY + height + 6
	if figma and figma.mode and figma.detailsNodes then
		for _, node in figma.detailsNodes do
			if node ~= figma.decline and node.Parent == helpPanel and node.Visible then
				local rowHeight = math.max(38,
					math.ceil(TextService:GetTextSize(node.Text, node.TextSize, node.Font, Vector2.new(math.max(1, width - 24), 10000)).Y) + 12)
				node.AnchorPoint = Vector2.zero
				node.Position, node.Size = UDim2.fromOffset(6, bottom), UDim2.fromOffset(math.max(1, width - 12), rowHeight)
				node.ZIndex = 13
				bottom += rowHeight + 8
			end
		end
	end
    local entry=figma.followupEntry
    local ready=figma.storyId==((state and state.itemId or "")..":followup") and helpReading and state and state.phase=="inspect" and not pending and not recovering
    entry.Visible=ready and true or false entry.Active=entry.Visible entry.Selectable=entry.Visible
    if entry.Visible then
        local rowHeight=math.max(44,math.ceil(TextService:GetTextSize(entry.Text,entry.TextSize,entry.Font,Vector2.new(math.max(1,width-24),10000)).Y)+12)
        entry.AnchorPoint=Vector2.zero entry.Position=UDim2.fromOffset(6,bottom) entry.Size=UDim2.fromOffset(math.max(1,width-12),rowHeight) entry.ZIndex=13
        bottom+=rowHeight+8
    end
	helpPanel.CanvasSize = UDim2.fromOffset(0, bottom)
    local tradeStory = helpReading and state and (state.phase == "negotiate" or state.phase == "counter")
    local limit = helpPanel.FindFirstChildOfClass and helpPanel:FindFirstChildOfClass("UISizeConstraint")
    if limit then limit.MaxSize = Vector2.new(160, tradeStory and math.clamp(bottom, 44, 120) or 220) end
end
helpPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeHelpPanel)
local function reflowHelpPanel()
	if not helpReading or not reflow then return end
	local saved = captureHelpFocus()
	reflow()
	queueHelpFocus(saved, true)
end
helpPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflowHelpPanel)
helpPanel:GetPropertyChangedSignal("AbsolutePosition"):Connect(reflowHelpPanel)
helpPanelText:GetPropertyChangedSignal("Text"):Connect(resizeHelpPanel)
-- Native controls for the approved composition; the shop and item remain 3D.
-- This is a native approximation, not the Figma artwork or an image asset.
do
	local function piece(parent, name, position, size, color, z)
		local node = Instance.new("Frame")
		node.Name, node.Position, node.Size = name, position, size
		node.BackgroundColor3, node.BorderSizePixel, node.ZIndex = color, 0, z
		node.Active, node.Selectable, node.Parent = false, false, parent
		return node
	end
	figma.decor = {}
	figma.decor.screen = Instance.new("ScreenGui")
	figma.decor.screen.Name, figma.decor.screen.DisplayOrder = "NativeShopDecorLayer", -1
	figma.decor.screen.ResetOnSpawn, figma.decor.screen.Parent = false, gui.Parent
	gui.Destroying:Connect(function() figma.decor.screen:Destroy() end)
	figma.decor.root = Instance.new("Frame")
	figma.decor.root.Name, figma.decor.root.Size = "NativeShopDecor", UDim2.fromScale(1, 1)
	figma.decor.root.BackgroundTransparency, figma.decor.root.BorderSizePixel = 1, 0
	figma.decor.root.Active, figma.decor.root.Selectable, figma.decor.root.Visible = false, false, false
	figma.decor.root.ClipsDescendants, figma.decor.root.ZIndex, figma.decor.root.Parent = true, 1, figma.decor.screen
	figma.decor.side = piece(figma.decor.root, "DecorSideWindow", UDim2.fromOffset(116, 80), UDim2.fromOffset(14, 68), Color3.fromRGB(109, 70, 47), 1)
	figma.decor.side.ClipsDescendants = true
	do
		local pane = piece(figma.decor.side, "SideNightPane", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, -4), Color3.fromRGB(24, 52, 59), 2)
		local moon = piece(pane, "SideMoon", UDim2.new(0.5, -2, 0, 9), UDim2.fromOffset(4, 4), Color3.fromRGB(244, 221, 160), 3)
		rounded(moon, 2)
		for index, y in {23, 41, 53} do
			local star = piece(pane, "SideStar" .. index, UDim2.new(index % 2 == 0 and 0.7 or 0.3, -1, 0, y), UDim2.fromOffset(2, 2), Color3.fromRGB(242, 211, 146), 3)
			rounded(star, 1)
		end
		piece(figma.decor.side, "SideSill", UDim2.new(0, 0, 1, -4), UDim2.new(1, 0, 0, 4), Color3.fromRGB(156, 104, 63), 3)
	end
	figma.decor.window = piece(figma.decor.root, "DecorWindow", UDim2.fromOffset(6, 48), UDim2.fromOffset(120, 150), Color3.fromRGB(109, 70, 47), 1)
	rounded(figma.decor.window, 8)
	do
		local pane = piece(figma.decor.window, "NightPane", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Color3.fromRGB(24, 52, 59), 2)
		rounded(pane, 4)
		local moon = piece(pane, "Moon", UDim2.fromOffset(12, 6), UDim2.fromOffset(14, 14), Color3.fromRGB(244, 221, 160), 3)
		rounded(moon, 7)
		local shadow = piece(pane, "MoonCutout", UDim2.fromOffset(18, 3), UDim2.fromOffset(12, 12), Color3.fromRGB(24, 52, 59), 4)
		rounded(shadow, 6)
		for index, x in {32, 52, 68} do
			local star = piece(pane, "NightLight" .. index, UDim2.fromOffset(x, index == 2 and 16 or 7), UDim2.fromOffset(4, 4), Color3.fromRGB(242, 211, 146), 3)
			rounded(star, 2)
		end
		piece(pane, "WindowMullion", UDim2.new(0.5, -1, 0, 0), UDim2.new(0, 2, 1, 0), Color3.fromRGB(156, 104, 63), 5)
		piece(pane, "WindowCrossbar", UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 2), Color3.fromRGB(156, 104, 63), 5)
		piece(figma.decor.window, "WindowSill", UDim2.new(0, 0, 1, -3), UDim2.new(1, 0, 0, 3), Color3.fromRGB(156, 104, 63), 5)
	end
	figma.decor.shelf = piece(figma.decor.root, "DecorShelf", UDim2.new(1, -126, 1, -88), UDim2.fromOffset(118, 24), Color3.fromRGB(86, 55, 41), 1)
	do
		local shelf = figma.decor.shelf
		piece(shelf, "ShelfBack", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Color3.fromRGB(57, 44, 38), 2)
		piece(shelf, "ShelfRail", UDim2.new(0, 0, 1, -4), UDim2.new(1, 0, 0, 4), Color3.fromRGB(156, 104, 63), 3)
		for index, x in {12, 31, 50, 72, 91} do
			local curio = piece(shelf, "ShelfCurio" .. index, UDim2.fromOffset(x, 5), UDim2.fromOffset(12, 14), index % 2 == 0 and Color3.fromRGB(174, 123, 75) or Color3.fromRGB(95, 135, 123), 3)
			rounded(curio, 3)
			piece(curio, "Label", UDim2.fromOffset(3, 6), UDim2.fromOffset(6, 2), Color3.fromRGB(225, 194, 140), 4)
		end
		local glow = piece(shelf, "ShelfGlow", UDim2.fromOffset(108, 7), UDim2.fromOffset(3, 3), Color3.fromRGB(244, 214, 150), 4)
		rounded(glow, 2)
		local glint = piece(shelf, "ShelfGlint", UDim2.fromOffset(105, 12), UDim2.fromOffset(2, 2), Color3.fromRGB(235, 183, 105), 4)
		rounded(glint, 1)
	end
	figma.decor.lamp = piece(figma.decor.root, "DecorLamp", UDim2.new(1, -76, 1, -62), UDim2.fromOffset(50, 52), Color3.fromRGB(213, 165, 91), 1)
	figma.decor.lamp.BackgroundTransparency = 1
	do
		local lamp = figma.decor.lamp
		local glow = piece(lamp, "LampGlow", UDim2.fromOffset(0, 0), UDim2.fromOffset(50, 38), Color3.fromRGB(238, 194, 115), 1)
		glow.BackgroundTransparency = 0.7
		rounded(glow, 19)
		local shade = piece(lamp, "LampShade", UDim2.fromOffset(7, 2), UDim2.fromOffset(36, 21), Color3.fromRGB(239, 198, 121), 2)
		rounded(shade, 6)
		piece(shade, "ShadeRim", UDim2.new(0, 4, 1, -4), UDim2.new(1, -8, 0, 2), Color3.fromRGB(186, 132, 69), 3)
		for index, x in {10, 25} do
			piece(shade, "ShadeRib" .. index, UDim2.fromOffset(x, 4), UDim2.fromOffset(2, 12), Color3.fromRGB(220, 173, 96), 3)
		end
		piece(lamp, "LampStem", UDim2.fromOffset(23, 23), UDim2.fromOffset(4, 21), Color3.fromRGB(163, 111, 64), 2)
		local base = piece(lamp, "LampBase", UDim2.fromOffset(12, 43), UDim2.fromOffset(26, 6), Color3.fromRGB(108, 72, 48), 2)
		rounded(base, 4)
	end
end
figma.board = Instance.new("Frame")
figma.board.Name = "ClueBoard"
figma.board.Position = UDim2.fromOffset(14, 70)
figma.board.Size = UDim2.fromOffset(99, 122)
figma.board.BackgroundColor3 = Color3.fromRGB(245, 228, 192)
figma.board.BorderSizePixel = 0
figma.board.Visible = false
figma.board.ZIndex = 8
figma.board.Parent = gui
rounded(figma.board, 8)
do
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Transparency = Color3.fromRGB(194, 147, 75), 1, 0.25
	rim.Parent = figma.board
end
figma.title = textLabel(gui, "ClueBoardTitle", "단서")
figma.title.Position = UDim2.fromOffset(27, 58)
figma.title.Size = UDim2.fromOffset(72, 27)
figma.title.TextSize = 12
figma.title.BackgroundTransparency = 0
figma.title.BackgroundColor3 = Color3.fromRGB(23, 62, 58)
figma.title.TextColor3 = palette.cream
figma.title.Visible = false
figma.title.ZIndex = 9
rounded(figma.title, 9)
figma.mark = textLabel(figma.board, "MarkStatus", "")
figma.mark.Position = UDim2.fromOffset(25, 14)
figma.mark.Size = UDim2.fromOffset(66, 27)
figma.mark.TextSize = 11
figma.mark.TextXAlignment = Enum.TextXAlignment.Left
figma.mark.ZIndex = 9
figma.mark.TextTransparency = 1
figma.repair = textLabel(figma.board, "RepairStatus", "")
figma.repair.Position = UDim2.fromOffset(25, 45)
figma.repair.Size = UDim2.fromOffset(66, 27)
figma.repair.TextSize = 11
figma.repair.TextXAlignment = Enum.TextXAlignment.Left
figma.repair.ZIndex = 9
figma.repair.TextTransparency = 1
figma.story = textLabel(figma.board, "StoryStatus", "사연·가격\n도움말")
figma.story.Position = UDim2.fromOffset(25, 75)
figma.story.Size = UDim2.fromOffset(66, 30)
figma.story.TextSize = 11
figma.story.TextXAlignment = Enum.TextXAlignment.Left
figma.story.ZIndex = 9
figma.drawIcon(figma.board, "mark").Position = UDim2.fromOffset(16, 18)
figma.drawIcon(figma.board, "repair").Position = UDim2.fromOffset(16, 49)
figma.drawIcon(figma.board, "story").Position = UDim2.fromOffset(5, 81)
figma.markMissing = figma.drawIcon(figma.board, "missing")
figma.markFound = figma.drawIcon(figma.board, "found")
figma.repairMissing = figma.drawIcon(figma.board, "missing")
figma.repairFound = figma.drawIcon(figma.board, "found")
figma.markMissing.Name, figma.markFound.Name = "MarkMissing", "MarkFound"
figma.repairMissing.Name, figma.repairFound.Name = "RepairMissing", "RepairFound"
figma.markMissing.Position, figma.markFound.Position = UDim2.fromOffset(65, 18), UDim2.fromOffset(65, 18)
figma.repairMissing.Position, figma.repairFound.Position = UDim2.fromOffset(65, 49), UDim2.fromOffset(65, 49)
figma.scrollCue = textLabel(gui, "ClueMore", "아래로 밀면\n더 볼 수 있어요")
figma.scrollCue.Position = UDim2.fromOffset(14, 200)
figma.scrollCue.Size = UDim2.fromOffset(99, 44)
figma.scrollCue.TextSize = 11
figma.scrollCue.TextColor3 = palette.cream
figma.scrollCue.Visible = false
figma.scrollCue.ZIndex = 8
figma.storyButton = makeButton(gui, "ClueStory", "사연·가격·후속 부탁 보기", function() if showHelp then showHelp() end end)
figma.storyButton.Position = UDim2.fromOffset(14, 141)
figma.storyButton.Size = UDim2.fromOffset(99, 44)
figma.storyButton.BackgroundTransparency = 1
figma.storyButton.TextTransparency = 1
figma.storyButton:SetAttribute("CompactVisual", true)
figma.storyButton.Visible = false
figma.storyButton.ZIndex = 10
figma.balance = textLabel(gui, "AppraisalBalance", "")
figma.balance.AnchorPoint = Vector2.new(1, 0)
figma.balance.Position = UDim2.new(1, -14, 0, 12)
figma.balance.Size = UDim2.fromOffset(65, 27)
figma.balance.TextSize = 12
figma.balance.BackgroundTransparency = 0
figma.balance.BackgroundColor3 = Color3.fromRGB(60, 45, 39)
figma.balance.TextColor3 = palette.cream
figma.balance.Visible = false
figma.balance.ZIndex = 10
rounded(figma.balance, 14)
keyboardEntry = KeyboardEntry.new({
	getSelected = function() return GuiService.SelectedObject end,
	setSelected = function(node) GuiService.SelectedObject = node end,
	isOwn = function(node) return node == close or node == help or (figma and (node == figma.storyButton or node == figma.exhibitionOpen or node == figma.pendingOpen or (figma.pendingPanel and node:IsDescendantOf(figma.pendingPanel)) or (figma.exhibitionPanel and node:IsDescendantOf(figma.exhibitionPanel)))) or node == helpPanel or node == recoveryNotice or node == stage or node == preview or node:IsDescendantOf(stage) or node:IsDescendantOf(helpPanel) end,
	canInteract = function()
		return stage.Visible and state ~= nil
			and GuiService.GuiNavigationEnabled and not GuiService.MenuIsOpen and UserInputService:GetFocusedTextBox() == nil
	end,
	canEnter = function() return true end,
	canRestore = function() return not pending and not recovering end,
	getTarget = function()
		if recovering and recoveryNotice and recoveryNotice.Visible and recoveryNotice.Active and recoveryNotice.Selectable and recoveryNotice.Parent ~= nil then return recoveryNotice end
		return close
	end,
	canSelect = function(node) return node.Visible and node.Active and node.Selectable and node.Parent ~= nil end,
})
local keyboardConnections = {}
local function connectKeyboard(signal, callback)
	table.insert(keyboardConnections, signal:Connect(callback))
end
connectKeyboard(stage.SelectionGained, function(direction)
	keyboardEntry:selectionGained(stage, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None)
end)
local function keyboardModifierDown()
	for _, key in {Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl,
		Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt, Enum.KeyCode.LeftMeta, Enum.KeyCode.RightMeta,
		Enum.KeyCode.LeftSuper, Enum.KeyCode.RightSuper} do
		if UserInputService:IsKeyDown(key) then return true end
	end
	return false
end
local function isGamepadInput(inputType)
	return string.find(tostring(inputType), "Gamepad", 1, true) ~= nil
end
connectKeyboard(UserInputService.InputBegan, function(input, processed)
	local selected = GuiService.SelectedObject
	local helpBack = input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB
	local ownHelpSelection = helpReading and helpBack and selected and (selected == help or selected == helpPanel or selected == close
		or selected == recoveryNotice or selected == stage or selected == preview or selected:IsDescendantOf(stage) or selected:IsDescendantOf(helpPanel))
	if helpReading and helpBack and not processed and not pending and not recovering and stage.Visible and not GuiService.MenuIsOpen
		and UserInputService:GetFocusedTextBox() == nil and not keyboardModifierDown()
		and not (rotationMode and rotationMode:isActive()) and not rotationBackHandled[input.KeyCode] and ownHelpSelection then
		if dismissHelp then dismissHelp(true) end
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.F6 then
			local blocked = processed or keyboardModifierDown()
			if not blocked and rotationMode then rotationMode:exit() end
			keyboardEntry:begin(blocked)
		end
	elseif isGamepadInput(input.UserInputType) then
		keyboardEntry:relinquish()
	else
		keyboardEntry:cancel()
	end
end)
connectKeyboard(UserInputService.InputEnded, function(input)
	rotationBackHandled[input.KeyCode] = nil
	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.F6 then keyboardEntry:release() end
end)
connectKeyboard(UserInputService.WindowFocusReleased, function() table.clear(rotationBackHandled) keyboardEntry:windowLost() end)
connectKeyboard(UserInputService.LastInputTypeChanged, function(inputType)
	if isGamepadInput(inputType) then keyboardEntry:relinquish()
	elseif inputType ~= Enum.UserInputType.Keyboard then keyboardEntry:cancel() end
end)
connectKeyboard(UserInputService.TextBoxFocused, function() table.clear(rotationBackHandled) keyboardEntry:cancel() end)
connectKeyboard(GuiService.MenuOpened, function() table.clear(rotationBackHandled) keyboardEntry:cancel() end)
connectKeyboard(GuiService:GetPropertyChangedSignal("SelectedObject"), function()
	selectionRevision = (selectionRevision or 0) + 1
	selectedScrollBaseline = nil
	keyboardEntry:selectionChanged()
	if recordSelectionScroll then recordSelectionScroll(GuiService.SelectedObject) end
	if updateHeaderNotice then updateHeaderNotice() end
end)
connectKeyboard(GuiService:GetPropertyChangedSignal("GuiNavigationEnabled"), function()
	if not GuiService.GuiNavigationEnabled then
		keyboardEntry:cancel()
		if rotationMode then rotationMode:exit() end
	end
	if updateHeaderNotice then updateHeaderNotice() end
end)
local function disposeKeyboard()
	keyboardEntry:windowLost()
	for _, connection in keyboardConnections do connection:Disconnect() end
	table.clear(keyboardConnections)
end
gui.Destroying:Connect(disposeKeyboard)
script.Destroying:Connect(disposeKeyboard)
local scrollHint = Instance.new("ScrollingFrame")
scrollHint.Name = "ScrollHint"
scrollHint.AnchorPoint = Vector2.new(0.5, 0)
scrollHint.Position = UDim2.new(0.5, 48, 0, 12)
scrollHint.Size = UDim2.new(1, -124, 0, 42)
scrollHint.BackgroundColor3 = palette.cream
scrollHint.BorderSizePixel = 0
scrollHint.ScrollBarThickness = 4
scrollHint.Active, scrollHint.Selectable = true, true
scrollHint.ScrollingDirection = Enum.ScrollingDirection.Y
scrollHint.CanvasSize = UDim2.fromOffset(0, 0)
scrollHint.Visible = false
scrollHint.ZIndex = 10
scrollHint.Parent = gui
rounded(scrollHint)
local scrollHintLimit = Instance.new("UISizeConstraint")
scrollHintLimit.MaxSize = Vector2.new(10000, 10000)
scrollHintLimit.Parent = scrollHint
local scrollHintText = textLabel(scrollHint, "Text", "옆 여백을 밀어 더 봐요")
scrollHintText.Position = UDim2.fromOffset(4, 6)
scrollHintText.Size = UDim2.new(1, -12, 0, 0)
scrollHintText.TextSize = 14
scrollHintText.ZIndex = 11
scrollHintText.TextYAlignment = Enum.TextYAlignment.Top
-- The measured fallback has its own 44px scroll target on the right. Long
-- numbers remain intact in the canvas rather than being shortened or clipped.
do
	local fallback = Instance.new("ScrollingFrame")
	fallback.Name = "TradeBalanceFallback"
	fallback.AnchorPoint = Vector2.new(1, 0)
	fallback.BackgroundColor3, fallback.BorderSizePixel = palette.cream, 0
	fallback.ScrollBarThickness = 4
	fallback.ScrollingDirection = Enum.ScrollingDirection.XY
	fallback.Active, fallback.Selectable, fallback.Visible = true, true, false
	fallback.ZIndex, fallback.Parent = 10, gui
	rounded(fallback)
	local label = textLabel(fallback, "Text", "")
	label.TextSize, label.TextWrapped, label.ZIndex = 14, false, 11
	label.Position = UDim2.fromOffset(6, 2)
	label.TextXAlignment, label.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	figma.updateTradeFallback = function(show, digits, availableWidth)
		if not show and GuiService.SelectedObject == fallback then
			local target = stage.Visible and close.Visible and close.Active and close.Selectable and close or nil
			if target and keyboardEntry then keyboardEntry:transfer(fallback, target) end
			GuiService.SelectedObject = target
		end
		if not show then fallback.Visible = false return end
		local value = "잔액(코인)\n" .. digits
		if not fallback.Visible or label.Text ~= value then fallback.CanvasPosition = Vector2.zero end
		fallback.Visible = true
		local size = TextService:GetTextSize(value, label.TextSize, label.Font, Vector2.new(10000, 10000))
		local cap = math.clamp(math.floor(availableWidth * 0.30), 150, 190)
		local width = math.clamp(math.ceil(size.X) + 12, 120, cap)
		local canvasWidth, canvasHeight = math.max(width, math.ceil(size.X) + 12), math.max(44, math.ceil(size.Y) + 8)
		fallback.Position, fallback.Size = UDim2.new(1, -70, 0, 12), UDim2.fromOffset(width, 44)
		fallback.CanvasSize = UDim2.fromOffset(canvasWidth, canvasHeight)
		label.Text, label.Size = value, UDim2.fromOffset(canvasWidth - 12, canvasHeight - 8)
	end
end
recoveryNotice = makeButton(gui, "RecoveryNotice", "연결 안내 보기", function() end)
recoveryNotice.Position = UDim2.fromOffset(110, 12)
recoveryNotice.Size = UDim2.new(1, -124, 0, 44)
recoveryNotice.TextSize = 14
recoveryNotice.ZIndex = 10
recoveryNotice.Visible = false
local keyboardGuide = textLabel(gui, "KeyboardGuide", "")
keyboardGuide.Position = UDim2.fromOffset(110, 56)
keyboardGuide.Size = UDim2.new(1, -124, 0, 24)
keyboardGuide.TextSize = 12
keyboardGuide.BackgroundTransparency = 0
keyboardGuide.BackgroundColor3 = palette.cream
keyboardGuide.Visible = false
keyboardGuide.ZIndex = 10
rounded(keyboardGuide)
local customerBubble = textLabel(gui, "CustomerBubble", "이거 봐 주실래요?")
customerBubble.AnchorPoint = Vector2.new(0.5, 0)
customerBubble.Position = UDim2.new(0.3, 0, 0, 0)
customerBubble.Size = UDim2.fromOffset(124, 24)
customerBubble.TextSize = 12
customerBubble.BackgroundTransparency = 0
customerBubble.BackgroundColor3 = palette.cream
customerBubble.Visible = false
customerBubble.ZIndex = 10
rounded(customerBubble)
-- Fixed context beside the back control; it never requires opening the details pane.
local quotaBanner = textLabel(gui, "QuotaBanner", "")
quotaBanner.Position = UDim2.fromOffset(110, 12)
quotaBanner.Size = UDim2.fromOffset(125, 44)
quotaBanner.TextSize = 12
quotaBanner.BackgroundTransparency = 0
quotaBanner.BackgroundColor3 = palette.cream
quotaBanner.Visible = false
quotaBanner.ZIndex = 10
rounded(quotaBanner)
local feedback, feedbackText, syncFeedbackVisibility, resizeFeedback
figma.canShowToolHint = function(node)
	return stage.Visible and state and state.phase == "inspect" and not selectedClue
		and not helpReading and not pending and not recovering and statusMessage == ""
		and not (feedback and feedback.Visible) and node.Parent and node.Visible and node.Active and node.Selectable
		and node:IsDescendantOf(stage) and true or false
end
local function compactClueHeader()
	if not viewportMeasure or not state or not stage.Visible then return nil end
	local size = viewportMeasure.AbsoluteSize
	local trade = state.phase == "negotiate" or state.phase == "counter"
	if trade and size.X >= 565 and size.Y >= 260 then
		local left = math.floor(size.X * 0.72)
		return left, math.max(1, size.X - left - 70)
	end
	if state.phase ~= "inspect" then return nil end
	-- On wide screens keep every notice beside the customer's central face,
	-- including requests and recovery, while retaining its independent scroll.
	if size.X >= 900 and size.Y > 500 then
		local left = math.floor(size.X * 0.72)
		return left, math.max(1, size.X - left - 70)
	end
	if pending or recovering then return nil end
	if size.X < Layout.landscapeMinWidth or size.Y < 260 or size.Y > 500 or size.X <= size.Y then return nil end
	local left = math.floor(size.X * 0.72)
	return left, math.max(1, size.X - left - 70)
end
updateHeaderNotice = function()
	if feedback and (not stage.Visible or pending or recovering) then feedback.Visible = false end
	recoveryNotice.Visible = stage.Visible and recovering
	if recovering then
		local reconnect = type(recoveryDetail) == "string" and string.find(recoveryDetail, "다시 접속", 1, true)
		local trade = state and (state.phase == "negotiate" or state.phase == "counter")
		recoveryNotice.TextSize = 12
		recoveryNotice.Text = reconnect and "다시 접속해 주세요" or (trade and "연결 확인 중\n거래 결과 확인" or "진행 확인 중")
	end
	help.Visible = stage.Visible and state ~= nil and (state.phase == "inspect" or (customerStory ~= nil and (state.phase == "negotiate" or state.phase == "counter"))) and not pending and not recovering
	if help.Visible and not helpReading then
		local trading = state.phase ~= "inspect"
		help.Text = trading and "손님 이야기 열기" or "가격·사연·후속 부탁"
		local face = help.FindFirstChild and help:FindFirstChild("CompactFace")
        if face then
            face.Text = trading and "사연" or ""
            local icon = face.FindFirstChild and face:FindFirstChild("NativeIcon")
            if icon then
                icon.Visible = true
                icon.Position = trading and UDim2.new(0.5, -9, 0, 1) or UDim2.new(0.5, -9, 0.5, -9)
            end
        end
	end
	local hintWidth = help.Visible and -178 or -124
	local hintCenter = help.Visible and 21 or 48
	local compactLeft, compactWidth
	if compactClueHeader then compactLeft, compactWidth = compactClueHeader() end
	local tradePending = state and (state.phase == "negotiate" or state.phase == "counter")
	-- The first price line starts 8 pixels into the trade rail. Only replace it
	-- when scrolling starts clipping it; the initial view already shows it.
	local showTradePrice = tradePending and compactLeft and not pending and not recovering and statusMessage == ""
		and stage.CanvasPosition and stage.CanvasPosition.Y > 8
	local singleBalance, fallbackBalance, balanceText = false, false, nil
	if tradePending and compactLeft and not pending and not recovering and statusMessage == ""
		and not (feedback and feedback.Visible) and type(state.money) == "number" then
		local digits = tostring(state.money)
		local price = showTradePrice and ("희망 " .. tostring(Rules.priceInfo(state).expected) .. "\n") or ""
		balanceText = price .. "잔액(코인)\n" .. digits
		local size = TextService:GetTextSize(balanceText, scrollHintText.TextSize, scrollHintText.Font, Vector2.new(108, 10000))
		local digitSize = TextService:GetTextSize(digits, scrollHintText.TextSize, scrollHintText.Font, Vector2.new(10000, 10000))
		singleBalance = digitSize.X <= 108 and size.Y <= 52
		fallbackBalance = not singleBalance
	end
	if figma and figma.syncTradeBalance and not pending and not recovering then figma.syncTradeBalance(singleBalance or fallbackBalance) end
	if figma and figma.updateTradeFallback then
		figma.updateTradeFallback(fallbackBalance and stage.Visible, fallbackBalance and tostring(state.money) or "", viewportMeasure and viewportMeasure.AbsoluteSize.X or 0)
	end
	if compactLeft and (viewportMeasure.AbsoluteSize.Y > 500 or (state and (state.phase == "negotiate" or state.phase == "counter"))) then
		recoveryNotice.Position = UDim2.new(0, compactLeft, 0, 12)
		recoveryNotice.Size = UDim2.new(0, compactWidth, 0, 44)
	else
		recoveryNotice.Position = UDim2.new(0, 110, 0, 12)
		recoveryNotice.Size = UDim2.new(1, -124, 0, 44)
	end
	local showFigma = figma and figma.mode and stage.Visible and state and state.phase == "inspect" and not pending and not recovering and true or false
	if figma and figma.board then
		local detailsTop = figma.detailsTop and stage.AbsolutePosition.Y + figma.detailsTop - stage.CanvasPosition.Y or math.huge
		local boardVisible = showFigma and not helpReading and detailsTop >= 192
		if figma.decor then figma.decor.root.Visible = showFigma and (boardVisible or helpReading) end
		figma.board.Visible = boardVisible
		figma.title.Visible = boardVisible
		figma.storyButton.Visible = boardVisible
		local cueHeight = showFigma and math.min(44, math.max(0, viewportMeasure.AbsoluteSize.Y - 55 - 201)) or 0
		figma.scrollCue.Size = UDim2.fromOffset(99, cueHeight)
		figma.scrollCue.Text = cueHeight < 40 and "아래로 더 보기" or "아래로 밀면\n더 볼 수 있어요"
		figma.scrollCue.Visible = boardVisible and cueHeight >= 20 and stage.CanvasSize.Y.Offset > stage.AbsoluteSize.Y
		local discovered = state and state.discovered or {}
		figma.mark.Text = discovered.mark and "표시  찾음" or "표시 아직 못 찾음"
		figma.repair.Text = discovered.repair and "자국  찾음" or "자국 아직 못 찾음"
		if figma.markMissing then
			figma.markMissing.Visible, figma.markFound.Visible = not discovered.mark, discovered.mark == true
			figma.repairMissing.Visible, figma.repairFound.Visible = not discovered.repair, discovered.repair == true
		end
		local money = state and state.money
		local balance = type(money) == "number" and (tostring(money) .. "코인") or "잔액 확인 중"
		local count = displayConfirmed and state and state.displayed
		local display = type(count) == "number" and ("전시 " .. count) or "전시 확인 안 됨"
		figma.balance.Text = balance .. "\n" .. display
		local fontSize, bounds = 12, nil
		repeat
			bounds = TextService:GetTextSize(figma.balance.Text, fontSize, figma.balance.Font, Vector2.new(10000, 10000))
			if (bounds.X <= 133 and bounds.Y <= 36) or fontSize == 8 then break end
			fontSize -= 1
		until false
		figma.balance.TextSize = fontSize
		figma.balance.Size = UDim2.fromOffset(math.clamp(math.ceil(bounds.X) + 12, 65, 145), math.clamp(math.ceil(bounds.Y) + 8, 40, 44))
		local noticeActive = (feedback and feedback.Visible) or statusMessage ~= ""
		figma.balance.Visible = showFigma and not noticeActive and boardVisible
		if showFigma then
			help.Visible = helpReading or not boardVisible
			help.Position = UDim2.new(1, -14, 0, 12)
		else
			help.Position = UDim2.new(1, -14, 0, 12)
		end
		if not boardVisible and GuiService.SelectedObject == figma.storyButton and help.Visible and help.Active and help.Selectable then
			if keyboardEntry then keyboardEntry:transfer(figma.storyButton, help) end
			GuiService.SelectedObject = help
		end
	end
	if quotaBanner then
		quotaBanner.Visible = compactLeft ~= nil and stage.Visible and state and state.phase == "inspect" and not pending and not recovering and quotaBlocked() and true or false
		if quotaBanner.Visible then
			quotaBanner.Text = trial.sales == "unknown" and "판매 기록 미확인\n살펴보고 거절해요" or "판매 2회 끝\n살펴보고 거절해요"
		end
	end
	if customerBubble then
		customerBubble.Visible = compactLeft ~= nil and viewportMeasure.AbsoluteSize.Y <= 500 and state and state.phase == "inspect" and not pending and not recovering
			and not (quotaBanner and quotaBanner.Visible)
			and not (showFigma and ((feedback and feedback.Visible) or statusMessage ~= ""))
		if showFigma then
			customerBubble.Position = UDim2.new(0.5, 125, 0, 14)
			customerBubble.Size = UDim2.fromOffset(110, 30)
		else
			customerBubble.Position = UDim2.new(0.3, 0, 0, 0)
			customerBubble.Size = UDim2.fromOffset(124, 24)
		end
		local discovered = state and state.discovered
		customerBubble.Text = discovered and (discovered.mark or discovered.repair) and "공개 가격은\n가격·사연에서" or "이거 봐 주실래요?"
	end
	if compactLeft then
		local hintLeft = (showTradePrice or singleBalance) and 110 or compactLeft
		local actualWidth = (showTradePrice or singleBalance) and math.min(120, compactLeft - 118) or compactWidth
		if scrollHint.Size.X.Scale ~= 0 or scrollHint.Size.X.Offset ~= actualWidth then scrollHint.Size = UDim2.new(0, actualWidth, 0, scrollHint.Size.Y.Offset) end
		if scrollHint.Position.X.Scale ~= 0 or scrollHint.Position.X.Offset ~= hintLeft + actualWidth / 2 then scrollHint.Position = UDim2.new(0, hintLeft + actualWidth / 2, 0, 12) end
		if feedback then
			if feedback.Size.X.Scale ~= 0 or feedback.Size.X.Offset ~= compactWidth then feedback.Size = UDim2.new(0, compactWidth, 0, feedback.Size.Y.Offset) end
			feedback.Position = UDim2.new(0, compactLeft, 0, 12)
		end
	else
		if scrollHint.Size.X.Scale ~= 1 or scrollHint.Size.X.Offset ~= hintWidth then scrollHint.Size = UDim2.new(1, hintWidth, 0, scrollHint.Size.Y.Offset) end
		if scrollHint.Position.X.Scale ~= 0.5 or scrollHint.Position.X.Offset ~= hintCenter then scrollHint.Position = UDim2.new(0.5, hintCenter, 0, 12) end
		if feedback and feedback.Size and (feedback.Size.X.Scale ~= 1 or feedback.Size.X.Offset ~= hintWidth) then feedback.Size = UDim2.new(1, hintWidth, 0, feedback.Size.Y.Offset) end
		if feedback then feedback.Position = UDim2.new(0, 110, 0, 12) end
	end
	local compactGreeting = state and state.phase == "inspect" and statusMessage == "" and not pending and not recovering
	local maxHintWidth = compactGreeting and 360 or 10000
	if scrollHintLimit.MaxSize.X ~= maxHintWidth then scrollHintLimit.MaxSize = Vector2.new(maxHintWidth, 10000) end
	local fallbackQuota = quotaBanner and not compactLeft and stage.Visible and state and state.phase == "inspect" and not pending and not recovering and quotaBlocked()
	local noticeText = pending and (tradePending and "거래 처리 중" or "처리하고 있어요. 잠시 기다려 주세요.")
		or (statusMessage ~= "" and statusMessage or (fallbackQuota and (trial.sales == "unknown" and "판매 기록 미확인 · 살펴보고 거절해요" or "판매 2회 끝 · 살펴보고 거절해요") or (singleBalance and balanceText or (showTradePrice and ("희망 " .. tostring(Rules.priceInfo(state).expected)) or (state and state.phase == "inspect"
			and (compactLeft and "화면 옆을 밀어 더 봐요" or "이거 봐 주실래요?") or "옆 여백을 밀어 더 봐요")))))
	local lastInput = UserInputService:GetLastInputType()
	local gamepad = isGamepadInput(lastInput)
	local touchInput = tostring(lastInput):match("Touch$") ~= nil
	local selected = GuiService.SelectedObject
	local ownSelection = selected and (selected == close or selected == help or (figma and selected == figma.storyButton) or selected == helpPanel or selected == recoveryNotice
		or selected == stage or selected == preview or selected:IsDescendantOf(stage))
	keyboardGuide.Visible = stage.Visible and state ~= nil and not touchInput and not pending and not recovering
		and GuiService.GuiNavigationEnabled and selected == preview and preview ~= nil
	keyboardGuide.Text = rotationMode and rotationMode:isActive() and (gamepad and "A/B: 끝내기" or "IJKL · Esc")
		or (gamepad and "A: 돌리기" or "Enter: 돌리기")
	if scrollHintText.Text ~= noticeText then
		scrollHintText.Text = noticeText
		scrollHint.CanvasPosition = Vector2.zero
	end
	scrollHint.Visible = stage.Visible and not recovering and not (feedback and feedback.Visible)
		and (pending or statusMessage ~= "" or fallbackQuota or singleBalance or showTradePrice or (state and state.phase == "inspect" and not compactLeft)
			or (not showFigma and (not compactLeft or (state and state.phase == "inspect")) and stage.CanvasSize.Y.Offset > stage.AbsoluteSize.Y))
	if figma and figma.updateTradePriceMask then figma.updateTradePriceMask(showTradePrice and scrollHint.Visible) end
	if resizeFeedback then resizeFeedback() end
	if figma and figma.refreshToolHint then figma.refreshToolHint() end
end
local purse = textLabel(stage, "Money", "")
purse.AnchorPoint = Vector2.new(1, 0)
purse.Position = UDim2.new(1, -14, 0, 12)
purse.Size = UDim2.fromOffset(150, 42)
purse.TextSize = 14
purse.BackgroundTransparency = 0
purse.BackgroundColor3 = palette.cream
rounded(purse)
local decline = makeButton(stage, "Decline", "안 살래요", function() end)
decline.Position = UDim2.new(0, 14, 0, 60)
decline.Size = UDim2.fromOffset(88, 44)
figma.decline = decline
decline.SelectionGained:Connect(function()
	if decline.Parent ~= helpPanel then return end
	local top = decline.AbsolutePosition.Y - helpPanel.AbsolutePosition.Y + helpPanel.CanvasPosition.Y
	local bottom = top + decline.AbsoluteSize.Y
	local scroll = helpPanel.CanvasPosition.Y
	if top < scroll then scroll = top elseif bottom > scroll + helpPanel.AbsoluteSize.Y then scroll = bottom - helpPanel.AbsoluteSize.Y end
	helpPanel.CanvasPosition = Vector2.new(helpPanel.CanvasPosition.X, math.clamp(scroll, 0, math.max(0, helpPanel.CanvasSize.Y.Offset - helpPanel.AbsoluteSize.Y)))
end)
local speech = textLabel(stage, "Message", "")
speech.AnchorPoint = Vector2.new(0.5, 0)
speech.Position = UDim2.new(0.5, 0, 0, 10)
speech.Size = UDim2.new(0.42, 0, 0, 46)
speech.BackgroundTransparency = 0
speech.BackgroundColor3 = palette.cream
rounded(speech)
speech.TextSize = 16
-- Use one fixed balance in normal and measured fallback trade states.
-- A resize outside that layout or priority notice restores the original labels;
-- the underlying amount remains server-owned state.
do
	local syncing = false
	figma.syncTradeBalance = function(single)
		if syncing or not state or (state.phase ~= "negotiate" and state.phase ~= "counter") or type(state.money) ~= "number" then return end
		syncing = true
		local body, summary = speech.Text, purse.Text
		if single then
			body = string.gsub(body, " · 잔액 %d+코인", "", 1)
			summary = string.gsub(summary, "^내 돈 %d+  ·  ", "", 1)
		else
			body = string.gsub(body, "(희망 %d+)\n", "%1 · 잔액 " .. tostring(state.money) .. "코인\n", 1)
			if not string.match(summary, "^내 돈 ") and summary ~= "" then summary = "내 돈 " .. tostring(state.money) .. "  ·  " .. summary end
		end
		if speech.Text ~= body then speech.Text = body end
		if purse.Text ~= summary then purse.Text = summary end
		syncing = false
	end
end
-- Keep the source message intact for recovery and accessibility. When the
-- fixed header replaces the clipped price, cover only the price and separator.
do
	local mask = Instance.new("Frame")
	mask.Name = "TradePriceMask"
	mask.BackgroundColor3 = palette.cream
	mask.BorderSizePixel = 0
	mask.Active, mask.Selectable, mask.Visible = false, false, false
	mask.ZIndex, mask.Parent = speech.ZIndex + 1, speech
	local maskRequested = false
	figma.updateTradePriceMask = function(show)
		maskRequested = not not show
		local firstLine = string.match(speech.Text, "^[^\n]*") or ""
		local prefix = string.match(firstLine, "^희망 %d+ · ") or string.match(firstLine, "^희망 %d+$")
		local width, height = speech.AbsoluteSize.X, speech.AbsoluteSize.Y
		if not show or not prefix or width < 1 or height < 1 then mask.Visible = false return end
		local bounds = Vector2.new(10000, 10000)
		local firstSize = TextService:GetTextSize(firstLine, speech.TextSize, speech.Font, bounds)
		local prefixSize = TextService:GetTextSize(prefix, speech.TextSize, speech.Font, bounds)
		local textHeight = speech.TextBounds.Y
		if textHeight <= 0 then textHeight = TextService:GetTextSize(speech.Text, speech.TextSize, speech.Font, Vector2.new(width, 10000)).Y end
		local x, y, w, h = Layout.tradePriceMask(width, height, textHeight, prefixSize.Y, firstSize.X, prefixSize.X)
		mask.Position, mask.Size, mask.Visible = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), true
	end
	for _, property in {"TextBounds", "AbsoluteSize"} do
		speech:GetPropertyChangedSignal(property):Connect(function() figma.updateTradePriceMask(maskRequested) end)
	end
end
recoveryNotice.Activated:Connect(function()
	if recovering and stage.Visible then
		local trade = state and (state.phase == "negotiate" or state.phase == "counter")
		if ((figma and figma.mode) or trade) and helpReading then if dismissHelp then dismissHelp() end return end
		if dismissHelp then dismissHelp() end
		speech.Text = recoveryDetail
		if (figma and figma.mode) or trade then
			helpPanelText.Text = "아래로 밀어 더 보기\n" .. recoveryDetail
			helpPanel.CanvasPosition = Vector2.zero
			helpReading, helpPanel.Visible = true, true
			if GuiService.SelectedObject == recoveryNotice and helpPanel.Selectable then
				if keyboardEntry then keyboardEntry:transfer(recoveryNotice, helpPanel) end
				GuiService.SelectedObject = helpPanel
			end
			if reflow then reflow() end
			if updateHeaderNotice then updateHeaderNotice() end
		elseif focusMessage then focusMessage() else stage.CanvasPosition = Vector2.zero end
	end
end)
local helpText
dismissHelp = function(refocusSelection)
	if not helpReading then return end
	local focusTicket = refocusSelection and captureHelpFocus and captureHelpFocus() or nil
	helpReading = false
	if resizeHelpPanel then resizeHelpPanel() end
	local panelSelection = GuiService.SelectedObject
	local panelOwnedSelection = panelSelection == helpPanel or (panelSelection and panelSelection.IsDescendantOf and panelSelection:IsDescendantOf(helpPanel))
	if panelOwnedSelection then
		local target = stage.Visible and not (figma and figma.mode) and help.Visible and help.Selectable and help
			or (stage.Visible and close.Visible and close.Selectable and close or nil)
		if target and keyboardEntry then keyboardEntry:transfer(panelSelection, target) end
		GuiService.SelectedObject = target
	end
	helpPanel.Visible = false
	if figma and figma.setAnswerNavigation then figma.setAnswerNavigation() end
	help.Text = "가격·사연·후속 부탁"
	local face = help:FindFirstChild("CompactFace")
	if face then
		face.Text = ""
		local icon = face.FindFirstChild and face:FindFirstChild("NativeIcon")
		local closeIcon = face.FindFirstChild and face:FindFirstChild("CloseIcon")
		if icon then icon.Visible, icon.Position = true, UDim2.new(0.5, -9, 0.5, -9) end
		if closeIcon then closeIcon.Visible = false end
	end
	if reflow then reflow() end
	if updateHeaderNotice then updateHeaderNotice() end
	if queueHelpFocus then queueHelpFocus(focusTicket, false) end
end
showHelp = function()
	if not stage.Visible or not state or pending or recovering then return end
	if state.phase ~= "inspect" and not (customerStory and (state.phase == "negotiate" or state.phase == "counter")) then return end
	if helpReading then dismissHelp(true) return end
	local focusTicket = captureHelpFocus and captureHelpFocus() or nil
	if rotationMode then rotationMode:exit() end
	if stopDrag then stopDrag() end
	local prices = Rules.priceInfo(state)
	helpReading = true
	helpText = "표시 공개 " .. figma.priceView.effect(prices.mark) .. " · 자국 공개 " .. figma.priceView.effect(prices.repair) .. "\n다시 눌러 공개를 취소해요.\n연결이 끊기면 진행을 확인해요."
		.. (customerStory and figma.storyId~=((state.itemId or "")..":followup") and ("\n\n손님: " .. customerStory.text) or "")
	if state.phase ~= "inspect" then
        if figma.storyId==((state.itemId or "")..":followup") then helpText="손님: 발급된 후속 부탁의 결과를 확인해 주세요."
        else helpText = "손님: " .. customerStory.text end
    end
	if state.phase=="inspect" then
        if figma.storyId==((state.itemId or "")..":followup") then
            local storyText=state.itemId=="pocketWatch" and "이 시계의 별 표시와 필요하면 수선을 확인해 주세요." or "수선 자국의 줄 수를 확인하고 공개 여부를 골라 주세요."
            helpText ..= "\n\n손님: "..storyText.."\n발급 사연: 후속 부탁. 아래에서 열어요."
        elseif figma.storyId==((state.itemId or "")..":first") then helpText ..= "\n\n발급 사연: 첫 감정."
        else helpText ..= "\n\n사연 발급 기록 확인 안 됨." end
    end
	helpPanelText.Text = helpText
	if resizeHelpPanel then resizeHelpPanel() end
	if not (figma and figma.mode) then helpPanel.CanvasPosition = Vector2.zero end
	helpPanel.Visible = true
	if figma and figma.setAnswerNavigation then figma.setAnswerNavigation() end
	if figma and figma.storyButton and GuiService.SelectedObject == figma.storyButton then
		if keyboardEntry then keyboardEntry:transfer(figma.storyButton, helpPanel) end
		GuiService.SelectedObject = helpPanel
	end
	help.Text = state.phase == "inspect" and "도움말 닫기" or "손님 이야기 닫기"
	local face = help:FindFirstChild("CompactFace")
	if face then
		face.Text = "닫기"
		local icon = face.FindFirstChild and face:FindFirstChild("NativeIcon")
		local closeIcon = face.FindFirstChild and face:FindFirstChild("CloseIcon")
		if icon then icon.Visible = false end
		if closeIcon then closeIcon.Visible = true end
	end
	if reflow then reflow() end
	if updateHeaderNotice then updateHeaderNotice() end
	if queueHelpFocus then queueHelpFocus(focusTicket, true) end
end

preview = Instance.new("ViewportFrame")
preview.Name = "ItemPreview"
preview.AnchorPoint = Vector2.new(0.5, 0.5)
preview.Position = UDim2.fromScale(0.5, 0.49)
preview.Size = UDim2.fromScale(0.55, 0.52)
preview.BackgroundTransparency = 1
preview.Ambient = Color3.fromRGB(220, 203, 180)
preview.LightColor = Color3.fromRGB(255, 225, 180)
preview.Active = true
preview.Parent = stage
figma.previewWorld = Instance.new("WorldModel")
figma.previewWorld.Name = "AppraisalWorld"
figma.previewWorld.Parent = preview
local model = Instance.new("Model")
model.Parent = figma.previewWorld
local musicModel, musicRepairMarks, watchModel, watchRepairMarks
local visualMarks = {music = {}, watch = {}}
do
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
part("Lid", Vector3.new(4.2, 1.0, 0.25), Vector3.new(0, 1.26, -1.15), Color3.fromRGB(130, 80, 47))
local function ornament(name, size, pos, color, material)
	local node = part(name, size, pos, color)
	node.CanCollide, node.CanTouch, node.CanQuery = false, false, true
	node.Material = material or Enum.Material.Metal
	return node
end
-- Native details sit inside the existing silhouette and leave clue marks clear.
local teal, brass = Color3.fromRGB(35, 83, 77), Color3.fromRGB(207, 164, 88)
local latch = part("Latch", Vector3.new(0.5, 0.55, 0.15), Vector3.new(0, 0.45, 1.34), brass)
latch.Material = Enum.Material.Metal
for _, side in {-1, 1} do
	ornament("EnamelPanel" .. side, Vector3.new(1.5, 0.82, 0.025), Vector3.new(side * 1.02, -0.03, 1.305), teal, Enum.Material.SmoothPlastic)
	ornament("PanelTop" .. side, Vector3.new(1.45, 0.045, 0.025), Vector3.new(side * 1.02, 0.36, 1.325), brass)
	ornament("PanelBottom" .. side, Vector3.new(1.45, 0.045, 0.025), Vector3.new(side * 1.02, -0.42, 1.325), brass)
end
ornament("LidTrim", Vector3.new(3.8, 0.055, 0.035), Vector3.new(0, 1.68, -1.005), brass)
ornament("LidEnamel", Vector3.new(3.55, 0.68, 0.035), Vector3.new(0, 1.26, -1.005), teal, Enum.Material.SmoothPlastic)
ornament("MusicBed", Vector3.new(3.6, 0.06, 2.2), Vector3.new(0, 0.79, 0), brass)
local cylinder = ornament("MusicCylinder", Vector3.new(1.65, 0.25, 0.25), Vector3.new(-0.55, 0.95, -0.45), Color3.fromRGB(216, 180, 105))
cylinder.Shape = Enum.PartType.Cylinder
ornament("MusicComb", Vector3.new(1.55, 0.06, 0.17), Vector3.new(-0.55, 0.88, -0.82), Color3.fromRGB(108, 78, 46))
for index = 1, 8 do
	ornament("MusicTooth" .. index, Vector3.new(0.035, 0.04, 0.2), Vector3.new(-1.15 + (index - 1) * 0.17, 0.94, -0.68), brass)
end
local turntable = ornament("MusicTurntable", Vector3.new(0.06, 0.84, 0.84), Vector3.new(1.1, 0.85, -0.44), Color3.fromRGB(100, 75, 44))
turntable.Shape, turntable.Orientation = Enum.PartType.Cylinder, Vector3.new(0, 0, 90)
ornament("MusicFigureStand", Vector3.new(0.1, 0.27, 0.1), Vector3.new(1.1, 1.015, -0.44), brass)
local figure = ornament("MusicFigure", Vector3.new(0.2, 0.2, 0.2), Vector3.new(1.1, 1.25, -0.44), Color3.fromRGB(243, 215, 157), Enum.Material.SmoothPlastic)
figure.Shape = Enum.PartType.Ball
figma.musicMarkTarget = part("MarkTarget", Vector3.new(0.25, 0.12, 0.25), Vector3.new(0, 0.88, 0.42), Color3.fromRGB(56, 123, 113))
figma.musicMarkTarget.Shape = Enum.PartType.Ball
figma.musicMarkTarget.Material = Enum.Material.SmoothPlastic
figma.musicMarkTarget.CanCollide = false
for index = 1, 3 do
	-- Dark, separated shapes rest above the light mechanism and remain visible
	-- when viewed from the appraisal camera or while the item is rotated.
	local mark = part("Mark" .. index, Vector3.new(0.36, 0.1, 0.36), Vector3.new((index - 2) * 0.65, 0.9, 0.42), Color3.fromRGB(45, 35, 25))
	mark.Material = Enum.Material.SmoothPlastic
	if index ~= 2 then mark.Shape = Enum.PartType.Ball else mark.Orientation = Vector3.new(0, 45, 0) end
	mark.Transparency = 1
	mark.CanCollide, mark.CanQuery = false, false
	table.insert(visualMarks.music, mark)
end
local repairMarks = {}
for index = 1, 3 do
	local mark = part("RepairMark" .. index, Vector3.new(0.09, 0.48, 0.04), Vector3.new(0.7 + index * 0.18, -0.1, 1.32), Color3.fromRGB(126, 218, 214))
	mark.Material = Enum.Material.Neon
	mark.Transparency = 1
	mark.CanCollide, mark.CanQuery = false, false
	table.insert(repairMarks, mark)
end
-- A selectable region for the repair question; it is not the answer itself.
figma.musicRepairTarget = part("RepairTarget", Vector3.new(0.2, 0.2, 0.12), Vector3.new(1.03, -0.1, 1.45), Color3.fromRGB(56, 123, 113))
figma.musicRepairTarget.Shape = Enum.PartType.Ball
figma.musicRepairTarget.Material = Enum.Material.SmoothPlastic
figma.musicRepairTarget.CanCollide = false
musicModel, musicRepairMarks = model, repairMarks
watchModel = Instance.new("Model")
watchModel.Name = "PocketWatchPreview"
model = watchModel
local watchBody = part("RoundWatch", Vector3.new(0.5, 3.2, 3.2), Vector3.zero, Color3.fromRGB(175, 132, 67))
watchBody.Shape = Enum.PartType.Cylinder
watchBody.Orientation = Vector3.new(0, 90, 0)
watchBody.Material = Enum.Material.Metal
local face = part("WatchFace", Vector3.new(0.08, 2.8, 2.8), Vector3.new(0, 0, 0.3), Color3.fromRGB(250, 235, 202))
face.Shape = Enum.PartType.Cylinder
face.Orientation = Vector3.new(0, 90, 0)
face.Material = Enum.Material.SmoothPlastic
-- Small hour indices and hands stay away from the star and repair lines.
for index = 0, 11 do
	local angle = index * math.pi / 6
	local x, y = 1.13 * math.sin(angle), 1.13 * math.cos(angle)
	if not (x > 0.4 and y < 0 and y > -0.9) then
		local tick = ornament("HourIndex" .. index, Vector3.new(0.075, 0.14, 0.035), Vector3.new(x, y, 0.35), Color3.fromRGB(131, 94, 50))
		tick.Orientation = Vector3.new(0, 0, -math.deg(angle))
	end
end
ornament("WatchHandShort", Vector3.new(0.36, 0.045, 0.035), Vector3.new(-0.18, -0.55, 0.35), Color3.fromRGB(96, 65, 38))
ornament("WatchHandLong", Vector3.new(0.045, 0.52, 0.035), Vector3.new(0, -0.8, 0.35), Color3.fromRGB(96, 65, 38))
figma.watchMarkTarget = part("MarkTarget", Vector3.new(0.22, 0.22, 0.12), Vector3.new(0, 0.45, 0.40), Color3.fromRGB(56, 123, 113))
figma.watchMarkTarget.Shape = Enum.PartType.Ball
figma.watchMarkTarget.Material = Enum.Material.SmoothPlastic
figma.watchMarkTarget.CanCollide = false
for index = 1, 5 do
	local a = math.pi / 2 + (index - 1) * 2 * math.pi / 5
	local b = math.pi / 2 + ((index + 1) % 5) * 2 * math.pi / 5
	local x1, y1 = 0.48 * math.cos(a), 0.45 + 0.48 * math.sin(a)
	local x2, y2 = 0.48 * math.cos(b), 0.45 + 0.48 * math.sin(b)
	local dx, dy = x2 - x1, y2 - y1
	local star = part("Star" .. index, Vector3.new(math.sqrt(dx * dx + dy * dy), 0.09, 0.06), Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, 0.38), Color3.fromRGB(80, 48, 28))
	star.Orientation = Vector3.new(0, 0, math.deg(math.atan2(dy, dx)))
	star.Transparency = 1
	star.CanCollide, star.CanQuery = false, false
	table.insert(visualMarks.watch, star)
end
local crown = part("Crown", Vector3.new(0.5, 0.35, 0.4), Vector3.new(0, 1.7, 0), Color3.fromRGB(175, 132, 67))
crown.Material = Enum.Material.Metal
watchRepairMarks = {}
for index = 1, 3 do
	local mark = part("RepairMark" .. index, Vector3.new(0.08, 0.45, 0.06), Vector3.new(0.45 + index * 0.17, -0.5, 0.38), Color3.fromRGB(70, 70, 70))
	mark.Transparency = 1
	mark.CanCollide, mark.CanQuery = false, false
	table.insert(watchRepairMarks, mark)
end
figma.watchRepairTarget = part("RepairTarget", Vector3.new(0.2, 0.2, 0.12), Vector3.new(0.80, -0.5, 0.48), Color3.fromRGB(56, 123, 113))
figma.watchRepairTarget.Shape = Enum.PartType.Ball
figma.watchRepairTarget.Material = Enum.Material.SmoothPlastic
figma.watchRepairTarget.CanCollide = false
model = musicModel
end
local function isWatch(s)
	return s and s.itemId == "pocketWatch"
end
-- Both the counter replacement and visibility changes are local to this player.
local counterWatch = watchModel:Clone()
counterWatch:FindFirstChild("MarkTarget"):Destroy()
counterWatch:FindFirstChild("RepairTarget"):Destroy()
counterWatch.Name = "PersonalPocketWatch"
counterWatch:PivotTo(CFrame.new(0, 4.25, -9))
-- A local, noninteractive trade view is independent of the rotated appraisal model.
do
	figma.tradePreview = Instance.new("ViewportFrame")
	figma.tradePreview.Name = "TradeItemPreview"
	figma.tradePreview.AnchorPoint = Vector2.new(0.5, 0.5)
	figma.tradePreview.BackgroundTransparency = 1
	figma.tradePreview.Active = false
	figma.tradePreview.Selectable = false
	figma.tradePreview.Visible = false
	figma.tradePreview.ZIndex = 2
	figma.tradePreview.Parent = gui
	figma.tradeCamera = Instance.new("Camera")
	figma.tradeCamera.FieldOfView = 48
	figma.tradeCamera.Parent = figma.tradePreview
	figma.tradePreview.CurrentCamera = figma.tradeCamera
	figma.tradeMusic = musicModel:Clone()
	figma.tradeWatch = watchModel:Clone()
	figma.tradeMusic:FindFirstChild("MarkTarget"):Destroy()
	figma.tradeWatch:FindFirstChild("MarkTarget"):Destroy()
	figma.tradeMusic:FindFirstChild("RepairTarget"):Destroy()
	figma.tradeWatch:FindFirstChild("RepairTarget"):Destroy()
	figma.canTradePreview = function()
		local size = viewportMeasure and viewportMeasure.AbsoluteSize
		return size and size.X >= 565 and size.Y >= 260 or false
	end
	figma.updateTradePreview = function()
		local phase = state and state.phase
		local visible = stage.Visible and figma.canTradePreview() and (phase == "negotiate" or phase == "counter")
		figma.tradePreview.Visible = not not visible
		figma.tradeMusic.Parent = visible and not isWatch(state) and figma.tradePreview or nil
		figma.tradeWatch.Parent = visible and isWatch(state) and figma.tradePreview or nil
		if visible then
			local selected = isWatch(state) and figma.tradeWatch or figma.tradeMusic
			local discovered = state.discovered or {}
			for index = 1, isWatch(state) and 5 or 3 do
				local mark = selected:FindFirstChild((isWatch(state) and "Star" or "Mark") .. index, true)
				if mark then mark.Transparency = discovered.mark and 0 or 1 end
			end
			for index = 1, 3 do
				local mark = selected:FindFirstChild("RepairMark" .. index, true)
				if mark then mark.Transparency = discovered.repair and 0 or 1 end
			end
			local box = selected:GetBoundingBox()
			figma.tradeCamera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 4.5, 7).Unit * 6.3, box.Position)
		end
	end
end
local requestDisplayRefresh
local counterMusicBox, counterAdded, counterRemoving
local counterOriginal = {}
local counterHidden, counterDisposed = false, false
local function restoreCounterPart(node)
	local original = counterOriginal[node]
	if original == nil then return end
	counterOriginal[node] = nil
	pcall(function() node.LocalTransparencyModifier = original end)
end
local function hideCounterPart(node)
	if node:IsA("BasePart") and counterOriginal[node] == nil then
		counterOriginal[node] = node.LocalTransparencyModifier
		node.LocalTransparencyModifier = 1
	end
end
local function releaseCounter()
	if counterAdded then counterAdded:Disconnect() counterAdded = nil end
	if counterRemoving then counterRemoving:Disconnect() counterRemoving = nil end
	for node in pairs(counterOriginal) do restoreCounterPart(node) end
	counterMusicBox = nil
end
local function refreshCounter()
	if counterDisposed then return end
	local current = workspace:FindFirstChild("MusicBox")
	if current ~= counterMusicBox then
		releaseCounter()
		counterMusicBox = current
		if requestDisplayRefresh then requestDisplayRefresh() end
		if current then
			counterAdded = current.DescendantAdded:Connect(function(node)
				if counterMusicBox == current and counterHidden and node:IsDescendantOf(current) then hideCounterPart(node) end
				if counterMusicBox == current and requestDisplayRefresh then requestDisplayRefresh() end
			end)
			counterRemoving = current.DescendantRemoving:Connect(function(node)
				task.defer(function()
					if counterMusicBox and counterHidden and node:IsDescendantOf(counterMusicBox) then return end
					restoreCounterPart(node)
					if counterMusicBox == current and requestDisplayRefresh then requestDisplayRefresh() end
				end)
			end)
		end
	end
	if counterHidden and counterMusicBox then
		for _, node in counterMusicBox:GetDescendants() do hideCounterPart(node) end
	else
		for node in pairs(counterOriginal) do restoreCounterPart(node) end
	end
end
local function updateCounter(watch, hideForPreview, finished)
	if counterDisposed then return end
	counterHidden = not not (watch or hideForPreview or finished)
	refreshCounter()
	counterWatch.Parent = watch and not hideForPreview and not finished and workspace or nil
end
local counterChildAdded = workspace.ChildAdded:Connect(function(node)
	if node.Name == "MusicBox" then refreshCounter() end
end)
local counterChildRemoved = workspace.ChildRemoved:Connect(function(node)
	if node == counterMusicBox then refreshCounter() end
end)
local counterGuiDestroying, counterScriptDestroying, counterGuiAncestry, counterScriptAncestry
local function disposeCounter()
	if counterDisposed then return end
	counterDisposed = true
	counterChildAdded:Disconnect()
	counterChildRemoved:Disconnect()
	if counterGuiDestroying then counterGuiDestroying:Disconnect() end
	if counterScriptDestroying then counterScriptDestroying:Disconnect() end
	if counterGuiAncestry then counterGuiAncestry:Disconnect() end
	if counterScriptAncestry then counterScriptAncestry:Disconnect() end
	releaseCounter()
	counterWatch:Destroy()
end
counterGuiDestroying = gui.Destroying:Connect(disposeCounter)
counterScriptDestroying = script.Destroying:Connect(disposeCounter)
counterGuiAncestry = gui.AncestryChanged:Connect(function()
	if gui.Parent == nil then disposeCounter() end
end)
counterScriptAncestry = script.AncestryChanged:Connect(function()
	if script.Parent == nil then disposeCounter() end
end)
local previewCamera = Instance.new("Camera")
previewCamera.Name = "AppraisalCamera"
previewCamera.FieldOfView = 50
previewCamera.CFrame = CFrame.lookAt(Vector3.new(0, 4.5, 7), Vector3.zero)
previewCamera.Parent = preview
preview.CurrentCamera = previewCamera
local previewDirection = Vector3.new(0, 4.5, 7).Unit
local previewMinimumDistance = 0
local function fitPreviewCamera()
	local size = preview.AbsoluteSize
	-- Bounds include clearance for every rotation of the current model.
	local radius = state and isWatch(state) and 2.5 or 3.3
	local distance = CameraFit.distance(size.X, size.Y, previewCamera.FieldOfView, radius, previewMinimumDistance)
	local target = Vector3.zero
	if model and model.GetDescendants and size.X > 0 and size.Y > 0 then
		local corners = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				for _, point in CameraFit.partPoints(part, Vector3.new, Enum.PartType.Cylinder) do table.insert(corners, point) end
			end
		end
		if #corners > 0 then
			-- Each item has a taller upper half; center that actual silhouette
			-- within the fixed preview without moving the customer's screen area.
			target = Vector3.new(0, state and isWatch(state) and 0.35 or 0.18, 0)
			for index, point in corners do corners[index] = point - target end
			local axes = CFrame.lookAt(previewDirection, Vector3.zero)
			distance = CameraFit.pointsDistance(size.X, size.Y, previewCamera.FieldOfView, corners, previewDirection, axes.RightVector, axes.UpVector, previewMinimumDistance, state and isWatch(state) and 1.08 or 1.06)
		end
	end
	previewCamera.CFrame = CFrame.lookAt(target + previewDirection * distance, target)
end
preview:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPreviewCamera)
fitPreviewCamera()
local drag = PreviewDrag.new()
local dragInput, previousScrollingEnabled
stopDrag = function()
	drag:cancel()
	dragInput = nil
	if previousScrollingEnabled ~= nil then
		stage.ScrollingEnabled = previousScrollingEnabled
		previousScrollingEnabled = nil
	end
end
local function insidePreview(position)
	local topLeft, size = preview.AbsolutePosition, preview.AbsoluteSize
	local clipTop, clipSize = stage.AbsolutePosition, stage.AbsoluteSize
	return position.X >= topLeft.X and position.X < topLeft.X + size.X
		and position.Y >= topLeft.Y and position.Y < topLeft.Y + size.Y
		and position.X >= clipTop.X and position.X < clipTop.X + clipSize.X
		and position.Y >= clipTop.Y and position.Y < clipTop.Y + clipSize.Y
end
preview.InputBegan:Connect(function(input)
	if pending or recovering or not stage.Visible or not preview.Visible then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	if not insidePreview(input.Position) or not drag:begin(input, input.Position.X, input.Position.Y) then return end
	dragInput = input
	previousScrollingEnabled = stage.ScrollingEnabled
	stage.ScrollingEnabled = false
end)
UserInputService.InputChanged:Connect(function(input)
	if not dragInput then return end
	local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
	if input ~= dragInput and not (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
	if pending or recovering or not stage.Visible or not preview.Visible or input.UserInputState == Enum.UserInputState.Cancel then
		stopDrag()
		return
	end
	local dx, dy = drag:move(dragInput, input.Position.X, input.Position.Y)
	if dx == nil then stopDrag() return end
	local pivot = model:GetPivot()
	local rotation = CFrame.fromAxisAngle(previewCamera.CFrame.UpVector, math.rad(dx * 0.5))
		* CFrame.fromAxisAngle(previewCamera.CFrame.RightVector, math.rad(dy * 0.5))
	model:PivotTo(CFrame.new(pivot.Position) * rotation * (pivot - pivot.Position))
	fitPreviewCamera()
end)
UserInputService.InputEnded:Connect(function(input)
	if input ~= dragInput then return end
	local p = input.Position
	local tapped = not drag.moved and (p.X - drag.startX)^2 + (p.Y - drag.startY)^2 <= 8^2
		and input.UserInputState ~= Enum.UserInputState.Cancel and insidePreview(p)
	stopDrag()
	if tapped and figma then
		if figma.openMarkFromPreview then figma.openMarkFromPreview(p) end
		if figma.openRepairFromPreview then figma.openRepairFromPreview(p) end
	end
end)
UserInputService.WindowFocusReleased:Connect(stopDrag)

local rotationEntryName, rotationMoveName, rotationExitName = "CurioPreviewEnter", "CurioPreviewMove", "CurioPreviewExit"
local rotationPriority = Enum.ContextActionPriority.High.Value
local windowFocused, windowFocusRevision = true, 0
local function resultFor(handled)
    return handled and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
end
rotationMode = RotationMode.new({
    eligible = function()
        return windowFocused and stage.Visible and preview.Visible and preview.Selectable and state and state.phase == "inspect"
            and not pending and not recovering and GuiService.SelectedObject == preview and GuiService.GuiNavigationEnabled
            and not GuiService.MenuIsOpen and UserInputService:GetFocusedTextBox() == nil and not keyboardModifierDown()
    end,
    bindEntry = function(callback)
        ContextActionService:BindActionAtPriority(rotationEntryName, function(_, inputState)
            return resultFor(callback(inputState == Enum.UserInputState.Begin))
        end, false, rotationPriority, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
    end,
    unbindEntry = function() ContextActionService:UnbindAction(rotationEntryName) end,
    bindMovement = function(move, leave)
        ContextActionService:BindActionAtPriority(rotationMoveName, function(_, inputState, input)
            return resultFor(move(inputState == Enum.UserInputState.Begin, input.KeyCode))
        end, false, rotationPriority, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
            Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight,
            Enum.KeyCode.I, Enum.KeyCode.J, Enum.KeyCode.K, Enum.KeyCode.L)
        ContextActionService:BindActionAtPriority(rotationExitName, function(_, inputState, input)
            local began = inputState == Enum.UserInputState.Begin
            if began and rotationMode:isActive() then rotationBackHandled[input.KeyCode] = true end
            local handled = leave(began)
            if not handled then rotationBackHandled[input.KeyCode] = nil end
            return resultFor(handled)
        end, false, rotationPriority, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB)
    end,
    unbindMovement = function()
        ContextActionService:UnbindAction(rotationMoveName)
        ContextActionService:UnbindAction(rotationExitName)
    end,
    rotate = function(key)
        local dx, dy = 0, 0
        if key == Enum.KeyCode.Up or key == Enum.KeyCode.DPadUp or key == Enum.KeyCode.I then dy = -30
        elseif key == Enum.KeyCode.Down or key == Enum.KeyCode.DPadDown or key == Enum.KeyCode.K then dy = 30
        elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.J then dx = -30
        elseif key == Enum.KeyCode.Right or key == Enum.KeyCode.DPadRight or key == Enum.KeyCode.L then dx = 30 end
        local pivot = model:GetPivot()
        local rotation = CFrame.fromAxisAngle(previewCamera.CFrame.UpVector, math.rad(dx * 0.5))
            * CFrame.fromAxisAngle(previewCamera.CFrame.RightVector, math.rad(dy * 0.5))
        model:PivotTo(CFrame.new(pivot.Position) * rotation * (pivot - pivot.Position))
        fitPreviewCamera()
    end,
    changed = function() if updateHeaderNotice then updateHeaderNotice() end end,
})
preview.SelectionGained:Connect(function(direction)
    keyboardEntry:selectionGained(preview, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None)
    rotationMode:focus()
    if preview.Parent ~= gui then
        local top = preview.AbsolutePosition.Y - stage.AbsolutePosition.Y + stage.CanvasPosition.Y
        local bottom = top + preview.AbsoluteSize.Y
        local offset = stage.CanvasPosition.Y
        if top < offset then offset = top elseif bottom > offset + stage.AbsoluteSize.Y then offset = bottom - stage.AbsoluteSize.Y end
        stage.CanvasPosition = Vector2.new(0, math.clamp(offset, 0, math.max(0, stage.CanvasSize.Y.Offset - stage.AbsoluteSize.Y)))
    end
    if recordSelectionScroll then recordSelectionScroll(preview) end
    if updateHeaderNotice then updateHeaderNotice() end
end)
preview.SelectionLost:Connect(function() rotationMode:blur() if updateHeaderNotice then updateHeaderNotice() end end)
UserInputService.WindowFocusReleased:Connect(function() windowFocused = false windowFocusRevision += 1 rotationMode:blur() end)
UserInputService.WindowFocused:Connect(function()
    windowFocused = true
    if GuiService.SelectedObject == preview then rotationMode:focus() end
end)
UserInputService.TextBoxFocused:Connect(function() rotationMode:exit() end)
UserInputService.LastInputTypeChanged:Connect(function() rotationMode:exit() if updateHeaderNotice then updateHeaderNotice() end end)
GuiService.MenuOpened:Connect(function() rotationMode:exit() end)
gui.Destroying:Connect(function() rotationMode:blur() end)
script.Destroying:Connect(function() rotationMode:blur() end)

local tip = textLabel(stage, "Tip", "상하좌우로 밀어서 돌려봐요")
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Position = UDim2.new(0.5, 0, 0.76, 0)
tip.Size = UDim2.new(0.55, 0, 0, 26)
tip.TextColor3 = palette.ink
tip.BackgroundColor3 = palette.cream
tip.BackgroundTransparency = 0
rounded(tip)
tip.ZIndex = 3
figma.answerPanel = Instance.new("Frame")
figma.answerPanel.Name = "ClueAnswerPanel"
figma.answerPanel.BackgroundColor3 = Color3.fromRGB(247, 233, 206)
figma.answerPanel.BorderSizePixel = 0
figma.answerPanel.Visible = false
figma.answerPanel.ZIndex = 1
figma.answerPanel.Parent = stage
rounded(figma.answerPanel, 10)
figma.price = makeButton(stage, "FigmaPrice", "가격 정하기", function() invoke("negotiate") end)
figma.price.Visible = false
figma.price.ZIndex = 4
compactVisual(figma.price, "가격", true)
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.AnchorPoint = Vector2.new(0.5, 1)
actions.Position = UDim2.new(0.5, 0, 1, -12)
actions.Size = UDim2.new(0.96, 0, 0, 72)
actions.BackgroundTransparency = 1
actions.ZIndex = 1
actions.Parent = stage
figma.setAnswerNavigation = function()
	local selected = GuiService.SelectedObject
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") and node:GetAttribute("AnswerClue") then
			node.Selectable = not helpReading and node.Active and not node:GetAttribute("Unavailable")
			if helpReading and selected == node then
				if keyboardEntry then keyboardEntry:transfer(node, helpPanel) end
				GuiService.SelectedObject = helpPanel
			end
		end
	end
end
local actionLimit = Instance.new("UISizeConstraint")
actionLimit.MaxSize = Vector2.new(820, 10000)
actionLimit.Parent = actions
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = actions
figma.inspectTool = makeButton(actions, "InspectTool", "물건 살펴보기", function()
	local hint = "물건을 밀어 돌려봐요."
	figma.hintNumber = (figma.hintNumber or 0) + 1
	local ticket, view = figma.hintNumber, viewEpoch
	statusMessage = hint
	if updateHeaderNotice then updateHeaderNotice() end
	task.delay(5, function()
		if figma.hintNumber == ticket and viewEpoch == view and statusMessage == hint and not pending and not recovering then
			statusMessage = ""
			if updateHeaderNotice then updateHeaderNotice() end
		end
	end)
end)
figma.inspectTool.Visible = false
compactVisual(figma.inspectTool, "물건\n보기", false)

local controls, cameraState, cameraTween, inspectPrompt
local avatarTransparency = {}
local characterDescendantConnection
local playerListWasEnabled
local feedbackNumber = 0
local feedbackPersistent = false
local focusContent, focusInitial, focusPreview
local deferredResize
local setInteractive
local arrival = Arrival.new({
	workspace = workspace, TweenService = TweenService, TweenInfo = TweenInfo,
	Vector3 = Vector3, Instance = Instance, task = task,
	changed = function() if setInteractive then setInteractive() end end,
})
gui.Destroying:Connect(function() arrival:destroy() end)
script.Destroying:Connect(function() arrival:destroy() end)
local function hideAvatarPart(item)
	if item:IsA("BasePart") and avatarTransparency[item] == nil then
		avatarTransparency[item] = item.LocalTransparencyModifier
		item.LocalTransparencyModifier = 1
	end
end
local function watchCharacter(character)
	if characterDescendantConnection then characterDescendantConnection:Disconnect() end
	characterDescendantConnection = character.DescendantAdded:Connect(hideAvatarPart)
	for _, item in character:GetDescendants() do hideAvatarPart(item) end
end
local hasSpawnedCharacter = player.Character ~= nil
player.CharacterAdded:Connect(function(character)
	local respawn = hasSpawnedCharacter
	hasSpawnedCharacter = true
	if respawn and arrival:isActive() then arrival:finish() end
	if stage.Visible then watchCharacter(character) end
end)
local function setOpen(open)
	local wasOpen = stage.Visible
	if not open then figma.confirmClose = false end
	if open and arrival:isActive() then arrival:finish(false) end
	if not open and keyboardEntry then keyboardEntry:cancel() end
	if not open and dismissHelp then dismissHelp() end
	if not open and rotationMode then rotationMode:blur() end
	stopDrag()
	viewEpoch += 1
	local thisView = viewEpoch
	initialScrollRevision = nil
	viewScrollRevision = nil
	deferredResize = nil
	stage.Visible = open
	if syncFeedbackVisibility then syncFeedbackVisibility() end
	if not open and GuiService.SelectedObject and (GuiService.SelectedObject == close or GuiService.SelectedObject == help or (figma and GuiService.SelectedObject == figma.storyButton) or GuiService.SelectedObject == recoveryNotice or GuiService.SelectedObject == preview or GuiService.SelectedObject == helpPanel or GuiService.SelectedObject:IsDescendantOf(helpPanel) or GuiService.SelectedObject:IsDescendantOf(stage)) then
		GuiService.SelectedObject = nil
	end
	updateCounter(isWatch(state), open and state and (state.phase == "inspect" or (figma and figma.canTradePreview and figma.canTradePreview() and (state.phase == "negotiate" or state.phase == "counter"))), state and state.phase == "closed")
	if figma and figma.updateTradePreview then figma.updateTradePreview() end
	if open then
		stage.CanvasPosition = Vector2.zero
		if helpPanel then helpPanel.CanvasPosition = Vector2.zero end
	end
	if open then
		task.defer(function()
			if stage.Visible and viewEpoch == thisView and stage.CanvasPosition.Y == 0 and focusInitial then
				focusInitial()
				initialScrollRevision = scrollRevision
				viewScrollRevision = scrollRevision
			end
		end)
	end
	close.Visible = open
	updateHeaderNotice()
	if inspectPrompt then inspectPrompt.Enabled = not open and not pending and not recovering and not arrival:isActive() end
	start.Visible = not open
	intro.Visible = not open
	if open then
		local ok, enabled = pcall(function() return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) end)
		if ok then playerListWasEnabled = enabled pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end) end
		if player.Character then watchCharacter(player.Character) end
	else
		if characterDescendantConnection then
			characterDescendantConnection:Disconnect()
			characterDescendantConnection = nil
		end
		for item, transparency in avatarTransparency do
			if item.Parent then item.LocalTransparencyModifier = transparency end
		end
		table.clear(avatarTransparency)
		if playerListWasEnabled ~= nil then
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, playerListWasEnabled) end)
			playerListWasEnabled = nil
		end
	end
	local camera = workspace.CurrentCamera
	if cameraTween and not (open and wasOpen) then cameraTween:Cancel() cameraTween = nil end
	-- A pre-existing Scriptable camera may belong to another system. Do not
	-- snapshot it as our return state or take over its viewpoint.
	if open and camera and not wasOpen and camera.CameraType ~= Enum.CameraType.Scriptable then
		cameraState = { camera = camera, cameraType = camera.CameraType, subject = camera.CameraSubject, cframe = camera.CFrame, character = player.Character }
		camera.CameraType = Enum.CameraType.Scriptable
		cameraTween = TweenService:Create(camera, TweenInfo.new(0.45), { CFrame = CFrame.lookAt(Vector3.new(0, 7.5, -12), Vector3.new(0, 1.3, -5)) })
		cameraTween:Play()
	elseif not open and camera and cameraState and camera == cameraState.camera and camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = cameraState.cameraType
		local subject = cameraState.subject
		if player.Character and player.Character ~= cameraState.character then
			local character = player.Character
			subject = character:FindFirstChildOfClass("Humanoid")
			if not subject then
				task.spawn(function()
					local humanoid = character:WaitForChild("Humanoid", 10)
					if humanoid and humanoid:IsA("Humanoid") and player.Character == character and not stage.Visible and workspace.CurrentCamera == camera then
						camera.CameraSubject = humanoid
					end
				end)
			end
		end
		camera.CameraSubject = subject
		camera.CFrame = cameraState.cframe
		cameraState = nil
	elseif not open then
		cameraState = nil
	end
	if controls then if open then controls:Disable() else controls:Enable() end end
	if setInteractive then setInteractive() end
end
local function enterAppraisal()
	if pending or recovering or stage.Visible or not state then return end
	if arrival:isActive() then arrival:finish() return end
	if state.phase == "waiting" then invoke("start") else setOpen(true) end
end
start.Activated:Connect(enterAppraisal)
close.Activated:Connect(function() if stage.Visible then setOpen(false) end end)
task.spawn(function()
	local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
	local ok, result = pcall(require, module)
	if ok then controls = result:GetControls() if stage.Visible then controls:Disable() end end
end)
local promptBinding = PromptBinding.new({
	workspace = workspace, task = task, triggered = enterAppraisal,
	changed = function(prompt)
		inspectPrompt = prompt
		if prompt then prompt.Enabled = not stage.Visible and not pending and not recovering and not arrival:isActive() end
	end,
})
gui.Destroying:Connect(function() promptBinding:destroy() end)
script.Destroying:Connect(function() promptBinding:destroy() end)

viewportMeasure = Instance.new("Frame")
viewportMeasure.Name = "ViewportMeasure"
viewportMeasure.Size = UDim2.fromScale(1, 1)
viewportMeasure.BackgroundTransparency = 1
viewportMeasure.BorderSizePixel = 0
viewportMeasure.Active = false
viewportMeasure.Parent = gui
figma.layoutTradePreview = function()
	local size = viewportMeasure.AbsoluteSize
	local x, y, width, height = Layout.tradePreview(size.X, size.Y)
	figma.tradePreview.Position = UDim2.fromOffset(x, y)
	figma.tradePreview.Size = UDim2.fromOffset(width, height)
	if state then
		local trade = state.phase == "negotiate" or state.phase == "counter"
		updateCounter(isWatch(state), stage.Visible and (state.phase == "inspect" or (trade and figma.canTradePreview())), state.phase == "closed")
		figma.updateTradePreview()
	end
end
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutTradePreview)
figma.layoutTradePreview()
figma.layoutEntryNotice = function()
	local size = viewportMeasure.AbsoluteSize
	local left = size.X >= 320 and size.X <= 800 and size.Y <= 500 and size.X > size.Y
	start.AnchorPoint = Vector2.new(left and 0 or 1, 0)
	intro.AnchorPoint = Vector2.new(left and 0 or 1, 0)
	start.Position = UDim2.new(left and 0 or 1, left and 14 or -14, 0, 14)
	intro.Position = UDim2.new(left and 0 or 1, left and 14 or -14, 0, 70)
end
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryNotice)
figma.layoutEntryNotice()
-- A viewport resize can coincide with a platform camera update. Restore only
-- the camera this view owns; never claim a replacement or another camera mode.
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	local owner, epoch = cameraState, viewEpoch
	if not stage.Visible or not owner then return end
	task.defer(function()
		local camera = workspace.CurrentCamera
		if not stage.Visible or viewEpoch ~= epoch or cameraState ~= owner or camera ~= owner.camera
			or camera.CameraType ~= Enum.CameraType.Scriptable then return end
		if cameraTween then cameraTween:Cancel() cameraTween = nil end
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 7.5, -12), Vector3.new(0, 1.3, -5))
	end)
end)
feedback = Instance.new("ScrollingFrame")
feedback.Name = "DiscoveryFeedback"
feedback.Position = UDim2.fromOffset(110, 12)
feedback.Size = UDim2.new(1, -124, 0, 42)
feedback.BackgroundColor3 = palette.teal
feedback.BorderSizePixel = 0
feedback.ScrollBarThickness = 4
feedback.ScrollingDirection = Enum.ScrollingDirection.Y
feedback.CanvasSize = UDim2.fromOffset(0, 0)
feedback.Visible = false
feedback.ZIndex = 10
feedback.Parent = gui
rounded(feedback)
feedbackText = textLabel(feedback, "Text", "")
feedbackText.Position = UDim2.fromOffset(4, 6)
feedbackText.Size = UDim2.new(1, -12, 0, 0)
feedbackText.TextSize = 14
feedbackText.TextYAlignment = Enum.TextYAlignment.Top
feedbackText.ZIndex = 11
local noticeGuide = textLabel(gui, "NoticeScrollGuide", "")
noticeGuide.Position = UDim2.fromOffset(110, 56)
noticeGuide.Size = UDim2.new(1, -124, 0, 20)
noticeGuide.TextSize = 12
noticeGuide.BackgroundTransparency = 0
noticeGuide.BackgroundColor3 = palette.cream
noticeGuide.Visible = false
noticeGuide.ZIndex = 10
rounded(noticeGuide)
local found = textLabel(stage, "FoundClues", "")
found.AnchorPoint = Vector2.new(1, 0)
found.Position = UDim2.new(1, -14, 0, 60)
found.Size = UDim2.fromOffset(150, 50)
found.BackgroundTransparency = 0
found.BackgroundColor3 = palette.cream
found.Visible = false
rounded(found)
figma.detailsNodes = {purse, speech, decline, found, tip}
resizeFeedback = function()
	local height, contentHeight = 42, 42
	local keyboardHeight = 0
	local viewportHeight = viewportMeasure.AbsoluteSize.Y
	local compactLeft, compactWidth
	if compactClueHeader then compactLeft, compactWidth = compactClueHeader() end
	local guideScale, guideWidth = compactLeft and 0 or 1, compactWidth or -124
	local keyboardX = keyboardGuide.Size.X
	if not keyboardX or keyboardX.Scale ~= guideScale or keyboardX.Offset ~= guideWidth then
		keyboardGuide.Size = UDim2.new(guideScale, guideWidth, 0, keyboardGuide.Size.Y.Offset)
	end
	noticeGuide.Size = UDim2.new(guideScale, guideWidth, 0, 20)
	if keyboardGuide.Visible then
		local width = keyboardGuide.AbsoluteSize.X
		if width < 1 or viewportHeight < 1 then return end
		local measured = TextService:GetTextSize(keyboardGuide.Text, keyboardGuide.TextSize, keyboardGuide.Font, Vector2.new(math.max(1, width - 8), 10000)).Y
		keyboardHeight = math.max(24, math.ceil(measured) + 8)
		if keyboardGuide.Size.Y.Offset ~= keyboardHeight then keyboardGuide.Size = UDim2.new(guideScale, guideWidth, 0, keyboardHeight) end
	end
	local activeNotice = feedback.Visible and feedback or (scrollHint.Visible and scrollHint or nil)
	local activeText = feedback.Visible and feedbackText or scrollHintText
	if activeNotice then
		local width = activeNotice.AbsoluteSize.X
		if width < 1 or viewportHeight < 1 then return end
		local measured = TextService:GetTextSize(activeText.Text, activeText.TextSize, activeText.Font, Vector2.new(math.max(1, width - 12), 10000)).Y
		contentHeight = math.max(42, math.ceil(measured) + 12)
		height = math.min(contentHeight, math.max(42, viewportHeight - 136 - keyboardHeight))
		if compactLeft then height = math.min(height, 64) end
		activeText.Size = UDim2.new(1, -12, 0, math.ceil(measured))
		activeNotice.CanvasSize = UDim2.fromOffset(0, contentHeight)
		if feedback.Visible and contentHeight > height and not feedbackPersistent then
			feedbackPersistent = true
			feedbackNumber += 1
		end
	end
	local noticeOverflow = activeNotice ~= nil and contentHeight > height
	local stageOverflow = activeNotice ~= nil and stage.CanvasSize.Y.Offset > stage.AbsoluteSize.Y
	local statusGuide = scrollHint.Visible and (pending or statusMessage ~= "")
	noticeGuide.Text = compactLeft and (noticeOverflow and (stageOverflow and "안내·화면 밀어 보기" or "안내를 밀어 보기") or "화면 옆을 밀어 보기")
		or (noticeOverflow and (stageOverflow and "안내 안, 화면 옆 밀어 더 보기" or "안내 안을 밀어 더 보기") or "화면 옆을 밀어 더 보기")
	noticeGuide.Visible = noticeOverflow or (stageOverflow and (feedback.Visible or statusGuide or selectedClue ~= nil))
	noticeGuide.Position = UDim2.fromOffset(compactLeft or 110, 12 + height + 2)
	local headerHeight = activeNotice and math.max(Layout.headerHeight, height + (noticeGuide.Visible and 40 or 18)) or Layout.headerHeight
	if keyboardGuide.Visible then
		local keyboardTop = 12 + height + (noticeGuide.Visible and 22 or 2)
		keyboardGuide.Position = UDim2.fromOffset(compactLeft or 110, keyboardTop)
		headerHeight = math.max(headerHeight, keyboardTop + keyboardHeight + 4)
	end
	if activeNotice and activeNotice.Size.Y.Offset ~= height then activeNotice.Size = UDim2.new(activeNotice.Size.X.Scale or 1, activeNotice.Size.X.Offset, 0, height) end
	if stage.Position.Y.Offset ~= headerHeight then stage.Position = UDim2.fromOffset(0, headerHeight) end
	if stage.Size.Y.Offset ~= -headerHeight then stage.Size = UDim2.new(1, 0, 1, -headerHeight) end
	if helpPanel then
		helpPanel.Position = UDim2.fromOffset(12, headerHeight + 4)
		if selectedClue and viewportMeasure.AbsoluteSize.X >= Layout.landscapeMinWidth and viewportHeight <= 500 then
			helpPanel.Size = UDim2.new(0.2, 0, 0, math.max(44, viewportHeight - headerHeight - 84))
		else
			helpPanel.Size = UDim2.new(0.2, 0, 1, -headerHeight - 16)
		end
	end
end
feedback:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeFeedback)
scrollHint:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeFeedback)
keyboardGuide:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeFeedback)
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	-- The viewport can resize after the stage; refresh horizontal notice geometry too.
	updateHeaderNotice()
end)
-- Stack the status row, message and clue controls so 320px-wide screens do not overlap.
local positions, lastViewportHeight
local function clueInstruction(s, clue, height, compact)
	if compact then
		local question = clue == "mark" and (isWatch(s) and "시계 표시와 같은 모양을 골라요" or "뚜껑 표시와 같은 모양을 골라요") or "수선 자국은 몇 줄일까요?"
		return question .. "\n밀어 돌려봐요"
	end
	local clueTip = clue == "mark" and (isWatch(s) and "시계의 표시를 살펴보고 같은 모양을 골라 주세요" or "뚜껑의 표시와 같은 모양을 골라요") or "수선 자국은 몇 줄일까요?"
	return (isWatch(s) and "오래된 회중시계 · " or "") .. clueTip .. "\n상하좌우로 밀어서 돌려봐요" .. (height < 280 and "\n옆 여백을 밀어 보기를 봐요" or "")
end
local function actionsFitWidth(width, composition)
	local buttonWidth = composition and 96 or math.max(1, math.min(820, width * 0.44) * 0.31 - 14)
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") and node.Visible ~= false and node.Text ~= "" then
			local measured = TextService:GetTextSize(node.Text, node.TextSize, node.Font, Vector2.new(buttonWidth, 10000))
			if composition then
				if measured.Y + (node:GetAttribute("HasSymbols") and 12 or 0) > 44 then return false end
			elseif measured.Y + (node:GetAttribute("HasSymbols") and 28 or 12) > 66 then return false end
		end
	end
	return true
end
local function measuredAnswerHeight(available, minimum, inset)
	available = math.max(1, available)
	local rowHeight = minimum
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") and node.Visible ~= false and node.Text ~= "" then
			local measured = TextService:GetTextSize(node.Text, node.TextSize, node.Font, Vector2.new(available, 10000))
			local reserved = node:GetAttribute("HasSymbols") and 28 or 12
			rowHeight = math.max(rowHeight, math.ceil(measured.Y) + reserved + 2 * inset)
		end
	end
	return rowHeight
end
if figma then
figma.reflow = function(width, height, purseHeight, speechWidth, speechHeight)
	if not figma or not figma.layout or not viewportMeasure or not stage.Visible or not state or state.phase ~= "inspect" then return false end
	local safe = viewportMeasure.AbsoluteSize
	local originY = stage.AbsolutePosition.Y - viewportMeasure.AbsolutePosition.Y
	local question = selectedClue == "mark" and "어떤 표시일까요?" or "자국은 몇 줄일까요?"
	local questionHeight = math.ceil(TextService:GetTextSize(question, 14, tip.Font, Vector2.new(99, 10000)).Y)
	local measured = {}
	local hasReconfirm = false
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") and node.Name == "ReconfirmRequest" and node.Visible ~= false then hasReconfirm = true end
		if node:IsA("TextButton") and node:GetAttribute("AnswerClue") then
			local textHeight = TextService:GetTextSize(node.Text, node.TextSize, node.Font, Vector2.new(89, 10000)).Y
			table.insert(measured, {order = node.LayoutOrder, height = math.ceil(textHeight) + (node:GetAttribute("HasSymbols") and 28 or 12)})
		end
	end
	table.sort(measured, function(a, b) return a.order < b.order end)
	local answerHeights = {44, 44, 44}
	if selectedClue then
		if #measured ~= 3 then
			if figma.mode then figma.layoutPending = true return true end
			return false
		end
		for index, entry in measured do answerHeights[index] = entry.height end
	end
	local plan = figma.layout.plan(safe.X, safe.Y, {questionHeight = questionHeight, answerHeights = answerHeights})
	if not plan then return false end
	local narrowed = width < safe.X
	if narrowed and not figma.layout.narrow(plan, width, selectedClue ~= nil) then return false end
	-- Header notices and keyboard guidance may make the stage start lower than
	-- the reference screen; never place an input above the stage's clip edge.
	local toolShift = math.max(0, originY - plan.tools[1].y, narrowed and 0 or (112 - plan.tools[1].y))
	for _, tool in plan.tools do tool.y += toolShift end
	plan.answerPanel.y += math.max(0, originY - plan.answerPanel.y)
	plan.priceHit.y = math.max(plan.priceHit.y, originY)
	plan.itemReference.y = math.max(plan.itemReference.y, originY)
	plan.decorSide.y = math.max(plan.decorSide.y, originY)
	figma.mode = true
	figma.layoutPending = false
	if figma.decor then
		local visible = figma.layout.decorations(plan, selectedClue ~= nil)
		-- The information pane occupies the left edge; the header window stays
		-- above it, while the narrow side strip must leave the reading area.
		visible.side = visible.side and not helpReading and plan.decorSide.y + plan.decorSide.height <= safe.Y
		if quotaBanner and quotaBlocked() and not pending and not recovering then visible.window = false end
		for key, bounds in {window = plan.decorWindow, shelf = plan.decorShelf, lamp = plan.decorLamp, side = plan.decorSide} do
			figma.decor[key].Position = UDim2.fromOffset(bounds.x, bounds.y)
			figma.decor[key].Size = UDim2.fromOffset(bounds.width, bounds.height)
			figma.decor[key].Visible = visible[key]
		end
	end
	if layout.Parent then layout.Parent = nil end
	actions.ZIndex = 2
	figma.inspectTool.Visible = selectedClue == nil
	figma.answerPanel.Visible = selectedClue ~= nil
	figma.price.Visible = selectedClue ~= nil and not quotaBlocked()
	figma.price.AnchorPoint = Vector2.zero
	figma.price.Position = UDim2.fromOffset(plan.priceHit.x, plan.priceHit.y - originY)
	figma.price.Size = UDim2.fromOffset(plan.priceHit.width, plan.priceHit.height)
	local priceFace = figma.price:FindFirstChild("CompactFace")
	if priceFace then priceFace.Size = UDim2.fromOffset(plan.priceFace.width, plan.priceFace.height) end
	local panelTop = plan.answerPanel.y - originY
	figma.answerPanel.Position = UDim2.fromOffset(plan.answerPanel.x, panelTop)
	figma.answerPanel.Size = UDim2.fromOffset(plan.answerPanel.width, math.max(plan.answerPanel.height, plan.answerContentHeight))
	-- The world and item remain visible while the independent information pane scrolls.
	preview.Parent = gui
	preview.ZIndex = 2
	preview.AnchorPoint = Vector2.new(0.5, 0)
	preview.Position = UDim2.fromOffset(plan.itemReference.x + plan.itemReference.width / 2, plan.itemReference.y)
	preview.Size = UDim2.fromOffset(plan.itemReference.width, plan.itemReference.height)
	local previewTop = plan.itemReference.y - originY
	local previewBottom = previewTop + plan.itemReference.height
	local answerTop = panelTop + plan.answers[1].y
	local last = plan.answers[3]
	local answerBottom = panelTop + last.y + last.height
	figma.detailsTop = math.huge
	local directDecline = quotaBlocked() and not helpReading
	if figma.detailsNodes then
		for _, node in figma.detailsNodes do
			if node == decline and directDecline then node.Parent = stage else node.Parent = helpPanel end
		end
	end
	if directDecline then
		decline.Parent, decline.ZIndex, decline.AnchorPoint = stage, 4, Vector2.zero
		decline.Position = UDim2.fromOffset(plan.priceHit.x, plan.priceHit.y - originY)
		decline.Size = UDim2.fromOffset(plan.priceHit.width, plan.priceHit.height)
	end
	local controlsTop, detailsTipTop = 0, 0
	local tipHeight
	if selectedClue then
		tip.Parent = stage
		tip.Text = question
		tip.TextSize = 14
		tip.TextColor3 = palette.ink
		tip.BackgroundTransparency = 1
		tip.AnchorPoint = Vector2.zero
		tip.Position = UDim2.fromOffset(plan.answerPanel.x + plan.question.x, panelTop + plan.question.y)
		tipHeight = math.max(14, questionHeight)
		tip.Size = UDim2.fromOffset(plan.question.width, tipHeight)
	else
		tip.TextSize = 17
		tip.TextColor3 = palette.ink
		tip.BackgroundColor3 = palette.cream
		tip.BackgroundTransparency = 0
		tipHeight = 0
	end
	if figma.detailsNodes then resizeHelpPanel() end
	actions.AnchorPoint = Vector2.zero
	actions.Position = UDim2.fromOffset(0, 0)
	local lastTool = plan.tools[3]
	local reconfirmTarget = hasReconfirm and not selectedClue and {x=lastTool.x,y=lastTool.y+lastTool.height+7,width=44,height=44} or nil
	local canvasHeight = math.max(height, answerBottom + 12, previewBottom + 12, stage.CanvasPosition.Y + height, lastTool.y - originY + lastTool.height + 12,
		reconfirmTarget and reconfirmTarget.y - originY + reconfirmTarget.height + 12 or 0)
	actions.Size = UDim2.new(1, 0, 0, canvasHeight)
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") then
			local target
			if node.Name == "InspectTool" and not selectedClue then target = plan.tools[1]
			elseif node.Name == "MarkTool" and not selectedClue then target = plan.tools[2]
			elseif node.Name == "RepairTool" and not selectedClue then target = plan.tools[3]
			elseif node.Name == "ReconfirmRequest" and not selectedClue then target = reconfirmTarget
			elseif node.Name == "Negotiate" and not selectedClue then target = plan.priceHit
			elseif node:GetAttribute("AnswerClue") then
				local answer = plan.answers[node.LayoutOrder]
				if answer then target = {x = plan.answerPanel.x + answer.x, y = plan.answerPanel.y + answer.y, width = answer.width, height = answer.height} end
			end
			if target then
				node.ZIndex = 4
				node.AnchorPoint = Vector2.zero
				node.Position = UDim2.fromOffset(target.x, target.y - originY)
				node.Size = UDim2.fromOffset(target.width, target.height)
				local face = node:FindFirstChild("CompactFace")
				if face then
					face.ZIndex = node.ZIndex + 1
					if node:GetAttribute("AnswerClue") then
						face.AnchorPoint = Vector2.zero face.Position = UDim2.fromOffset(0, 0)
						face.Size = UDim2.new(1, 0, 1, 0)
					else
						face.AnchorPoint = Vector2.new(0.5, 0.5) face.Position = UDim2.fromScale(0.5, 0.5)
						face.Size = UDim2.fromOffset(node.Name == "Negotiate" and 86 or 40, node.Name == "Negotiate" and 36 or 40)
					end
				end
				if node:GetAttribute("HasSymbols") then
					for index = 1, 3 do
						local shape = node:FindFirstChild("Symbol" .. index)
						if shape then shape.Position = UDim2.new(0.5, (index - 2) * 25, 0, 15) shape.Size = UDim2.fromOffset(14, 14) shape.ZIndex = node.ZIndex + 2 end
					end
				end
			end
		end
	end
	positions = {previewFirst = not selectedClue, landscapeAnswers = selectedClue ~= nil,
		previewTop = previewTop, previewBottom = previewBottom, tipTop = selectedClue and panelTop + plan.question.y or detailsTipTop,
		actionsTop = selectedClue and answerTop or plan.tools[1].y - originY,
		actionsHeight = selectedClue and answerBottom - answerTop or 146, speechTop = 0,
		controlsTop = controlsTop, canvasHeight = canvasHeight}
	stage.CanvasSize = UDim2.fromOffset(0, canvasHeight)
	updateHeaderNotice()
	lastViewportHeight = height
	return true
end
end
reflow = function()
	local width, height = stage.AbsoluteSize.X, stage.AbsoluteSize.Y
	if width < 1 or height < 1 then return end
	local purseWidth = math.max(1, math.min(400, width - 130))
	local purseHeight = math.max(42, TextService:GetTextSize(purse.Text, purse.TextSize, purse.Font, Vector2.new(purseWidth - 12, 10000)).Y + 12)
	purse.Size = UDim2.fromOffset(purseWidth, purseHeight)
    local wideInspect = width >= 900 and height > 500 and state and state.phase == "inspect" and preview.Visible and not helpReading
    local speechWidth = math.max(1, wideInspect and math.min(320, width * 0.3) or math.min(500, width - 28))
    local speechCenter = wideInspect and width * 0.17 or width / 2
    if helpReading and state and (state.phase == "negotiate" or state.phase == "counter") then
        local panelWidth = helpPanel.AbsoluteSize.X
        local panelLeft = helpPanel.AbsolutePosition.X - stage.AbsolutePosition.X
        if panelWidth <= 0 then panelWidth, panelLeft = math.clamp(width * 0.2, 108, 160), 12 end
        local left = math.min(width - 14, panelLeft + panelWidth + 8)
        speechWidth = math.max(1, math.min(speechWidth, width - 14 - left))
        speechCenter = left + speechWidth / 2
    end
	local speechHeight = math.max(46, TextService:GetTextSize(speech.Text, speech.TextSize, speech.Font, Vector2.new(speechWidth - 12, 10000)).Y + 16)
	if figma and figma.reflow and figma.reflow(width, height, purseHeight, speechWidth, speechHeight) then
		if figma.syncExhibition then figma.syncExhibition() end
		return
	end
	if figma and figma.mode then
		figma.mode = false
		preview.Parent, preview.ZIndex = stage, 1
		if figma.detailsNodes then
			for _, node in figma.detailsNodes do node.Parent, node.ZIndex = stage, 1 end
			purse.AnchorPoint, speech.AnchorPoint, found.AnchorPoint = Vector2.new(1, 0), Vector2.new(0.5, 0), Vector2.new(1, 0)
			tip.ZIndex = 3
			resizeHelpPanel()
		end
		if GuiService.SelectedObject == figma.inspectTool then
			if keyboardEntry then keyboardEntry:transfer(figma.inspectTool, preview) end
			GuiService.SelectedObject = preview.Visible and preview.Selectable and preview or close
		end
		if GuiService.SelectedObject == figma.storyButton then
			if keyboardEntry then keyboardEntry:transfer(figma.storyButton, close) end
			GuiService.SelectedObject = close
		end
		if GuiService.SelectedObject == figma.price then
			if keyboardEntry then keyboardEntry:transfer(figma.price, close) end
			GuiService.SelectedObject = close
		end
		figma.inspectTool.Visible = false
		figma.answerPanel.Visible = false
		figma.price.Visible = false
		layout.Parent = actions
		actions.ZIndex = 1
		for _, node in actions:GetChildren() do
			if node:IsA("TextButton") then
				node.ZIndex = 1
				node.AnchorPoint = Vector2.zero
				local face = node:FindFirstChild("CompactFace")
				if face then face.ZIndex = node.ZIndex + 1 end
				if node:GetAttribute("HasSymbols") then
					for index = 1, 3 do
						local shape = node:FindFirstChild("Symbol" .. index)
						if shape then shape.ZIndex = node.ZIndex + 2 end
					end
				end
				if face and not node:GetAttribute("AnswerClue") then
					face.AnchorPoint = Vector2.new(0.5, 0.5)
					face.Position = UDim2.fromScale(0.5, 0.5)
					face.Size = UDim2.fromOffset(node:GetAttribute("PriceEffect") and 40 or 32, 32)
				end
			end
		end
		tip.TextSize = 17
		tip.TextColor3 = palette.ink
		tip.BackgroundColor3 = palette.cream
		tip.BackgroundTransparency = 0
	end
	local landscapeAnswers = Layout.useLandscapeAnswers(width, height, preview.Visible, selectedClue ~= nil, helpReading)
	if selectedClue then tip.Text = clueInstruction(state, selectedClue, height, landscapeAnswers) end
	local landscapeRow = landscapeAnswers and actionsFitWidth(width, true)
	local landscapeHeight = landscapeAnswers and not landscapeRow and measuredAnswerHeight(math.min(820, width * 0.76) - 12, 72, 3) or nil
	local sideBySide = landscapeAnswers or (Layout.useSideBySide(width, height, preview.Visible, selectedClue ~= nil) and actionsFitWidth(width))
	local previewX, previewWidth, actionsX, actionsWidth = Layout.columns(sideBySide)
	local compositionTipX, compositionTipWidth
	if landscapeAnswers then previewX, previewWidth, actionsX, actionsWidth, compositionTipX, compositionTipWidth = Layout.appraisalCompositionColumns() end
	local tipScale = compositionTipWidth or (sideBySide and actionsWidth or 0.9)
	local tipWidth = math.max(1, width * tipScale - 12)
	local tipHeight = math.max(40, math.ceil(TextService:GetTextSize(tip.Text, tip.TextSize, tip.Font, Vector2.new(tipWidth, 10000)).Y) + 8)
	local needsPriceGuidance = state and state.discovered and (state.discovered.mark or state.discovered.repair)
	positions = Layout.vertical(height, purseHeight, speechHeight, preview.Visible, decline.Visible or found.Visible, selectedClue ~= nil, tipHeight, sideBySide, width, needsPriceGuidance, helpReading, landscapeAnswers, landscapeRow, landscapeHeight)
	if positions.previewFirst then
		previewX, previewWidth = Layout.previewFirstColumns(positions.sideTools)
		if positions.sideTools then actionsX, actionsWidth = 0.88, 0.2 end
	end
	local tipX = compositionTipX or actionsX
	local helpVertical, helpRowHeight, panelRight = false, 44, nil
	if helpReading then
		local panelWidth = helpPanel.AbsoluteSize.X
		local panelLeft = helpPanel.AbsolutePosition.X - stage.AbsolutePosition.X
		if panelWidth <= 0 then panelWidth, panelLeft = math.clamp(width * 0.2, 108, 160), 12 end
		panelRight = panelLeft + panelWidth
		previewX, previewWidth = Layout.avoidHelpPanel(width, previewX, previewWidth, panelRight)
		actionsX, actionsWidth = Layout.avoidHelpPanel(width, actionsX, actionsWidth, panelRight)
		tipX, tipScale = Layout.avoidHelpPanel(width, tipX, tipScale, panelRight)
		tipWidth = math.max(1, width * tipScale - 12)
		tipHeight = math.max(40, math.ceil(TextService:GetTextSize(tip.Text, tip.TextSize, tip.Font, Vector2.new(tipWidth, 10000)).Y) + 8)
		positions = Layout.vertical(height, purseHeight, speechHeight, preview.Visible, decline.Visible or found.Visible, selectedClue ~= nil, tipHeight, sideBySide, width, needsPriceGuidance, helpReading, landscapeAnswers, landscapeRow, landscapeHeight)
		local count, hasSymbols = 0, false
		for _, node in actions:GetChildren() do
			if node:IsA("TextButton") and node.Visible ~= false then count += 1 hasSymbols = hasSymbols or node:GetAttribute("HasSymbols") == true end
		end
		local neededHeight
		helpVertical, neededHeight, helpRowHeight = Layout.helpActionStack(width, actionsWidth, positions.sideTools, count, hasSymbols)
		if selectedClue and count > 0 then
			local availableWidth = math.min(820, width * actionsWidth)
			if not helpVertical and measuredAnswerHeight(availableWidth * 0.31 - 14, 0, 0) > 72 then helpVertical = true end
			if helpVertical then
				helpRowHeight = measuredAnswerHeight(availableWidth - 8, helpRowHeight, 0)
				neededHeight = count * helpRowHeight + math.max(0, count - 1) * 8
			end
		end
		if helpVertical then Layout.expandHelpActions(positions, neededHeight) end
	end
	local visibleActionCount, hasReconfirm = 0, false
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") and node.Visible ~= false then
			visibleActionCount += 1
			if node.Name == "ReconfirmRequest" then hasReconfirm = true end
		end
	end
	local confirmVertical = hasReconfirm and not positions.sideTools and not helpVertical
		and width * actionsWidth / math.max(1, visibleActionCount) - 6 < 44
	if hasReconfirm and (positions.sideTools or confirmVertical) and not helpVertical then
		Layout.expandHelpActions(positions, visibleActionCount * 44 + math.max(0, visibleActionCount - 1) * 8)
	end
	local declineX, declineWidth, foundWidth, foundY, foundHeight = 14, 88, 150, positions.controlsTop, 50
	if panelRight then
		local clueBesideScene = selectedClue ~= nil and positions.previewFirst and width < 700 and height <= 260
		declineX, declineWidth, foundWidth, foundY, foundHeight = Layout.helpControls(width, panelRight, positions, found.Visible, clueBesideScene)
	end
	purse.Position = UDim2.new(1, -14, 0, positions.purseTop or 12)
	speech.Position = UDim2.new(0, speechCenter, 0, positions.speechTop)
	speech.Size = UDim2.fromOffset(speechWidth, speechHeight)
	decline.Position = UDim2.fromOffset(declineX, positions.controlsTop)
	decline.Size = UDim2.fromOffset(declineWidth, 44)
	found.AnchorPoint = Vector2.new(1, 0)
	found.Position = UDim2.new(1, -14, 0, foundY)
	found.Size = UDim2.fromOffset(foundWidth, foundHeight)
	-- Keep a usable preview even when the viewport is short; the rest scrolls.
	local previewTop, previewBottom = positions.previewTop, positions.previewBottom
	preview.AnchorPoint = Vector2.new(0.5, 0)
	preview.Position = UDim2.new(previewX, 0, 0, previewTop)
	preview.Size = UDim2.new(previewWidth, 0, 0, previewBottom - previewTop)
	tip.AnchorPoint = Vector2.new(0.5, 0)
	tip.Position = UDim2.new(tipX, 0, 0, positions.tipTop)
	tip.Size = UDim2.new(tipScale, 0, 0, tipHeight)
	actions.AnchorPoint = Vector2.new(0.5, 0)
	actions.Position = UDim2.new(actionsX, 0, 0, positions.actionsTop)
	actions.Size = UDim2.new(actionsWidth, 0, 0, positions.actionsHeight or 72)
	local verticalActions = positions.sideTools or helpVertical or confirmVertical or (positions.landscapeAnswers and not positions.landscapeRow)
	layout.FillDirection = verticalActions and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	for _, node in actions:GetChildren() do
		if node:IsA("TextButton") then
			node.Size = verticalActions and UDim2.new(1, 0, 0, helpVertical and helpRowHeight or positions.landscapeAnswers and positions.landscapeRowHeight or positions.sideTools and 44 or helpRowHeight)
				or (hasReconfirm and UDim2.new(1 / visibleActionCount, -8 * (visibleActionCount - 1) / visibleActionCount, 1, 0) or UDim2.new(0.31, -6, 1, 0))
			if node:GetAttribute("AnswerClue") then
				local face = node:FindFirstChild("CompactFace")
				if face then
					local compactFace = positions.landscapeAnswers and not verticalActions
					face.AnchorPoint = compactFace and Vector2.new(0.5, 0.5) or Vector2.zero
					if compactFace then
						face.Position = UDim2.fromScale(0.5, 0.5)
						face.Size = UDim2.fromOffset(math.min(104, math.max(44, math.min(820, width * actionsWidth) * 0.31 - 12)), 44)
					else
						face.Position = UDim2.fromOffset(0, 0)
						face.Size = UDim2.new(1, 0, 1, 0)
					end
					for shapeIndex = 1, 3 do
						local shape = node:FindFirstChild("Symbol" .. shapeIndex)
						if shape then
							shape.Position = UDim2.new(0.5, (shapeIndex - 2) * (compactFace and 14 or 25), 0, compactFace and 7 or 15)
							shape.Size = UDim2.fromOffset(compactFace and 8 or 14, compactFace and 8 or 14)
						end
					end
				end
			end
		end
	end
	local safe = viewportMeasure and viewportMeasure.AbsoluteSize
	if safe and state and (state.phase == "negotiate" or state.phase == "counter") and safe.X >= 565 and safe.Y >= 260 then
		local railWidth = math.clamp(math.floor(width * 0.30), 150, 190)
		local heightForSpeech = math.max(44, math.ceil(TextService:GetTextSize(speech.Text, speech.TextSize, speech.Font,
			Vector2.new(railWidth - 12, 10000)).Y) + 12)
		local railPurseHeight = math.max(42, math.ceil(TextService:GetTextSize(purse.Text, purse.TextSize, purse.Font,
			Vector2.new(railWidth - 12, 10000)).Y) + 12)
		local count = 0
		for _, node in actions:GetChildren() do if node:IsA("TextButton") and node.Visible ~= false then count += 1 end end
		local rail = Layout.tradeRail(width, height, heightForSpeech, count, helpReading, railPurseHeight)
		positions.speechTop, positions.actionsTop, positions.actionsHeight = rail.speechTop, rail.actionsTop, rail.actionsHeight
		positions.controlsTop, positions.purseTop, positions.canvasHeight = rail.declineTop, rail.purseTop, rail.canvasHeight
		speech.Position, speech.Size = UDim2.fromOffset(rail.left + rail.width / 2, rail.speechTop), UDim2.fromOffset(rail.width, heightForSpeech)
		purse.Position, purse.Size = UDim2.fromOffset(width - 14, rail.purseTop), UDim2.fromOffset(rail.width, railPurseHeight)
		decline.Position, decline.Size = UDim2.fromOffset(14, rail.declineTop), UDim2.fromOffset(88, 44)
		found.AnchorPoint = Vector2.new(0, 0)
		found.Position = UDim2.fromOffset(14, rail.declineTop + 52)
		found.Size = UDim2.fromOffset(math.min(150, math.max(88, rail.left - 30)), 50)
		positions.canvasHeight = math.max(positions.canvasHeight, rail.declineTop + 114)
		actions.Position, actions.Size = UDim2.fromOffset(rail.left + rail.width / 2, rail.actionsTop), UDim2.fromOffset(rail.width, rail.actionsHeight)
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.Padding = UDim.new(0, rail.actionGap)
		for _, node in actions:GetChildren() do if node:IsA("TextButton") then node.Size = UDim2.new(1, 0, 0, 44) end end
	end
	stage.CanvasSize = UDim2.fromOffset(0, positions.canvasHeight)
	updateHeaderNotice()
	if figma and figma.syncExhibition then figma.syncExhibition() end
	lastViewportHeight = height
end
focusInitial = function()
	reflow()
	if not positions then return end
	if selectedClue then
		focusContent()
	else
		stage.CanvasPosition = Vector2.new(0, Layout.initialOffset(positions, stage.AbsoluteSize.Y))
	end
	viewScrollRevision = scrollRevision
end
focusContent = function()
	if not positions then return end
	local offset = Layout.ensureActionsVisible(positions, stage.AbsoluteSize.Y, stage.CanvasPosition.Y, selectedClue ~= nil)
	stage.CanvasPosition = Vector2.new(0, offset)
	viewScrollRevision = scrollRevision
end
focusPreview = function()
	if not positions then return end
	if figma and figma.mode and preview.Parent == gui then return end
	local offset = Layout.ensurePreviewVisible(positions, stage.AbsoluteSize.Y, stage.CanvasPosition.Y)
	stage.CanvasPosition = Vector2.new(0, offset)
	viewScrollRevision = scrollRevision
end
focusMessage = function()
	if not positions then return end
	local offset = Layout.ensureMessageStartVisible(positions, stage.AbsoluteSize.Y, stage.CanvasPosition.Y)
	stage.CanvasPosition = Vector2.new(0, offset)
	viewScrollRevision = scrollRevision
end
stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	local resizeFocus = captureResizeFocus and captureResizeFocus() or nil
	sizeRevision = (sizeRevision or 0) + 1
	local oldScroll = stage.CanvasPosition.Y
	local selected = GuiService.SelectedObject
	local userScrolled = viewScrollRevision == nil or scrollRevision ~= viewScrollRevision
	local rowWasVisible = positions and lastViewportHeight
		and Layout.actionsIntersectViewport(positions, lastViewportHeight, oldScroll)
	reflow()
	if figma and figma.mode and figma.layoutPending then return end
	if stage.Visible and positions and (pending or recovering) then
		if not deferredResize and Layout.shouldRefocusOnResize(rowWasVisible, selectedClue ~= nil, userScrolled) then
			deferredResize = {revision = scrollRevision, view = viewEpoch}
		end
	elseif stage.Visible and positions and selected and selected == preview and preview.Parent ~= gui and not userScrolled then
		local offset = Layout.ensurePreviewVisible(positions, stage.AbsoluteSize.Y, stage.CanvasPosition.Y)
		stage.CanvasPosition = Vector2.new(0, offset)
		viewScrollRevision = scrollRevision
	elseif stage.Visible and positions and positions.previewFirst and not userScrolled and not selectedClue
		and (not selected or selected == close) then
		stage.CanvasPosition = Vector2.zero
		viewScrollRevision = scrollRevision
	elseif stage.Visible and positions and (not selected or selected == close or selected:IsDescendantOf(stage))
		and Layout.shouldRefocusOnResize(rowWasVisible, selectedClue ~= nil, userScrolled) then
		local offset = Layout.ensureActionsVisible(positions, stage.AbsoluteSize.Y, stage.CanvasPosition.Y, selectedClue ~= nil)
		stage.CanvasPosition = Vector2.new(0, offset)
		viewScrollRevision = scrollRevision
	elseif stage.Visible and positions and userScrolled and not (figma and figma.mode) then
		-- Compact details scroll independently, so speechTop no longer belongs to
		-- the stage and must not move the user's stage position on resize.
		local lineHeight = math.ceil(TextService:GetTextSize("가", speech.TextSize, speech.Font, Vector2.new(10000, 10000)).Y)
		local offset = Layout.revealClippedFirstLine(positions, stage.CanvasPosition.Y, lineHeight)
		if offset ~= stage.CanvasPosition.Y then stage.CanvasPosition = Vector2.new(0, offset) end
	end
	if refreshFocusAfterResize then refreshFocusAfterResize(resizeFocus) end
end)
stage:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
	scrollRevision += 1
	if updateHeaderNotice and (figma and figma.mode or state and (state.phase == "negotiate" or state.phase == "counter")) then updateHeaderNotice() end
end)
speech:GetPropertyChangedSignal("Text"):Connect(reflow)
purse:GetPropertyChangedSignal("Text"):Connect(reflow)
-- This folder and its contents are created by the local client only.
local displayFolder = Instance.new("Folder")
displayFolder.Name = "PersonalDisplay"
displayFolder.Parent = workspace
local displayAnchor = Instance.new("Part")
displayAnchor.Name = "DisplayLabelAnchor"
displayAnchor.Anchored = true
displayAnchor.CanCollide = false
displayAnchor.CanTouch = false
displayAnchor.CanQuery = false
displayAnchor.Transparency = 1
displayAnchor.Position = Vector3.new(-10, 1.6, 4.6)
displayAnchor.Parent = displayFolder
local displayBillboard = Instance.new("BillboardGui")
displayBillboard.Name = "DisplayCount"
displayBillboard.Size = UDim2.fromOffset(160, 36)
displayBillboard.AlwaysOnTop = false
displayBillboard.MaxDistance = 45
displayBillboard.Parent = displayAnchor
local displayLabel = textLabel(displayBillboard, "Count", "전시 기록 확인 안 됨")
displayLabel.Size = UDim2.fromScale(1, 1)
displayLabel.BackgroundTransparency = 0
displayLabel.BackgroundColor3 = palette.cream
displayLabel.TextSize = 14
displayLabel.TextScaled = true
displayLabel.TextWrapped = false
do
	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MinTextSize, sizeLimit.MaxTextSize = 10, 14
	sizeLimit.Parent = displayLabel
end
rounded(displayLabel)
local displayModel
-- A screen-space label avoids the avatar and shop geometry cutting off long
-- counts. The world model remains the representative example; the label is
-- shown only while its anchor is on screen, nearby and unobstructed by the shop.
do
	local badge = textLabel(gui, "DisplaySummary", "")
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = palette.cream
	badge.TextSize = 14
	badge.TextWrapped = false
	badge.Active = false
	badge.Selectable = false
	badge.Visible = false
	rounded(badge)
	local policy = require(ReplicatedStorage:WaitForChild("CurioDisplayBadge"))
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local elapsed = 0
	local connection
	local stageConnection = stage:GetPropertyChangedSignal("Visible"):Connect(function()
		if stage.Visible then badge.Visible = false end
	end)
	connection = game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		elapsed = 0
		local count = not pending and not recovering and displayConfirmed and state and state.displayed
		local camera = workspace.CurrentCamera
		local ready = type(count) == "number" and count > 0 and displayModel and displayModel.Parent == displayFolder
		if not ready or stage.Visible or not camera then badge.Visible = false return end
		local point, onScreen = camera:WorldToViewportPoint(displayAnchor.Position)
		local direction = displayAnchor.Position - camera.CFrame.Position
		local distance = direction.Magnitude
		rayParams.FilterDescendantsInstances = player.Character and {displayFolder, player.Character} or {displayFolder}
		local blocked = workspace:Raycast(camera.CFrame.Position, direction, rayParams) ~= nil
		local size = viewportMeasure.AbsoluteSize
		local text = "전시 수: " .. count .. " · 예시품"
		local measured = TextService:GetTextSize(text, badge.TextSize, badge.Font, Vector2.new(10000, 1000)).X
		local layout = policy.layout(size.X, size.Y, measured)
		badge.Text = text
		badge.Position = UDim2.fromOffset(layout.x, layout.y)
		badge.Size = UDim2.fromOffset(layout.width, layout.height)
		badge.Visible = layout.fits and policy.visible(onScreen and point.Z > 0, distance, blocked, size.X, size.Y)
	end)
	gui.Destroying:Connect(function() connection:Disconnect() stageConnection:Disconnect() end)
	script.Destroying:Connect(function() connection:Disconnect() stageConnection:Disconnect() end)
end
local function displayCount()
	if pending or recovering or not displayConfirmed or not state or type(state.displayed) ~= "number" then return nil end
	return state.displayed
end
local function updateDisplay()
	local count = displayCount()
	local countText = count and ("기록된 전시 수: " .. count) or "전시 기록 확인 안 됨"
	displayLabel.Text = count and count > 0 and ("전시 수: " .. count .. " · 예시품") or countText
	local labelWidth = 160
	if count and count > 0 then
		local textWidth = TextService:GetTextSize(displayLabel.Text, 14, displayLabel.Font, Vector2.new(10000, 1000)).X
		labelWidth = math.clamp(math.ceil(textWidth) + 12, 100, 160)
	end
	displayBillboard.Size = UDim2.fromOffset(labelWidth, count and count > 0 and 24 or 36)
	-- The world-space zero/unknown label can project behind trade controls.
	-- The on-screen status carries the count while the appraisal is open.
	-- Hide the projected label so it cannot overlap status controls.
	displayBillboard.Enabled = not stage.Visible and not (count and count > 0)
	if displayModel then displayModel.Parent = count and count > 0 and displayFolder or nil end
	if state then
		purse.Text = "내 돈 " .. state.money .. "  ·  " .. countText .. "  ·  감정 " .. math.max(0, 100 - (state.appraisalMistakes or 0) * 10) .. "점"
	end
end
local displayRefreshQueued = false
requestDisplayRefresh = function()
	if displayRefreshQueued or counterDisposed then return end
	displayRefreshQueued = true
	task.defer(function()
		displayRefreshQueued = false
		if counterDisposed then return end
		local original = workspace:FindFirstChild("MusicBox")
		local replacement = original and original:Clone()
		if replacement then
			replacement.Name = "RepresentativeMusicBox"
			for _, item in replacement:GetDescendants() do
				if item:IsA("BasePart") then
					item.Anchored = true
					item.LocalTransparencyModifier = 0
					item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
				elseif not (item:IsA("Model") or item:IsA("Folder") or item:IsA("DataModelMesh")
					or item:IsA("Decal") or item:IsA("SurfaceAppearance")) then
					item:Destroy()
				end
			end
			replacement:PivotTo(CFrame.new(-9, 3.6, 10.4) * CFrame.Angles(0, math.pi, 0))
			-- A local, noninteractive ledge joins the existing lower shelf and
			-- follows the representative model's confirmed-display visibility.
			local ledge = Instance.new("Part")
			ledge.Name = "RepresentativeLedge"
			ledge.Anchored = true
			ledge.CanCollide, ledge.CanTouch, ledge.CanQuery = false, false, false
			ledge.Size = Vector3.new(4.4, 0.4, 3)
			ledge.CFrame = CFrame.new(-9, 2.8, 10.4)
			ledge.Material, ledge.Color = Enum.Material.Wood, palette.wood
			ledge.Parent = replacement
		end
		if displayModel then displayModel:Destroy() end
		displayModel = replacement
		updateDisplay()
	end)
end
requestDisplayRefresh()

-- Review-only present-tense greeting; no new facts or story history are stored.
function figma.customerContext(snapshot, progress)
	if not snapshot or snapshot.phase ~= "waiting" or not progress or progress.status ~= "active" then return nil end
	local day = progress.day
	if day ~= 1 and day ~= 2 and day ~= 3 then return nil end
	if snapshot.itemId == "musicBox" then
		return ({"손님: 이 오르골을 살펴봐 주세요.", "손님: 오르골의 표시도 봐 주실래요?", "손님: 오르골에 손본 곳이 있는지 봐 주세요."})[day]
	elseif snapshot.itemId == "pocketWatch" then
		return ({"손님: 이 시계를 살펴봐 주세요.", "손님: 시계의 표시도 봐 주실래요?", "손님: 시계에 손본 곳이 있는지 봐 주세요."})[day]
	end
	return nil
end
setInteractive = function()
    if figma and figma.updateDelete then figma.updateDelete() end
	if (pending or recovering) and arrival:isActive() then arrival:finish(false) end
	updateDisplay()
	local enabled = not pending and not recovering
	local uncertainTrade = not enabled and state and (state.phase == "negotiate" or state.phase == "counter")
	start.Text = arrival:isActive() and "바로 도착" or "물건 살펴보기"
	intro.Text = pending and "처리하고 있어요. 잠시 기다려 주세요." or (recovering and recoveryDetail or (arrival:isActive() and "손님이 들어오고 있어요." or (state and state.phase == "waiting" and ((figma and figma.customerContext and figma.customerContext(state, trial)) or arrivalMessage) or "진행 중인 거래를 살펴보세요.")))
	if enabled and trial then intro.Text ..= "\n" .. trialText() end
	if not enabled then stopDrag() if rotationMode then rotationMode:blur() end end
	for _, node in gui:GetDescendants() do
		if node:IsA("TextButton") then
			local canUse = (enabled or node == close or (node == recoveryNotice and recovering)) and not node:GetAttribute("Unavailable")
			node.Active = canUse
			node.Selectable = canUse and not (helpReading and node:GetAttribute("AnswerClue"))
			node.AutoButtonColor = canUse
			local compact = node:GetAttribute("CompactVisual")
			node.BackgroundTransparency = compact and 1 or (canUse and 0 or 0.5)
			node.TextTransparency = compact and 1 or (canUse and 0 or 0.45)
			local face = compact and node:FindFirstChild("CompactFace")
			if face then face.TextTransparency, face.BackgroundTransparency = canUse and 0 or 0.45, canUse and 0 or 0.5 end
		end
	end
    if figma.followupEntry then
        local entry=figma.followupEntry
        local ready=figma.storyId==((state and state.itemId or "")..":followup") and enabled and helpReading and state and state.phase=="inspect" and true or false
        local changed=entry.Visible~=ready
        entry.Visible,entry.Active,entry.Selectable=ready,ready,ready
        if changed then resizeHelpPanel() end
    end
	preview.Active = enabled
	preview.Selectable = enabled and stage.Visible and state ~= nil and state.phase == "inspect"
	-- F6 enters at close; give keyboard navigation an explicit route to the
	-- selectable 3D preview without claiming focus from other interfaces.
	close.NextSelectionDown = preview.Selectable and preview or nil
	preview.NextSelectionUp = preview.Selectable and close or nil
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) and not selected.Selectable then
		if stage.Visible and keyboardEntry then keyboardEntry:transfer(selected, close) end
		GuiService.SelectedObject = stage.Visible and close or nil
	end
	-- Transfer selection before hiding the row so engine focus is not discarded.
	if speech then speech.Visible = not uncertainTrade end
	if purse then purse.Visible = not uncertainTrade end
	if actions then actions.Visible = not uncertainTrade end
	if inspectPrompt then inspectPrompt.Enabled = enabled and not stage.Visible and not arrival:isActive() end
	updateHeaderNotice()
	selected = GuiService.SelectedObject
	if selected and selected == help and not help.Visible then
		if stage.Visible and close.Visible and close.Active and close.Selectable then
			if keyboardEntry then keyboardEntry:transfer(selected, close) end
			GuiService.SelectedObject = close
		else
			GuiService.SelectedObject = nil
		end
		selected = GuiService.SelectedObject
	end
	if selected and selected == recoveryNotice and not recoveryNotice.Visible then
		if stage.Visible and close.Visible and close.Active and close.Selectable then
			if keyboardEntry then keyboardEntry:transfer(selected, close) end
			GuiService.SelectedObject = close
		else
			GuiService.SelectedObject = nil
		end
	end
end
local offer = 320
local watchReactionText = "★ 별 표시 발견!\n손님: 별 모양을 찾았네요!"
local feedbackRemaining, feedbackStarted, feedbackIsReaction
local function clearFeedback()
	feedbackNumber += 1
	feedbackRemaining, feedbackStarted, feedbackIsReaction = nil, nil, false
	feedbackPersistent = false
	feedback.Visible = false
	if figma and figma.answerStatus then
		if figma.mode and statusMessage == figma.answerStatus then statusMessage = "" end
		figma.answerStatus = nil
	end
	updateHeaderNotice()
end
syncFeedbackVisibility = function()
	if not feedbackRemaining then return end
	if not stage.Visible or pending or recovering then
		if feedbackStarted then
			if not feedbackPersistent then feedbackRemaining = math.max(0, feedbackRemaining - (os.clock() - feedbackStarted)) end
			feedbackStarted = nil
			feedbackNumber += 1
		end
		feedback.Visible = false
	elseif not feedbackStarted then
		feedbackStarted = os.clock()
		feedback.Visible = true
		feedbackNumber += 1
		local thisFeedback = feedbackNumber
		if not feedbackPersistent then
			task.delay(feedbackRemaining, function()
				if feedbackNumber == thisFeedback then clearFeedback() end
			end)
		end
	end
	updateHeaderNotice()
end
local render, restoredAction
local storySuffix, recoveryStory
local requestNumber = 0
local initializationFinished, waitingExpired = false, false
local recoveryNumber = 0
local recoveryScrollRevision, recoveryView, recoverySelectionRevision
local activeFocusWatch
local function stopWaiting(initial)
	customerStory, recoveryStory = nil, nil
	if activeFocusWatch then activeFocusWatch:Disconnect() activeFocusWatch = nil end
	clearFeedback()
	requestNumber += 1
	waitingExpired = true
	focusContextRevision = (focusContextRevision or 0) + 1
	pending, recovering = false, true
	if initial then
		recoveryDetail = "진행을 불러오는 데 시간이 오래 걸려요. 게임을 나갔다 다시 접속해 주세요."
	else
		recoveryDetail = "마지막 확인 상태예요. 방금 거래 결과는 알 수 없어요. 다시 접속해 확인해 주세요."
	end
	if not state then speech.Text = recoveryDetail end
	setInteractive()
end
task.delay(15, function()
	if not initializationFinished and not waitingExpired then stopWaiting(true) end
end)
local function startRecovery(requestScrollRevision, requestView)
	if not recovering and customerStory and type(customerStory.token) == "string" and state then
		recoveryStory = {story = customerStory, version = state.version}
	end
	customerStory = nil
	if dismissHelp then dismissHelp() end
	focusContextRevision = (focusContextRevision or 0) + 1
	if not recovering and state then retainedSpeech = speech.Text end
	if not recovering and state then recoveryScrollRevision, recoveryView = requestScrollRevision, requestView end
	if not recovering and initializationFinished then
		recoveryNumber += 1
		local thisRecovery = recoveryNumber
		task.delay(15, function()
			if recovering and not waitingExpired and recoveryNumber == thisRecovery then stopWaiting(false) end
		end)
	end
	recovering = true
end
-- Only a confirmed completed snapshot can describe what survives a restart.
function figma.completedSummary(snapshot, progress)
	if not snapshot or snapshot.phase ~= "closed" or not progress or progress.status ~= "complete" or type(snapshot.money) ~= "number" then return nil end
	local display = type(snapshot.displayed) == "number" and ("전시 " .. tostring(snapshot.displayed)) or "전시 확인 안 됨"
	local guests = type(progress.completedTotal) == "number" and ("완료 손님 " .. tostring(progress.completedTotal) .. "명") or "완료 손님 수 확인 안 됨"
	return "3일 끝 · " .. guests .. "\n다시 시작해도 유지\n잔액 " .. tostring(snapshot.money) .. "코인 · " .. display .. "\n보관 물건도 유지"
end
invoke = function(action, value, synchronized)
	if waitingExpired or pending or (recovering and action ~= "get") then return end
	figma.confirmClose = false
    if action ~= "deletePrepare" and action ~= "deleteList" then figma.deleteProposal=nil end
	if figma then figma.hintNumber = (figma.hintNumber or 0) + 1 end
	if not synchronized and dismissHelp then dismissHelp() end
	if not synchronized and (action == "get" or action == "decline" or action == "next") then customerStory = nil end
	if storySuffix and not synchronized then
		if string.sub(speech.Text, -#storySuffix) == storySuffix then
			speech.Text = string.sub(speech.Text, 1, #speech.Text - #storySuffix)
		end
		storySuffix = nil
	end
	if not synchronized and (not feedbackIsReaction or action == "get" or action == "next") then clearFeedback() end
	local priorReaction = feedbackIsReaction
	local initialRequest = action == "get" and state == nil
	local previousPhase = state and state.phase
	local previousItemId, previousDay = state and state.itemId, state and state.day
	local previousVersion = state and state.version
	local previousExpected = state and (previousPhase == "negotiate" or previousPhase == "counter") and Rules.priceInfo(state).expected
	local previousCounter = state and state.counter
	local previousMoney = state and state.money
	local previousObserved = state and state.observed
	local previousMark = state and state.disclosed and state.disclosed.mark
	local previousRepair = state and state.disclosed and state.disclosed.repair
	local requestScrollRevision, requestView = scrollRevision, viewEpoch
	local recoveryFocusUnchanged = not (action == "get" and recovering and recoverySelectionRevision ~= nil)
		or selectionRevision == recoverySelectionRevision
	local requestFocus, focusWatch, focusChanged, externalFocus
	if stage.Visible and state then
		local selected = GuiService.SelectedObject
		externalFocus = selected and gui and not selected:IsDescendantOf(gui)
		if selected and selected:IsDescendantOf(actions) and selected.Active and selected.Selectable then
			requestFocus = {name = selected.Name, clue = selected:GetAttribute("AnswerClue"), selectedClue = selectedClue}
		end
	end
	if action == "get" and recovering and recoveryScrollRevision ~= nil then
		requestScrollRevision, requestView = recoveryScrollRevision, recoveryView
	end
	focusContextRevision = (focusContextRevision or 0) + 1
	pending = true
	if feedbackIsReaction then syncFeedbackVisibility() end
	requestNumber += 1
	local thisRequest = requestNumber
	setInteractive()
	local requestSelectionRevision = selectionRevision
	local requestWindowFocusRevision = windowFocusRevision
	if requestFocus and GuiService.SelectedObject == close then
		focusWatch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function() focusChanged = true end)
		activeFocusWatch = focusWatch
	else
		requestFocus = nil
	end
	if not state then speech.Text = recovering and "연결을 확인하고 있어요." or "처리하고 있어요. 잠시 기다려 주세요." end
	task.delay(15, function()
		if pending and requestNumber == thisRequest then
			stopWaiting(not initializationFinished)
		end
	end)
	local success, result
    if synchronized then success,result=true,synchronized else success,result=pcall(function() return remote:InvokeServer(action,value,state and state.version) end) end
	if focusWatch then
		focusWatch:Disconnect()
		if activeFocusWatch == focusWatch then activeFocusWatch = nil end
	end
	if requestNumber ~= thisRequest then return end
	pending = false
	if not success or type(result) ~= "table" or (result.ok == true and type(result.state) ~= "table") then
		clearFeedback()
		if action == "get" then recoveryStory = nil end
		local enteringRecovery = not recovering
		startRecovery(requestScrollRevision, requestView)
        if action ~= "get" then
            -- The mutation may have committed: retain the last confirmed screen and stop.
            waitingExpired = true
            recoveryDetail = "마지막 확인 상태예요. 방금 거래 결과는 알 수 없어요. 다시 접속해 확인해 주세요."
        else
            recoveryDetail = "연결이 끊겼어요. 저장된 진행을 확인하고 있어요."
        end
		if not state then speech.Text = recoveryDetail end
		setInteractive()
		if enteringRecovery then recoverySelectionRevision = selectionRevision end
        if action == "get" then task.delay(2, function() invoke("get") end) end
		return
	end
	if not result.ok then clearFeedback() end
	if action == "get" and not result.ok then
		recoveryStory = nil
		local enteringRecovery = not recovering
		startRecovery(requestScrollRevision, requestView)
		recoveryDetail = result.message or "진행을 확인하지 못했어요. 다시 접속해 주세요."
		if not state then speech.Text = recoveryDetail end
		setInteractive()
		if enteringRecovery then recoverySelectionRevision = selectionRevision end
		if result.message == "잠시 후 다시 시도하세요." or result.message == "요청이 너무 많아요. 잠시 후 다시 시도하세요." then
			task.delay(3, function() invoke("get") end)
		else
			initializationFinished = true
		end
		return
	end
	if action == "get" then initializationFinished = true end
	if action == "get" and result.ok then recoveryNumber += 1 end
	recovering = not result.ok and type(result.message) == "string" and string.find(result.message, "다시 접속", 1, true) ~= nil
	if recovering then
        recoveryDetail = result.message
        if action ~= "get" then waitingExpired = true end
    end
	if result.ok and type(result.state)=="table" and (result.state.itemId=="paperLantern" or result.state.itemId=="teaCup" or result.state.itemId=="deskPhone" or result.state.itemId=="compass") then
        -- Release camera, controls and local-only world objects before routing.
        if stage.Visible then setOpen(false) end
        if rotationMode then rotationMode:blur() end
        if keyboardEntry then keyboardEntry:windowLost() end
        if stopDrag then stopDrag() end
        if inspectPrompt then inspectPrompt.Enabled=false end
        promptBinding:destroy()
        displayFolder:Destroy()
        gui:Destroy()
        script.Parent:WaitForChild("Sprint6Handoff"):Fire(script)
        return
    end
	local wasFound = action == "answer" and state and state.discovered[value.clue]
	displayConfirmed = result.ok == true and type(result.state) == "table"
	if result.state then
        state = result.state
        local story=type(result.story)=="table" and result.story or nil
        figma.storyId=story and story.item==state.itemId and story.token==state.curioPriceRef and story.id or nil
    end
	if result.state then figma.confirmedCurrent, figma.confirmedPending = figma.priceView.read(result) end
	-- An unpaired response cannot replace the last confirmed day/counts.
	if result.state then trial = type(result.trial) == "table" and result.trial or nil end
	if result.state and type(result.pending) == "table" then figma.pendingRecords = result.pending end
    if action == "get" and result.ok and type(result.deleted)=="table" then figma.deletedRecords=result.deleted end
    if action == "deleteConfirm" then
        figma.deleteNotice=result.message
        if result.ok and result.state and type(value)=="table" and type(value.id)=="string" then
            local remaining={}
            for _,record in ipairs(figma.deleteRecords or {}) do if record.id~=value.id then table.insert(remaining,record) end end
            figma.deleteRecords=remaining
            figma.deletedRecords=figma.deletedRecords or {}
            table.insert(figma.deletedRecords,{id=value.id,requestId=value.requestId})
        end
    end
    if action == "deleteList" and result.ok and type(result.deleteRecords)=="table" then figma.deleteRecords=result.deleteRecords end
    if action == "deletePrepare" then
        figma.deleteProposal=result.ok and result.deleteProposal or nil
        if not result.ok then figma.deleteNotice=result.message end
    end
	if result.state then
		figma.canCarry, figma.carryFinal, figma.carryActive = result.canCarry == true, result.carryFinal == true, result.carryActive == true
	end
	-- A rejected, missing or discontinuous revision cannot confirm continuity.
	if action ~= "deleteList" and action ~= "deletePrepare" and customerStory and (not result.ok or not state or (state.phase ~= "inspect" and state.phase ~= "negotiate" and state.phase ~= "counter")
		or (state.itemId or "musicBox") ~= customerStory.itemId or state.day ~= customerStory.day
		or type(previousVersion) ~= "number" or type(state.version) ~= "number"
        or (not synchronized and state.version ~= previousVersion + 1)
        or (synchronized and (state.version < previousVersion or type(result.storyToken) ~= "string" or result.storyToken ~= customerStory.token))) then
		customerStory = nil
	end
	if action == "get" and result.ok and recoveryStory then
		local saved = recoveryStory
		recoveryStory = nil
		if state and (state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter") and type(result.storyToken) == "string"
			and result.storyToken == saved.story.token and (state.itemId or "musicBox") == saved.story.itemId
			and state.day == saved.story.day and type(state.version) == "number"
			and type(saved.version) == "number" and state.version >= saved.version then
			customerStory = saved.story
		end
	end
    -- Only a server-confirmed durable story token may reconstruct a new session's story.
    if action == "get" and result.ok and result.storyPersisted == true
        and type(result.storyToken) == "string" and result.storyToken ~= "" and state
        and (state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter") then
        local text = state.itemId == "musicBox" and "이 오르골 소리를 들으며 잠들곤 했어요."
            or (state.itemId == "pocketWatch" and "소중한 약속이 떠올라요." or nil)
        if text then customerStory = {text=text,itemId=state.itemId,day=state.day,token=result.storyToken} end
    end
	local clueResolved = selectedClue and state and result.state
		and (state.phase ~= "inspect" or state.discovered[selectedClue])
	if clueResolved then selectedClue = nil end
	local correct = false
	if action == "answer" and result.ok and state then
		correct = not wasFound and state.discovered[value.clue]
		local watchReaction = correct and state.itemId == "pocketWatch" and value.clue == "mark"
		if not feedbackIsReaction then
			feedbackIsReaction = watchReaction
			feedbackText.Text = watchReaction and watchReactionText
				or (correct and (value.clue == "mark" and "★ 표시 발견!" or "★ 고친 자국 발견!") or "다시 살펴보고 골라요!")
			feedback.BackgroundColor3 = correct and palette.teal or palette.gold
			feedback.CanvasPosition = Vector2.zero
			feedbackRemaining = 5
		else
			local clueName = value.clue == "mark" and "표시" or "자국"
			local resultText = correct and ("★ " .. clueName .. " 발견!") or (clueName .. ", 다시 살펴보고 골라요!")
			feedbackText.Text = resultText .. "\n" .. watchReactionText
			feedback.BackgroundColor3 = correct and palette.teal or palette.gold
			feedback.CanvasPosition = Vector2.zero
			feedbackRemaining = 5
		end
		if correct then selectedClue = nil end
	end
	local samePhase = state and previousPhase and state.phase == previousPhase
	local changedPriceContext = samePhase and (state.phase == "negotiate" or state.phase == "counter")
		and (previousExpected ~= Rules.priceInfo(state).expected or previousCounter ~= state.counter or previousMoney ~= state.money
			or previousMark ~= state.disclosed.mark or previousRepair ~= state.disclosed.repair)
	local changedNightContext = samePhase and state.phase == "night" and previousObserved ~= state.observed
	if samePhase then
		if action == "get" and retainedSpeech then speech.Text = retainedSpeech end
		statusMessage = action == "get" and "진행을 확인했어요." or (result.message or "")
		if quotaBlocked() and statusMessage == quotaReason() then statusMessage = "" end
		if figma and figma.mode and action == "answer" and result.ok and statusMessage ~= "" then figma.answerStatus = statusMessage end
	else
		statusMessage = ""
		speech.Text = result.message or ""
	end
	if changedPriceContext or changedNightContext then speech.Text = result.message or "" end
	if samePhase and priorReaction and result.ok and action ~= "get" then
		speech.Text = result.message or speech.Text
	end
	if result.ok and state then
		local summary = Rules.saleSummary(state)
		if summary then speech.Text = (state.itemId == "pocketWatch" and "오래된 회중시계를" or "오르골을") .. " 팔았어요!\n" .. summary end
	end
	if result.ok and state and state.phase == "closed" and trial and (not samePhase or Rules.saleSummary(state)) then
		speech.Text ..= "\n" .. trialText()
	end
	if result.ok and figma.carryFinal and trial then
        speech.Text = trialText() .. "\n잔액·전시·보관 물건 유지\n다음 3일에 이 물건부터 처리해요."
    end
	if result.ok then
		local summary = figma.completedSummary(state, trial)
		if summary then speech.Text = summary end
	end
	if changedNightContext and action ~= "get" then
		local item = state.itemId == "pocketWatch" and "오래된 회중시계를" or "오르골을"
		speech.Text ..= state.observed and ("\n" .. item .. " 진열장에 넣어보세요.") or ("\n" .. item .. " 열어보세요.")
	end
	if (not samePhase or changedPriceContext) and action == "get" and result.ok and state
		and (result.message == "손님의 오르골을 살펴보세요." or result.message == "손님의 오래된 회중시계를 살펴보세요.") then
		if state.phase == "negotiate" then speech.Text = "손님에게 가격을 제안해 보세요."
		elseif state.phase == "counter" then speech.Text = "손님의 역제안을 살펴보세요." end
	end
	if (not samePhase or changedPriceContext) and state and state.phase == "inspect" then
		if not quotaBlocked() then speech.Text ..= "\n찾은 단서를 손님에게 알려주면 원하는 가격이 달라질 수 있어요." end
	elseif (not samePhase or changedPriceContext) and state and (state.phase == "negotiate" or state.phase == "counter") then
		local prices = Rules.priceInfo(state)
		local shared = (state.disclosed.mark and ("표시 " .. figma.priceView.effect(prices.mark)) or "") .. (state.disclosed.mark and state.disclosed.repair and ", " or "") .. (state.disclosed.repair and ("수선 " .. figma.priceView.effect(prices.repair)) or "")
		speech.Text = (not result.ok and result.message and (result.message .. "\n") or "")
			.. "희망 " .. prices.expected .. " · 잔액 " .. tostring(state.money or "확인 중") .. "코인\n공개 " .. (shared ~= "" and shared or "없음")
		if quotaBlocked() then
			speech.Text ..= "\n" .. quotaReason()
		elseif state.phase == "negotiate" then
			speech.Text ..= "\n제안가에 살 수 있어요."
		else
			if state.money < state.counter then
				speech.Text ..= "\n역제안 " .. state.counter .. "코인 · 잔액 부족"
			else
				speech.Text ..= "\n역제안 " .. state.counter .. "코인"
			end
		end
	end
	if action == "start" and result.ok and previousPhase == "waiting" and state and state.phase == "inspect" and figma.storyId~=((state.itemId or "")..":followup") then
		local story = (state.itemId == nil or state.itemId == "musicBox") and "이 오르골 소리를 들으며 잠들곤 했어요."
			or (state.itemId == "pocketWatch" and "소중한 약속이 떠올라요." or nil)
		if story then
			customerStory = {text = story, itemId = state.itemId or "musicBox", day = state.day, token = type(result.storyToken) == "string" and result.storyToken ~= "" and result.storyToken or nil}
			storySuffix = "\n" .. story
			speech.Text ..= storySuffix
		end
	end
	if action == "get" and result.ok then retainedSpeech = nil end
	if action == "start" then
		if result.ok and state and state.phase == "inspect" then
			arrivalMessage = "손님: 안녕하세요! 이 물건 좀 봐 주실래요?"
			setOpen(true)
		elseif result.message then arrivalMessage = result.message end
	elseif (action == "next" or action == "restart" or action == "continue") and result.ok then
		arrivalMessage = "손님: 안녕하세요! 이 물건 좀 봐 주실래요?"
		setOpen(false)
	end
	if result.ok and state and state.phase == "waiting" and (initialRequest or action == "next" or action == "restart" or action == "continue" or (action == "get" and previousPhase == "closed")) then
		if stage.Visible then setOpen(false) end
		arrival:start()
	end
	if not recovering and stage.Visible and recoveryNotice and GuiService.SelectedObject == recoveryNotice
		and close.Visible and close.Active and close.Selectable then
		if keyboardEntry then keyboardEntry:transfer(recoveryNotice, close) end
		GuiService.SelectedObject = close
	end
	local focusUnchanged = not externalFocus and recoveryFocusUnchanged and selectionRevision == requestSelectionRevision and not focusChanged
		and (not requestFocus or (windowFocused and windowFocusRevision == requestWindowFocusRevision
			and GuiService.GuiNavigationEnabled and not GuiService.MenuIsOpen and UserInputService:GetFocusedTextBox() == nil))
	local restoreRequestFocus = requestFocus and focusUnchanged and result.ok and samePhase and not recovering
		and stage.Visible and viewEpoch == requestView and scrollRevision == requestScrollRevision
		and state.itemId == previousItemId and state.day == previousDay
	if state and (synchronized or (action=="get" and state.curioFollowup~=nil)) then statusMessage=figma.syncPresentation.text(state) end
	if state then render() end
	if figma.updatePending then figma.updatePending() end
    if figma.updateDelete then figma.updateDelete() end
	if result.ok and feedbackRemaining then syncFeedbackVisibility() end
	local focused = false
	if stage.Visible and not synchronized then
		if initialRequest and initialScrollRevision ~= nil and scrollRevision == initialScrollRevision then
			focusInitial()
			focused = true
		elseif state and previousPhase and (state.phase ~= previousPhase or changedPriceContext or changedNightContext)
			and viewEpoch == requestView and scrollRevision == requestScrollRevision then
			focusMessage()
			focused = true
		elseif (correct or clueResolved) and result.ok and not recovering and focusUnchanged and viewEpoch == requestView and scrollRevision == requestScrollRevision then
			focusPreview()
			focused = true
		end
	end
	if not recovering then
		if result.ok and not focused and focusUnchanged and deferredResize and stage.Visible
			and deferredResize.view == viewEpoch and deferredResize.revision == scrollRevision then
			focusContent()
		end
		deferredResize = nil
	end
	setInteractive()
	if restoreRequestFocus and not focusChanged and stage.Visible and viewEpoch == requestView
		and GuiService.GuiNavigationEnabled and not GuiService.MenuIsOpen and windowFocused
		and UserInputService:GetFocusedTextBox() == nil and GuiService.SelectedObject == close then
		local target
		if focused and (correct or clueResolved) and requestFocus.clue == requestFocus.selectedClue
			and requestFocus.clue and selectedClue == nil and state.phase == "inspect" and state.discovered[requestFocus.clue]
			and preview.Visible and preview.Active and preview.Selectable and preview.Parent then
			target = preview
		elseif selectedClue == requestFocus.selectedClue then
			target = restoredAction(actions, requestFocus.name, requestFocus.clue, selectedClue)
		end
		if target then
			if keyboardEntry then keyboardEntry:transfer(close, target) end
			GuiService.SelectedObject = target
		end
	end
end
decline.Activated:Connect(function()
	if pending or recovering then return end
	if selectedClue then
		if dismissHelp then dismissHelp() end
		selectedClue = nil render() focusContent()
	else invoke("decline") end
end)
local function button(name, text, callback, accent)
	local node = makeButton(actions, name, text, callback)
	node.Size = UDim2.new(0.31, -6, 1, 0)
	node.BackgroundColor3 = accent and palette.gold or palette.cream
	if state and state.phase == "inspect" and not selectedClue then
		local label = ({MarkTool = "표시", RepairTool = "자국", Negotiate = "가격"})[name]
		if label then
			local key = name == "MarkTool" and "mark" or name == "RepairTool" and "repair" or nil
			if key then
				local requested = trial and type(trial.request)=="table" and trial.request.clue==key and trial.request.done==false
				if requested and not state.discovered[key] then node:SetAttribute("CustomerRequested", true); text ..= " · 손님 요청" end
				label ..= "\n" .. (not state.discovered[key] and (requested and "요청" or "찾기") or state.disclosed[key] and "취소" or "공개")
				local effect = Rules.priceInfo(state)[key]
				node:SetAttribute("PriceEffect", effect)
				node:SetAttribute("ToolHintText", text)
				node.Text = text .. " · " .. figma.priceView.effect(effect)
			end
			compactVisual(node, label, accent)
		end
	end
	return node
end
restoredAction = function(actionsFrame, selectedName, selectedAnswerClue, clue)
	if not selectedName then return nil end
	local name = selectedName
	if (name == "MarkTool" and clue == "mark") or (name == "RepairTool" and clue == "repair") then
		name = "Answer1"
	elseif selectedAnswerClue and selectedAnswerClue ~= clue then
		return nil
	end
	local target = actionsFrame:FindFirstChild(name)
	if target and target.Active and target.Selectable and not target:GetAttribute("Unavailable") then return target end
	return nil
end
local function discoverySummary(s)
	local lines = {}
	if s.discovered.mark then
		table.insert(lines, isWatch(s) and "찾은 표시: 별" or "찾은 표시: 점, 마름모, 점")
	end
	if s.discovered.repair then table.insert(lines, "찾은 자국: 세 줄") end
	return table.concat(lines, "\n")
end
render = function()
	local selected = GuiService.SelectedObject
	local selectedName, selectedAnswerClue, keyboardToken
	if selected and selected:IsDescendantOf(actions) then
		selectedName, selectedAnswerClue = selected.Name, selected:GetAttribute("AnswerClue")
        if selectedName == "CarryDay" and figma.confirmClose then selectedName = "ConfirmClose"
        elseif selectedName == "CancelClose" and not figma.confirmClose then selectedName = "CarryDay" end
		if keyboardEntry then keyboardToken = keyboardEntry:suspend(selected) end
		GuiService.SelectedObject = nil
	end
	for _, node in actions:GetChildren() do if node:IsA("GuiObject") and node ~= figma.inspectTool then node:Destroy() end end
		decline.Visible = state.phase == "inspect" or state.phase == "negotiate" or state.phase == "counter"
	decline.Text = selectedClue and "← 도구" or "안 살래요"
	local watch = isWatch(state)
	updateCounter(watch, stage.Visible and (state.phase == "inspect" or (figma and figma.canTradePreview and figma.canTradePreview() and (state.phase == "negotiate" or state.phase == "counter"))), state.phase == "closed")
	if figma and figma.updateTradePreview then figma.updateTradePreview() end
	model = watch and watchModel or musicModel
	if watch then
		musicModel.Parent = nil
		watchModel.Parent = figma.previewWorld
	else
		watchModel.Parent = nil
		musicModel.Parent = figma.previewWorld
	end
	fitPreviewCamera()
	for _, mark in watch and watchRepairMarks or musicRepairMarks do mark.Transparency = (state.discovered.repair or selectedClue == "repair") and 0 or 1 end
	for _, mark in watch and visualMarks.watch or visualMarks.music do mark.Transparency = (state.discovered.mark or selectedClue == "mark") and 0 or 1 end
	local target = watch and figma.watchMarkTarget or figma.musicMarkTarget
	local showTarget = state.phase == "inspect" and not selectedClue and not state.discovered.mark
	target.Transparency = showTarget and 0 or 1
	target.CanQuery = showTarget
	local repairTarget = watch and figma.watchRepairTarget or figma.musicRepairTarget
	local showRepairTarget = state.phase == "inspect" and not selectedClue and not state.discovered.repair
	repairTarget.Transparency = showRepairTarget and 0 or 1
	repairTarget.CanQuery = showRepairTarget
	found.Visible = state.discovered.mark or state.discovered.repair
	found.Text = (state.discovered.mark and "★ 표시  " or "") .. (state.discovered.repair and "★ 자국" or "")
	updateDisplay()
	preview.Visible = state.phase == "inspect"
	if not preview.Visible and rotationMode then rotationMode:blur() end
	if not preview.Visible then stopDrag() end
	tip.Visible = state.phase == "inspect"
	if state.phase == "inspect" then
		if selectedClue then
			local options = selectedClue == "mark" and (watch and { { "★\n별", "star" }, { "◆\n마름모", "diamond" }, { "●\n원", "circle" } } or {
				{ "점, 마름모, 점", "dot-diamond-dot" }, { "마름모, 점, 마름모", "diamond-dot-diamond" }, { "점, 점, 마름모", "dot-dot-diamond" },
			}) or { { "한 줄", "1" }, { "두 줄", "2" }, { "세 줄", "3" } }
			for index, option in options do
				local choice = button("Answer" .. index, option[1], function() invoke("answer", { clue = selectedClue, answer = option[2] }) end)
				choice.LayoutOrder = index
				choice:SetAttribute("AnswerClue", selectedClue)
				choice.Selectable = not helpReading and choice.Active
				if selectedClue == "mark" and not watch then
					choice:SetAttribute("HasSymbols", true)
					choice.TextSize = 14
					choice.TextYAlignment = Enum.TextYAlignment.Bottom
					local patterns = { { false, true, false }, { true, false, true }, { false, false, true } }
					for shapeIndex, diamond in patterns[index] do
						local shape = Instance.new("Frame")
						shape.Name = "Symbol" .. shapeIndex
						shape.AnchorPoint = Vector2.new(0.5, 0.5)
						shape.Position = UDim2.new(0.5, (shapeIndex - 2) * 25, 0, 15)
						shape.Size = UDim2.fromOffset(14, 14)
						shape.BackgroundColor3 = palette.ink
						shape.BorderSizePixel = 0
						shape.ZIndex = choice.ZIndex + 2
						shape.Rotation = diamond and 45 or 0
						shape.Parent = choice
						if not diamond then rounded(shape, 7) end
					end
				end
				compactAnswer(choice, selectedClue == "mark" and not watch)
			end
		else
			tip.Text = "물건을 돌려 살펴봐요."
			local summary = discoverySummary(state)
			if summary ~= "" then tip.Text = summary .. "\n" .. tip.Text end
			if trial and type(trial.request)=="table" and trial.request.done==true then
				tip.Text ..= "\n요청한 관찰을 확인했어요. 공개 여부는 별도로 선택해요."
			elseif trial and trial.status=="active" and (trial.day==2 or trial.day==3) and trial.request==nil then
				tip.Text ..= "\n손님 요청 기록 확인 안 됨"
			end
			local function clue(key, name, initial, share)
				local discovered, shared = state.discovered[key], state.disclosed[key]
				local caption = not discovered and initial or (shared and (share .. " 공개 취소") or (share .. " 알리기"))
				button(name, caption, function()
					if discovered then invoke("disclose", key) else
						if dismissHelp then dismissHelp() end
						selectedClue = key render() focusContent()
					end
				end, shared)
			end
			clue("mark", "MarkTool", "표시 찾기", "표시")
			clue("repair", "RepairTool", "자국 찾기", "자국")
			local req = trial and trial.request
			if type(req)=="table" and req.done==false and (req.clue=="mark" or req.clue=="repair")
				and type(req.token)=="string" and req.token~="" and state.discovered[req.clue] then
				local clueKey, token = req.clue, req.token
				local reconfirm=button("ReconfirmRequest", "요청\n재확인", function() invoke("reconfirmRequest", {clue=clueKey,token=token}) end)
				reconfirm.TextSize = 12
			end
			if not quotaBlocked() then button("Negotiate", "가격 정하기 →", function() invoke("negotiate") end, true) end
		end
	elseif state.phase == "negotiate" then
		offer = math.min(offer, state.money, 1000000)
		button("OfferDown", "− 10", function() offer = math.max(10, offer - 10) render() end)
		local offerButton = button("Offer", offer .. "코인에 살래요", function() if figma.confirmedCurrent then invoke("offer", offer) end end, true)
		offerButton:SetAttribute("Unavailable", (quotaBlocked() or not figma.confirmedCurrent) and true or nil)
		button("OfferUp", "+ 10", function() offer = math.min(state.money, 1000000, offer + 10) render() end)
	elseif state.phase == "counter" then
		local accept = button("CounterAccept", state.counter .. "코인에 살래요", function() if figma.confirmedCurrent then invoke("counterAccept") end end, true)
		accept:SetAttribute("Unavailable", state.money < state.counter or quotaBlocked() or not figma.confirmedCurrent)
		local rejectCounter = button("CounterReject", "다른 가격 말하기", function() invoke("counterReject") end)
		rejectCounter:SetAttribute("Unavailable", quotaBlocked() and true or nil)
	elseif figma.carryFinal then
		button("RestartCarry", "다음 3일 시작", function() invoke("restart") end, true)
	elseif state.phase == "night" then
		if figma.canCarry then
            if figma.confirmClose then
                button("ConfirmClose", "남은 손님 없이 마감 확인", function() invoke("carryDay", "confirm-close") end, true)
                button("CancelClose", "계속 열기", function() figma.confirmClose = false render() end)
            else
                button("CarryDay", "오늘 마감", function()
                    figma.confirmClose = true
                    speech.Text = "남은 손님은 받지 않고 마감해요. 물건은 그대로 남아요."
                    render()
                end)
            end
        end
		if not figma.carryActive then button("Hold", "물건 보관하기", function() invoke("hold") end) end
		if not state.observed then
			button("Observe", watch and "시계 열기" or "뚜껑 열기", function() invoke("observe") end, true)
		else
			button("Store", "진열장에 넣기", function() invoke("store") end, true)
		end
	elseif state.phase == "sell" then
		if figma.canCarry then
            if figma.confirmClose then
                button("ConfirmClose", "남은 손님 없이 마감 확인", function() invoke("carryDay", "confirm-close") end, true)
                button("CancelClose", "계속 열기", function() figma.confirmClose = false render() end)
            else
                button("CarryDay", "오늘 마감", function()
                    figma.confirmClose = true
                    speech.Text = "남은 손님은 받지 않고 마감해요. 물건은 그대로 남아요."
                    render()
                end)
            end
        end
		if not figma.carryActive then button("Hold", "물건 보관하기", function() invoke("hold") end) end
		local general = button("SellGeneral", figma.priceView.saleLabel("손님에게 팔기", figma.confirmedCurrent, "general"), function() if figma.confirmedCurrent then invoke("sell", "general") end end)
		local collector = button("SellCollector", figma.priceView.saleLabel("수집가에게 팔기", figma.confirmedCurrent, "collector"), function() if figma.confirmedCurrent then invoke("sell", "collector") end end, true)
		general:SetAttribute("Unavailable", not figma.confirmedCurrent and true or nil)
		collector:SetAttribute("Unavailable", not figma.confirmedCurrent and true or nil)
		button("Display", "가게에 전시", function() invoke("display") end)
	elseif state.phase == "closed" then
		if trial and trial.status == "complete" then
			button("Restart", "다음 3일 시작", function() invoke("restart") end, true)
		else
			button("Next", "다음 손님 맞기", function() invoke("next") end, true)
		end
		button("Done", "가게로 돌아가기", function() setOpen(false) end)
	else
		button("Done", "가게로 돌아가기", function() setOpen(false) end, true)
	end
	reflow()
	if selectedName and stage.Visible then
		local target = (not pending and not recovering and restoredAction(actions, selectedName, selectedAnswerClue, selectedClue)) or close
		if keyboardEntry then keyboardEntry:resume(keyboardToken, target) end
		GuiService.SelectedObject = target
	end
end
figma.openMarkFromPreview = function(position)
	if pending or recovering or helpReading or not stage.Visible or not preview.Visible
		or not state or state.phase ~= "inspect" or selectedClue or state.discovered.mark then return end
	local watch = isWatch(state)
	local target = watch and figma.watchMarkTarget or figma.musicMarkTarget
	local surface = model:FindFirstChild(watch and "WatchFace" or "MusicBed")
	local normal = watch and -target.CFrame.LookVector or target.CFrame.UpVector
	local localX, localY = position.X - preview.AbsolutePosition.X, position.Y - preview.AbsolutePosition.Y
	local clip = {left = stage.AbsolutePosition.X - preview.AbsolutePosition.X, top = stage.AbsolutePosition.Y - preview.AbsolutePosition.Y}
	clip.right, clip.bottom = clip.left + stage.AbsoluteSize.X, clip.top + stage.AbsoluteSize.Y
	if PreviewDrag.contains(previewCamera, preview.AbsoluteSize, figma.previewWorld, target, surface, normal, localX, localY, clip) then
		local other = watch and figma.watchRepairTarget or figma.musicRepairTarget
		local otherSurface = model:FindFirstChild(watch and "WatchFace" or "MusicBox")
		if other and otherSurface and PreviewDrag.contains(previewCamera, preview.AbsoluteSize, figma.previewWorld, other, otherSurface, -other.CFrame.LookVector, localX, localY, clip) then return end
		selectedClue = "mark"
		render()
		focusContent()
	end
end

figma.openRepairFromPreview = function(position)
	if pending or recovering or helpReading or not stage.Visible or not preview.Visible
		or not state or state.phase ~= "inspect" or selectedClue or state.discovered.repair then return end
	local watch = isWatch(state)
	local target = watch and figma.watchRepairTarget or figma.musicRepairTarget
	local surface = model:FindFirstChild(watch and "WatchFace" or "MusicBox")
	local normal = -target.CFrame.LookVector
	local localX, localY = position.X - preview.AbsolutePosition.X, position.Y - preview.AbsolutePosition.Y
	local clip = {left = stage.AbsolutePosition.X - preview.AbsolutePosition.X, top = stage.AbsolutePosition.Y - preview.AbsolutePosition.Y}
	clip.right, clip.bottom = clip.left + stage.AbsoluteSize.X, clip.top + stage.AbsoluteSize.Y
	if PreviewDrag.contains(previewCamera, preview.AbsoluteSize, figma.previewWorld, target, surface, normal, localX, localY, clip) then
		local other = watch and figma.watchMarkTarget or figma.musicMarkTarget
		local otherSurface = model:FindFirstChild(watch and "WatchFace" or "MusicBed")
		local otherNormal = other and (watch and -other.CFrame.LookVector or other.CFrame.UpVector)
		if other and otherSurface and PreviewDrag.contains(previewCamera, preview.AbsoluteSize, figma.previewWorld, other, otherSurface, otherNormal, localX, localY, clip) then return end
		selectedClue = "repair"
		render()
		focusContent()
	end
end

reflow()
figma.sync.watch(script,function(kind,snapshot)
    if kind=="unknown" then
        startRecovery(scrollRevision,viewEpoch) recoveryDetail="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." setInteractive() return
    end
    if snapshot and type(snapshot.state)=="table" and not pending and not waitingExpired and (recovering or not state or snapshot.state.version>state.version) then invoke("get",nil,snapshot) end
end)
invoke("get")

-- Same-server, opt-in view: the server sends only the current shared item.
task.spawn(function()
    local exhibition = ReplicatedStorage:WaitForChild("CurioExhibition")
    local panel = Instance.new("Frame")
    panel.Name = "ExhibitionPanel"
    panel.AnchorPoint = Vector2.new(1, 0)
    panel.Position = UDim2.new(1, -12, 0, 70)
    panel.Size = UDim2.new(0, 240, 0, 220)
    panel.BackgroundColor3 = palette.cream
    panel.Visible = false
    panel.ZIndex = 30
    panel.Parent = gui
    local function control(name, text, position, size)
        local button = Instance.new("TextButton")
        button.Name, button.Text = name, text
        button.Position, button.Size = position, size
        button.TextSize, button.TextColor3 = 16, palette.ink
        button.BackgroundColor3, button.ZIndex = palette.muted, 31
        button.Parent = panel
        return button
    end
    local open = Instance.new("TextButton")
    open.Name, open.Text = "ExhibitionOpen", "전시 보기"
    open.AnchorPoint, open.Position = Vector2.new(1, 0), UDim2.new(1, -12, 0, 35)
    open.Size, open.TextSize = UDim2.fromOffset(100, 44), 15
    open.TextColor3, open.BackgroundColor3 = palette.ink, palette.cream
    open.ZIndex, open.Parent = 30, gui
    local show = control("Share", "내 전시 공개", UDim2.fromOffset(8, 8), UDim2.new(0.5, -12, 0, 44))
    local hide = control("Hide", "공개 끄기", UDim2.new(0.5, 4, 0, 8), UDim2.new(0.5, -12, 0, 44))
    figma.exhibitionOpen, figma.exhibitionPanel = open, panel
    if figma.bindAuxiliaryExhibition then figma.bindAuxiliaryExhibition() end
    for _, controlNode in {open, show, hide} do
        controlNode.SelectionGained:Connect(function(direction)
            if keyboardEntry then keyboardEntry:selectionGained(controlNode, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None) end
        end)
    end
    local status = Instance.new("TextLabel")
    status.Position, status.Size = UDim2.fromOffset(8, 56), UDim2.new(1, -16, 0, 20)
    status.BackgroundTransparency, status.TextColor3 = 1, palette.ink
    status.TextSize, status.TextScaled, status.ZIndex, status.Parent = 12, true, 31, panel
    local list = Instance.new("ScrollingFrame")
    list.Position, list.Size = UDim2.fromOffset(8, 80), UDim2.new(1, -16, 1, -88)
    list.BackgroundTransparency, list.ScrollBarThickness, list.ZIndex = 1, 5, 31
    list.CanvasSize, list.Parent = UDim2.fromOffset(0, 0), panel
    local layout = Instance.new("UIListLayout")
    layout.Padding, layout.Parent = UDim.new(0, 4), list
    -- Reserve a separate pane while trading instead of covering results or actions.
    local splitActive, adjustingStage = false, false
    local savedScale, savedOffset, savedClip
    local function applyStageSplit(split)
        if split and not splitActive then
            savedScale, savedOffset, savedClip = stage.Size.X.Scale, stage.Size.X.Offset, stage.ClipsDescendants
            splitActive = true
        elseif not split and splitActive then
            splitActive = false
        else
            if not splitActive then return end
        end
        local scale, offset = splitActive and 1 or savedScale, splitActive and -220 or savedOffset
        adjustingStage = true
        stage.ClipsDescendants = splitActive or savedClip
        if stage.Size.X.Scale ~= scale or stage.Size.X.Offset ~= offset then
            stage.Size = UDim2.new(scale, offset, stage.Size.Y.Scale, stage.Size.Y.Offset)
        end
        adjustingStage = false
    end
    local function reflowExhibition()
        local size = viewportMeasure.AbsoluteSize
        local compact = size.X >= 500 and size.X <= 800 and size.Y <= 500
        local landscape = size.X <= 800 and size.Y <= 500
        local wideTrade = stage.Visible and size.X >= 1100 and size.Y > 500
        -- ViewportMeasure excludes the top inset; a 338px camera can leave
        -- only 280px for this GUI. Preserve both 44px controls and the row.
        local tightWaiting = not stage.Visible and compact and size.X <= 600 and size.Y <= 300
        local split = compact and stage.Visible and panel.Visible
        applyStageSplit(split)
        -- Keep the opener above the panel and clear of the help button when visible.
        local inspectHeader = state and state.phase == "inspect" and figma.mode
        local lowerOpener = help.Visible or inspectHeader
        local panelTop = lowerOpener and 109 or 70
        local panelWidth = compact and 200 or 240
        local alignRight, alignBeforeEntry, movedBelow = false, false, false
        if not stage.Visible then
            local entryLeftSide = size.X >= 320 and size.X <= 800 and size.Y <= 500 and size.X > size.Y
            local greetingWidth = math.min(size.X * 0.45, 260)
            local greetingLeft = entryLeftSide and 14 or size.X - 14 - greetingWidth
            local greetingRight = greetingLeft + greetingWidth
            local oldLeft = landscape and (size.X * 0.5 + (compact and 50 or 0) - panelWidth * 0.5) or size.X - 12 - panelWidth
            if oldLeft < greetingRight and greetingLeft < oldLeft + panelWidth then
                local rightLeft = size.X - 12 - panelWidth
                local beforeRight = greetingLeft - 8
                if entryLeftSide and rightLeft >= greetingRight + 8 then
                    if compact and size.X <= 600 then
                        -- Keep the panel away from the bottom-right touch-control region.
                        movedBelow = true
                        panelTop = math.max(panelTop, intro.Position.Y.Offset + math.max(42, intro.Size.Y.Offset) + (tightWaiting and 0 or 8))
                    else
                        alignRight = true
                    end
                elseif not entryLeftSide and beforeRight - panelWidth >= size.X * 0.5 + 8 then
                    alignBeforeEntry = true
                else
                    movedBelow = true
                    panelTop = math.max(panelTop, intro.Position.Y.Offset + math.max(42, intro.Size.Y.Offset) + 8)
                end
            end
        end
        if wideTrade then
            local purseBottom = purse.AbsolutePosition.Y - viewportMeasure.AbsolutePosition.Y + purse.AbsoluteSize.Y
            panelTop = math.max(panelTop, purseBottom + 8)
        end
        -- At wide entry screens the appraisal button occupies the right edge.
        -- Keep an eight-pixel gap without moving the compact or open-trade layout.
        local openerRight = -12
        if not stage.Visible and size.X > 800 then
            openerRight = -(14 + math.min(size.X * 0.45, 260) + 8)
        elseif wideTrade then
            -- The wide trade purse can extend 400px from the right edge.
            openerRight = -(14 + math.min(400, math.max(1, size.X - 130)) + 8)
        end
        open.Position = UDim2.new(1, openerRight, 0, lowerOpener and 60 or 21)
        panel.AnchorPoint = (split or alignRight or alignBeforeEntry) and Vector2.new(1, 0) or (landscape and Vector2.new(0.5, 0) or Vector2.new(1, 0))
        panel.Position = (split or alignRight) and UDim2.new(1, -12, 0, panelTop)
            or (alignBeforeEntry and UDim2.new(1, -(14 + math.min(size.X * 0.45, 260) + 8), 0, panelTop))
            or (landscape and UDim2.new(0.5, compact and 50 or 0, 0, panelTop) or UDim2.new(1, -12, 0, panelTop))
        -- Give the first wrapped row room on the narrow waiting screen; the
        -- panel is already moved clear of the right-hand touch controls here.
        local maxPanelHeight = compact and (movedBelow and size.X <= 600 and 192 or 160) or 220
        local panelHeight = (compact or movedBelow or wideTrade) and math.min(maxPanelHeight, math.max(100, size.Y - panelTop - 8)) or maxPanelHeight
        panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
        local tightHeader = tightWaiting and movedBelow
        status.Position = UDim2.fromOffset(8, tightHeader and 52 or 56)
        status.Size = UDim2.new(1, -16, 0, tightHeader and 16 or 20)
        list.Position = UDim2.fromOffset(8, tightHeader and 72 or 80)
        list.Size = UDim2.new(1, -16, 1, tightHeader and -80 or -88)
        local rowHeight = compact and math.min(60, math.max(44, panelHeight - 88)) or 80
        local canvasHeight = 0
        for _, row in list:GetChildren() do
            if row:IsA("Frame") then
                local view, label = row:FindFirstChild("ItemView"), row:FindFirstChild("ItemLabel")
                local height = rowHeight
                if view then view.Size = UDim2.fromOffset(compact and rowHeight - 4 or 74, compact and rowHeight - 4 or 74) end
                if label then
                    local left = compact and 60 or 78
                    -- Reserve the list margin, row inset and scrollbar before measuring wrapped text.
                    local width = math.max(1, panelWidth - 16 - 5 - left - 6)
                    local textSize = TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(width, 10000))
                    height = math.max(height, math.ceil(textSize.Y) + 8)
                    label.Position, label.Size = UDim2.fromOffset(left, 0), UDim2.new(1, -left - 6, 1, 0)
                end
                row.Size = UDim2.new(1, -5, 0, height)
                canvasHeight += height + 4
            end
        end
        list.CanvasSize = UDim2.fromOffset(0, canvasHeight)
    end
    figma.syncExhibition = reflowExhibition
    reflowExhibition()
    viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflowExhibition)
    intro:GetPropertyChangedSignal("Size"):Connect(reflowExhibition)
    local function onPurseGeometryChanged()
        local size = viewportMeasure.AbsoluteSize
        if panel.Visible and stage.Visible and size.X >= 1100 and size.Y > 500 then reflowExhibition() end
    end
    purse:GetPropertyChangedSignal("AbsolutePosition"):Connect(onPurseGeometryChanged)
    purse:GetPropertyChangedSignal("AbsoluteSize"):Connect(onPurseGeometryChanged)
    stage:GetPropertyChangedSignal("Visible"):Connect(reflowExhibition)
    help:GetPropertyChangedSignal("Visible"):Connect(reflowExhibition)
    stage:GetPropertyChangedSignal("Size"):Connect(function() if not adjustingStage then reflowExhibition() end end)
    local savedSelection
    local function visibleInStage(target)
        local node = target
        while node and node ~= stage do
            if node:IsA("GuiObject") and not node.Visible then return false end
            node = node.Parent
        end
        return node == stage
    end
    open.Activated:Connect(function()
        local opening = not panel.Visible
        local selected = GuiService.SelectedObject
        if opening then
            savedSelection = stage.Visible and selected and selected:IsDescendantOf(stage) and selected or nil
            if savedSelection then
                if keyboardEntry then keyboardEntry:transfer(savedSelection, open) end
                GuiService.SelectedObject = open
            end
        end
        panel.Visible = opening
        reflowExhibition()
        if opening then
            exhibition:FireServer("view")
        else
            local target = savedSelection
            savedSelection = nil
            task.defer(function()
                if target and stage.Visible and not panel.Visible and GuiService.SelectedObject == open
                    and visibleInStage(target) and target.Selectable and target.Active then
                    if keyboardEntry then keyboardEntry:transfer(open, target) end
                    GuiService.SelectedObject = target
                end
            end)
        end
    end)
    show.Activated:Connect(function() exhibition:FireServer("show", state and state.version) end)
    hide.Activated:Connect(function() exhibition:FireServer("hide") end)
    exhibition.OnClientEvent:Connect(function(items, sharing, unknownHistory, mine)
        status.Text = mine == "error" and "다시 접속해 주세요" or mine == false and "전시 확인 중" or unknownHistory and (sharing and "공개 중 · 이전 전시 미상" or "비공개 · 이전 전시 미상")
            or (sharing and "내 전시 공개 중" or "내 전시 비공개")
        for _, child in list:GetChildren() do if child:IsA("Frame") then child:Destroy() end end
        local entries = {}
        for _, entry in items do table.insert(entries, entry) end
        if type(mine) == "table" then
            for _, entry in mine do
                if type(entry) == "table" and (entry.item == "musicBox" or entry.item == "pocketWatch" or entry.item == "paperLantern" or entry.item == "teaCup" or entry.item == "deskPhone" or entry.item == "compass") then table.insert(entries, entry) end
            end
        end
        for _, entry in entries do
            local row = Instance.new("Frame")
            row.Size, row.BackgroundTransparency, row.ZIndex = UDim2.new(1, -5, 0, 80), 1, 31
            row.Parent = list
            local label = Instance.new("TextLabel")
            label.Name = "ItemLabel"
            label.Position, label.Size = UDim2.fromOffset(78, 0), UDim2.new(1, -78, 1, 0)
            label.BackgroundTransparency, label.ZIndex = 1, 32
            label.TextColor3, label.TextSize, label.TextWrapped = palette.ink, 15, true
            label.Text = entry.name .. ": " .. (entry.item == "compass" and "나침반" or entry.item == "deskPhone" and "탁상전화" or entry.item == "teaCup" and "찻잔" or entry.item == "paperLantern" and "종이 등" or (entry.item == "pocketWatch" and "회중시계" or (entry.item == "musicBox" and "오르골" or "종류 확인 안 됨"))) .. (entry.kindOnly and " · 이전 수량 미상" or (" #" .. entry.ordinal .. " · 새 기록 " .. entry.quantity .. "개"))
            label.Parent = row
            local view = Instance.new("ViewportFrame")
            view.Name = "ItemView"
            view.Size, view.BackgroundTransparency, view.ZIndex = UDim2.fromOffset(74, 74), 1, 32
            view.Parent = row
            local original = entry.item == "pocketWatch" and watchModel or (entry.item == "musicBox" and musicModel or nil)
            local item = entry.item == "teaCup" and require(ReplicatedStorage:WaitForChild("CupModel")).create() or entry.item == "paperLantern" and require(ReplicatedStorage:WaitForChild("PaperLanternModel")).create() or (original and original:Clone())
            if item then
                local repairTarget = item:FindFirstChild("RepairTarget")
                if repairTarget then repairTarget:Destroy() end
                item.Parent = view
                local camera = Instance.new("Camera")
                camera.FieldOfView, camera.Parent = 48, view
                local box = item:GetBoundingBox()
                camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 4.5, 7).Unit * 6.3, box.Position)
                view.CurrentCamera = camera
            end
        end
        reflowExhibition()
    end)
    status.Text = "내 전시 비공개"
end)

-- Keep the entry-side controls clear of the customer line on compact landscape screens.
figma.layoutEntryAuxiliary = function()
    local size=viewportMeasure.AbsoluteSize
    local opposite = not stage.Visible and size.X >= 320 and size.X <= 800 and size.Y <= 500 and size.X > size.Y
    local exhibitionOpen = opposite and figma.exhibitionPanel and figma.exhibitionPanel.Visible
    if figma.pendingOpen then
        -- Clear both compact exhibition-opener positions (ending at 65 or 104).
        figma.pendingOpen.Position = opposite and UDim2.new(1,-124,0,110) or UDim2.fromOffset(8,62)
        local show = #(figma.pendingRecords or {}) > 0 and not figma.carryActive and not exhibitionOpen
        if figma.pendingOpen.Visible ~= show then figma.pendingOpen.Visible = show end
        if exhibitionOpen and GuiService.SelectedObject == figma.pendingOpen then GuiService.SelectedObject = figma.exhibitionOpen end
    end
    if figma.deleteOpen then
        -- The translated customer line can grow: stay below its measured height.
        local below = math.max(110, intro.Position.Y.Offset + math.max(42,intro.Size.Y.Offset) + 8)
        figma.deleteOpen.Position = opposite and UDim2.fromOffset(8,below) or UDim2.fromOffset(8,110)
        local show = not stage.Visible and not exhibitionOpen
        if figma.deleteOpen.Visible ~= show then figma.deleteOpen.Visible = show end
        if exhibitionOpen and GuiService.SelectedObject == figma.deleteOpen then GuiService.SelectedObject = figma.exhibitionOpen end
    end
end
figma.bindAuxiliaryExhibition = function()
    local panel=figma.exhibitionPanel
    if panel and figma.auxiliaryExhibition ~= panel then
        figma.auxiliaryExhibition=panel
        panel:GetPropertyChangedSignal("Visible"):Connect(figma.layoutEntryAuxiliary)
    end
    figma.layoutEntryAuxiliary()
end
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryAuxiliary)
intro:GetPropertyChangedSignal("Size"):Connect(figma.layoutEntryAuxiliary)
stage:GetPropertyChangedSignal("Visible"):Connect(figma.layoutEntryAuxiliary)
figma.bindAuxiliaryExhibition()
-- Private pending purchases; IDs are sent back only to the owning server session.
task.spawn(function()
    local open = Instance.new("TextButton")
    open.Name, open.Text = "PendingOpen", "保管した物"
    open.Size, open.Position = UDim2.fromOffset(112,44), UDim2.fromOffset(8,62)
    open.BackgroundColor3, open.TextColor3, open.TextSize = palette.cream, palette.ink, 14
    open.Visible, open.ZIndex, open.Parent = false, 40, gui
    local panel = Instance.new("Frame")
    panel.Name, panel.Size, panel.Position = "PendingPanel", UDim2.fromOffset(250,240), UDim2.fromOffset(8,110)
    panel.BackgroundColor3, panel.Visible, panel.ZIndex, panel.Parent = palette.cream, false, 40, gui
    local closePending = Instance.new("TextButton")
    closePending.Name, closePending.Text = "PendingClose", "閉じる"
    closePending.Size, closePending.Position = UDim2.new(1,0,0,44), UDim2.fromOffset(0,0)
    closePending.BackgroundColor3, closePending.TextColor3, closePending.ZIndex, closePending.Parent = palette.muted, palette.ink, 41, panel
    local pendingStatus = Instance.new("TextLabel")
    pendingStatus.Name, pendingStatus.Position, pendingStatus.Size = "PendingStatus", UDim2.fromOffset(4,46), UDim2.new(1,-8,0,34)
    pendingStatus.BackgroundTransparency, pendingStatus.TextColor3, pendingStatus.TextSize = 1, palette.ink, 12
    pendingStatus.TextWrapped, pendingStatus.Text, pendingStatus.ZIndex, pendingStatus.Parent = true, "", 41, panel
    local list = Instance.new("ScrollingFrame")
    list.Name, list.Position, list.Size = "PendingList", UDim2.fromOffset(4,82), UDim2.new(1,-8,1,-86)
    list.BackgroundTransparency, list.ScrollBarThickness, list.ZIndex, list.Parent = 1, 6, 41, panel
    local layout = Instance.new("UIListLayout")
    layout.Padding, layout.Parent = UDim.new(0,4), list
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    figma.pendingOpen, figma.pendingPanel = open, panel
    figma.layoutEntryAuxiliary()
    for _,node in {open, closePending} do
        node.SelectionGained:Connect(function(direction)
            if keyboardEntry then keyboardEntry:selectionGained(node, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None) end
        end)
    end
    local function choose(action,id)
        if pending or recovering or helpReading then return end
        invoke(action,id)
        pendingStatus.Text = statusMessage ~= "" and statusMessage or speech.Text
    end
    function figma.updatePending()
        local records=figma.pendingRecords or {}
        open.Visible = #records > 0 and not figma.carryActive
        if #records == 0 or figma.carryActive then panel.Visible=false end
        figma.layoutEntryAuxiliary()
        local selected=GuiService.SelectedObject
        local oldId, oldAction
        if selected and selected:IsDescendantOf(list) then
            oldId,oldAction=selected:GetAttribute("PendingId"),selected:GetAttribute("PendingAction")
            GuiService.SelectedObject=nil
        end
        for _,node in list:GetChildren() do if node:IsA("GuiObject") then node:Destroy() end end
        local count=0
        for _,record in ipairs(records) do
            local id, entry = record.id, record.trade
            if type(id) == "string" and type(entry) == "table" then
                local label=Instance.new("TextLabel")
                label.Name, label.Size, label.BackgroundTransparency = "PendingName", UDim2.new(1,-8,0,36), 1
                label.TextColor3,label.TextSize,label.TextWrapped,label.ZIndex=palette.ink,14,true,42
                label.Text=(entry.itemId == "compass" and "나침반" or entry.itemId == "deskPhone" and "탁상전화" or entry.itemId == "teaCup" and "찻잔" or entry.itemId == "paperLantern" and "종이 등" or (entry.itemId == "pocketWatch" and "회중시계" or (entry.itemId == "musicBox" and "오르골" or "종류 확인 안 됨"))) .. (record.ready and " · 다음 행동 선택" or " · 다음 날부터 선택")
                count+=1 label.LayoutOrder=count label.Parent=list
                local actionsForItem = entry.phase == "night" and {{"확인하기","pendingPrepare"}} or {{"손님에게 팔기","pendingSellGeneral"},{"수집가에게 팔기","pendingSellCollector"},{"전시하기","pendingDisplay"}}
                for _,choice in ipairs(actionsForItem) do
                    local b=Instance.new("TextButton")
                    local priceKind=choice[2]=='pendingSellGeneral' and 'general' or choice[2]=='pendingSellCollector' and 'collector' or nil
                    local price=figma.confirmedPending[id]
                    b.Name,b.Text,b.Size=choice[2],priceKind and figma.priceView.saleLabel(choice[1],price,priceKind) or choice[1],UDim2.new(1,-8,0,44)
                    b.TextColor3,b.BackgroundColor3,b.TextSize,b.ZIndex=palette.ink,palette.muted,14,42
                    b:SetAttribute("PendingId",id) b:SetAttribute("PendingAction",choice[2])
                    b:SetAttribute("Unavailable",(not record.ready or (priceKind and not price)) and true or nil)
                    count+=1 b.LayoutOrder=count b.Parent=list
                    b.SelectionGained:Connect(function(direction)
                        if keyboardEntry then keyboardEntry:selectionGained(b, direction ~= nil and direction ~= Enum.GuiNavigationDirection.None) end
                    end)
                    b.Activated:Connect(function() if record.ready and (not priceKind or price) then choose(choice[2],id) end end)
                    if oldId==id and oldAction==choice[2] and record.ready then GuiService.SelectedObject=b end
                end
            end
        end
        list.CanvasSize=UDim2.fromOffset(0,count*48)
        setInteractive()
    end
    open.Activated:Connect(function()
        if pending or recovering then return end
        panel.Visible=not panel.Visible
    end)
    closePending.Activated:Connect(function() panel.Visible=false GuiService.SelectedObject=open end)
    figma.updatePending()
end)

-- Review-only explicit deletion: private IDs, separate impact and final confirmation.
task.spawn(function()
    local open=Instance.new("TextButton")
    open.Name,open.Text="DeleteOpen","전시 정리"
    open.Position,open.Size=UDim2.fromOffset(8,110),UDim2.fromOffset(112,44)
    open.BackgroundColor3,open.TextColor3,open.TextSize=palette.cream,palette.ink,14
    open.ZIndex,open.Parent=40,gui
    figma.deleteOpen=open
    figma.layoutEntryAuxiliary()
    local pane=Instance.new("ScrollingFrame") pane.Name="DeletePanel" pane.Size=UDim2.new(1,-16,1,-64)
    pane.Position=UDim2.fromOffset(8,56) pane.BackgroundColor3=palette.cream pane.Visible=false pane.ZIndex=41
    pane.CanvasSize=UDim2.fromOffset(0,364) pane.ScrollBarThickness=6 pane.Parent=gui
    local message=Instance.new("TextLabel") message.Name="DeleteImpact" message.Size=UDim2.new(1,-16,0,170)
    message.Position=UDim2.fromOffset(8,8) message.BackgroundTransparency=1 message.TextColor3=palette.ink
    message.TextSize=14 message.TextWrapped=true message.TextYAlignment=Enum.TextYAlignment.Top message.ZIndex=42 message.Parent=pane
    local list=Instance.new("ScrollingFrame") list.Name="DeleteList" list.Position=UDim2.fromOffset(8,180)
    list.Size=UDim2.new(1,-16,0,112) list.BackgroundTransparency=1 list.ScrollBarThickness=6 list.ZIndex=42 list.Parent=pane
    local layout=Instance.new("UIListLayout") layout.Padding=UDim.new(0,4) layout.Parent=list
    local cancel=Instance.new("TextButton") cancel.Name="DeleteCancel" cancel.Text="취소"
    cancel.Position=UDim2.fromOffset(8,310) cancel.Size=UDim2.new(0.5,-12,0,44)
    cancel.BackgroundColor3,cancel.TextColor3,cancel.ZIndex=palette.muted,palette.ink,42 cancel.Parent=pane
    local confirm=Instance.new("TextButton") confirm.Name="DeleteConfirm" confirm.Text="영구 삭제 확인"
    confirm.Position=UDim2.new(0.5,4,0,310) confirm.Size=UDim2.new(0.5,-12,0,44)
    confirm.BackgroundColor3,confirm.TextColor3,confirm.ZIndex=palette.muted,palette.ink,42 confirm.Parent=pane
    confirm.Visible=false
    local function syncDeleteVisibility()
        if stage.Visible then
            local selected = GuiService.SelectedObject
            local hadFocus = selected == open or (selected and selected:IsDescendantOf(pane))
            pane.Visible = false
            figma.deleteProposal = nil
            if hadFocus then
                task.defer(function()
                    local current = GuiService.SelectedObject
                    if stage.Visible and (current == nil or current == selected) and close.Visible and close.Active and close.Selectable then
                        if keyboardEntry and current == selected then keyboardEntry:transfer(selected, close) end
                        GuiService.SelectedObject = close
                    end
                end)
            end
        end
        open.Visible = not stage.Visible
        figma.layoutEntryAuxiliary()
    end
    stage:GetPropertyChangedSignal("Visible"):Connect(syncDeleteVisibility)
    syncDeleteVisibility()
    figma.updateDelete=function()
        if not pane.Visible then return end
        for _,child in ipairs(list:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
        local proposal=figma.deleteProposal
        confirm.Visible=type(proposal)=="table" and not pending and not recovering
        if proposal then
            local name=proposal.item=="compass" and "나침반" or proposal.item=="deskPhone" and "탁상전화" or proposal.item=="teaCup" and "찻잔" or proposal.item=="paperLantern" and "종이 등" or (proposal.item=="pocketWatch" and "회중시계" or (proposal.item=="musicBox" and "오르골" or "종류 확인 안 됨"))
            message.Text=name.." · "..proposal.id.."\n복구할 수 없습니다. 이 물건과 기록이 영구 삭제됩니다.\n전시 "..proposal.count.." → "..(proposal.count-1).." · 공개 비교에서 제외됩니다.\n잔액·판매 횟수는 그대로이며 공개는 중지됩니다. 이전 종류 이력은 남을 수 있습니다."
            GuiService.SelectedObject=cancel
        else
            message.Text=pending and "처리 중이에요. 잠시 기다려 주세요." or (recovering and (recoveryDetail or "다시 접속해 확인해 주세요.") or (figma.deleteNotice or (#(figma.deleteRecords or {})==0 and "출처가 확인된 삭제 가능 전시가 없어요. 이전 기록은 확인할 수 없어요." or "삭제할 내 전시 물건을 고르세요. 선택 전에는 삭제되지 않습니다.")))
            for _,record in ipairs(figma.deleteRecords or {}) do
                local row=Instance.new("TextButton") row.Name="DeleteChoice" row.Size=UDim2.new(1,-6,0,44)
                row.Text=(record.item=="compass" and "나침반 · " or record.item=="deskPhone" and "탁상전화 · " or record.item=="teaCup" and "찻잔 · " or record.item=="paperLantern" and "종이 등 · " or (record.item=="pocketWatch" and "회중시계 · " or (record.item=="musicBox" and "오르골 · " or "종류 확인 안 됨 · ")))..record.id
                row.BackgroundColor3,row.TextColor3,row.ZIndex=palette.muted,palette.ink,43 row.Parent=list
                row.Activated:Connect(function() if not pending and not recovering then invoke("deletePrepare",record.id) end end)
            end
            for _,record in ipairs(figma.deletedRecords or {}) do
                local row=Instance.new("TextLabel") row.Name="DeletedMarker" row.Size=UDim2.new(1,-6,0,44)
                row.Text="삭제 표식 · "..tostring(record.id)..(record.requestId and " · 기록 확인" or " · 요청 결과 미상")
                row.TextWrapped=true row.BackgroundTransparency=1 row.TextColor3,row.ZIndex=palette.ink,43 row.Parent=list
            end
        end
        list.CanvasSize=UDim2.fromOffset(0,layout.AbsoluteContentSize.Y)
    end
    open.Activated:Connect(function()
        if stage.Visible or pending or recovering or not state then return end
        pane.Visible=true figma.deleteProposal=nil figma.deleteNotice=nil figma.deleteRecords={} invoke("deleteList")
    end)
    cancel.Activated:Connect(function() figma.deleteProposal=nil pane.Visible=false GuiService.SelectedObject=open end)
    confirm.Activated:Connect(function()
        local p=figma.deleteProposal
        if p and not pending and not recovering then invoke("deleteConfirm",{id=p.id,nonce=p.nonce,requestId=p.requestId}) end
    end)
end)
