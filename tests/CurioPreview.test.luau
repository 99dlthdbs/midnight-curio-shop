-- Run the real input and counter-visibility code with isolated client doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Drag = require("../src/shared/CurioPreviewDrag")
local source = fs.readFile("src/client/CurioClient.client.luau")
assert(not source:find('rotationControls = Instance.new', 1, true), "direction buttons must not be created")
local compactStart = assert(source:find("local function compactVisual(", 1, true))
local compactEnd = assert(source:find("\nlocal start =", compactStart, true))
local compactNode = {ZIndex = 1, attrs = {}, SetAttribute = function(self, key, value) self.attrs[key] = value end}
local compactFace, compactRim
local compactEnv = {textLabel = function(_, _, label) compactFace = {Text = label} return compactFace end,
	Vector2 = {new = function(x, y) return {X = x, Y = y} end},
	UDim2 = {fromScale = function(x, y) return {x, y} end, fromOffset = function(x, y) return {x, y} end},
	palette = {gold = 1, cream = 2, wood = 3}, rounded = function() end,
	Enum = {ApplyStrokeMode = {Border = "border"}}, Instance = {new = function(class) assert(class == "UIStroke") compactRim = {} return compactRim end}}
local compactVisual = luau.load(source:sub(compactStart, compactEnd - 1) .. "\nreturn compactVisual", {environment = compactEnv})()
compactVisual(compactNode, "표시", false)
assert(compactNode.attrs.CompactVisual and compactNode.BackgroundTransparency == 1 and compactNode.TextTransparency == 1)
assert(compactFace.Text == "표시" and compactFace.Size[1] == 32 and compactFace.Size[2] == 32)
compactNode.Name = "MarkTool"
compactVisual(compactNode, "표시", false)
assert(compactFace.Text == "표시" and compactRim.Parent == compactFace and compactRim.ApplyStrokeMode == "border",
	"tool rim must not replace its readable label")
-- Exercise the real button's activation guard with signal doubles, not engine input.
local buttonStart = assert(source:find("local function makeButton(", 1, true))
local buttonEnd = assert(source:find("\n-- Small native shapes", buttonStart, true))
local activationCallback
local buttonNode = {
	Active = true,
	GetAttribute = function(self, key) return key == "AnswerClue" and self.clue or nil end,
	Activated = {Connect = function(_, fn) activationCallback = fn end},
	SelectionGained = {Connect = function() end},
}
local buttonEnv = {
	Instance = {new = function(class) assert(class == "TextButton") return buttonNode end},
	palette = {cream = 1, ink = 2}, Enum = {Font = {GothamBold = 1}, UserInputType = {Touch = "touch", MouseButton1 = "mouse"}}, rounded = function() end,
}
local makeButton, setButtonBusy, setButtonHelp = luau.load(source:sub(buttonStart, buttonEnd - 1)
	.. "\nreturn makeButton, function(p, r) pending = p recovering = r end, function(v) helpReading = v end", {environment = buttonEnv})()
local activations = 0
makeButton({}, "RotateUp", "위로 돌리기", function() activations += 1 end)
activationCallback()
assert(activations == 1)
buttonNode.Active = false
activationCallback()
buttonNode.Active = true
setButtonBusy(true, false)
activationCallback()
setButtonBusy(false, true)
activationCallback()
assert(activations == 1)
setButtonBusy(false, false)
activationCallback()
assert(activations == 2)
for _, item in {"musicBox", "pocketWatch"} do
	for _, clue in {"mark", "repair"} do
		buttonNode.clue = clue
		setButtonHelp(true)
		local before = activations
		activationCallback({UserInputType = "keyboard"})
		activationCallback({UserInputType = "gamepad"})
		activationCallback(nil)
		assert(activations == before, item .. "/" .. clue .. " must ignore confirmation behind help")
		activationCallback({UserInputType = "touch"})
		activationCallback({UserInputType = "mouse"})
		assert(activations == before + 2, "explicit pointer choices remain available")
		setButtonBusy(false, true)
		activationCallback({UserInputType = "touch"})
		assert(activations == before + 2, "recovery must take priority over touch")
		setButtonBusy(false, false)
		setButtonHelp(false)
		activationCallback({UserInputType = "keyboard"})
		assert(activations == before + 3, "keyboard choice resumes after help closes")
	end
end
do
	local first = assert(source:find("figma.setAnswerNavigation = function()", 1, true))
	local last = assert(source:find("\nlocal actionLimit", first, true))
	local panel, outside = {}, {}
	local answer = {Active = true, Selectable = true, IsA = function(_, class) return class == "TextButton" end,
		GetAttribute = function(_, key) return key == "AnswerClue" and "repair" or nil end}
	local gui, figma = {SelectedObject = answer}, {}
	local transferCount = 0
	local env = {figma = figma, actions = {GetChildren = function() return {answer} end}, GuiService = gui,
		helpPanel = panel, helpReading = true, keyboardEntry = {transfer = function() transferCount += 1 end}}
	local setHelp = luau.load(source:sub(first, last - 1) .. "\nreturn function(value) helpReading = value end", {environment = env})()
	figma.setAnswerNavigation()
	assert(not answer.Selectable and gui.SelectedObject == panel and transferCount == 1)
	gui.SelectedObject = outside
	figma.setAnswerNavigation()
	assert(gui.SelectedObject == outside and transferCount == 1, "external selection must not be stolen")
	setHelp(false)
	figma.setAnswerNavigation()
	assert(answer.Selectable and gui.SelectedObject == outside, "closing help restores navigation without changing external focus")
end
local optionsStart = assert(source:find("local options = selectedClue", 1, true))
local optionsEnd = assert(source:find("\n\t\t\tfor index, option in options do", optionsStart, true))
local getOptions = luau.load("return function(selectedClue, watch) " .. source:sub(optionsStart, optionsEnd - 1) .. " return options end")()
local watchOptions = getOptions("mark", true)
assert(watchOptions[1][1] == "★\n별" and watchOptions[1][2] == "star")
assert(watchOptions[2][1] == "◆\n마름모" and watchOptions[2][2] == "diamond")
assert(watchOptions[3][1] == "●\n원" and watchOptions[3][2] == "circle")
local musicOptions = getOptions("mark", false)
assert(source:find("choice.LayoutOrder = index", optionsEnd, true))
local patternsStart = assert(source:find("local patterns = ", optionsEnd, true))
local patternsEnd = assert(source:find("\n", patternsStart, true))
local patterns = luau.load(source:sub(patternsStart, patternsEnd - 1) .. " return patterns")()
for index, option in musicOptions do
	local words, ids = {}, {}
	for _, diamond in patterns[index] do
		table.insert(words, diamond and "마름모" or "점")
		table.insert(ids, diamond and "diamond" or "dot")
	end
	assert(option[1] == table.concat(words, ", ") and option[2] == table.concat(ids, "-"))
end
local rules = require("../src/shared/CurioRules")
for _, item in { {"musicBox", musicOptions, "dot-diamond-dot"}, {"pocketWatch", watchOptions, "star"} } do
	for _, option in item[2] do
		local state = rules.newState(false)
		state.itemId = item[1]
		assert(rules.apply(state, "answer", {clue = "mark", answer = option[2]}))
		assert(state.discovered.mark == (option[2] == item[3]))
	end
end
for index, option in getOptions("repair", false) do
	local state = rules.newState(false)
	assert(option[2] == tostring(index))
	assert(rules.apply(state, "answer", {clue = "repair", answer = option[2]}))
	assert(state.discovered.repair == (index == 3))
end
local tipLine = assert(source:match('(tip%.Text = "물건을 돌려 살펴봐요%.")'))
local tipEnv = {tip = {}}
local renderTip = luau.load("return function(watch) " .. tipLine .. " end", {environment = tipEnv})()
for _, watch in { false, true } do
	renderTip(watch)
	assert(tipEnv.tip.Text == "물건을 돌려 살펴봐요.")
end
local tipStart = assert(source:find('tip.Text = "물건을 돌려 살펴봐요."', 1, true))
local tipEnd = assert(source:find('\n\t\t\tlocal function clue(', tipStart, true))
local summaryStart = assert(source:find("local function discoverySummary(s)", 1, true))
local summaryEnd = assert(source:find("\nrender = function()", summaryStart, true))
local summary = luau.load(source:sub(summaryStart, summaryEnd - 1) .. "\nreturn discoverySummary", {environment = {isWatch = function(s) return rules.itemId(s) == "pocketWatch" end}})()
local detailEnv = {tip = {}, Rules = rules, discoverySummary = summary, quotaBlocked = function() return false end}
local showDetail = luau.load("return function(watch, state) " .. source:sub(tipStart, tipEnd - 1) .. " end", {environment = detailEnv})()
local infoState = rules.newState(false)
showDetail(false, infoState)
assert(not detailEnv.tip.Text:find("표시 공개", 1, true) and not detailEnv.tip.Text:find("자국 공개", 1, true))
infoState.discovered.mark, infoState.discovered.repair = true, true
infoState.itemId = "pocketWatch"
showDetail(true, infoState)
assert(not detailEnv.tip.Text:find("희망 가격", 1, true))
assert(detailEnv.tip.Text:find("찾은 표시: 별", 1, true) == 1)
infoState.discovered.mark = false
showDetail(false, infoState)
assert(detailEnv.tip.Text:find("찾은 자국: 세 줄", 1, true) == 1)
local clueFirst = assert(source:find("local function clueInstruction(", 1, true))
local clueLast = assert(source:find("\nreflow = function()", clueFirst, true))
local clueInstruction = luau.load(source:sub(clueFirst, clueLast - 1) .. "\nreturn clueInstruction", {environment = {isWatch = function(s) return s.watch end}})()
for _, watch in { false, true } do
	for _, clue in { "mark", "repairs" } do
		for _, height in { 200, 260, 508, 568 } do
			local text = clueInstruction({watch = watch}, clue, height)
			assert(text:find("상하좌우로 밀어서 돌려봐요", 1, true))
			assert(text:find(clue == "mark" and (watch and "시계의 표시" or "뚜껑의 표시") or "수선 자국", 1, true))
			assert((text:find("옆 여백", 1, true) ~= nil) == (height < 280))
		end
	end
end
local fitFirst = assert(source:find("local function actionsFitWidth(", 1, true))
local fitLast = assert(source:find("\nreflow = function()", fitFirst, true))
local measuredWidth, injectedHeight = 0, 54
local nodes = {}
for _, label in { "표시 찾기", "자국 찾기", "가격 정하기 →", "● ◆ ●", "세 줄" } do
	table.insert(nodes, {Text = label, TextSize = 16, Font = "GothamBold", IsA = function(_, class) return class == "TextButton" end, GetAttribute = function() return false end})
end
local fitEnv = {
	actions = {GetChildren = function() return nodes end},
	TextService = {GetTextSize = function(_, _, _, _, bounds) measuredWidth = bounds.X return {Y = injectedHeight} end},
	Vector2 = {new = function(x, y) return {X = x, Y = y} end},
}
local actionsFitWidth = luau.load(source:sub(fitFirst, fitLast - 1) .. "\nreturn actionsFitWidth", {environment = fitEnv})()
assert(actionsFitWidth(700))
assert(math.abs(measuredWidth - (700 * 0.44 * 0.31 - 14)) < 0.001)
injectedHeight = 55
assert(not actionsFitWidth(700))
assert(not (require("../src/shared/CurioLayout").useSideBySide(700, 342, true) and actionsFitWidth(700)))
-- Exercise the actual resize callback after a manually scrolled landscape view.
local layoutModule = require("../src/shared/CurioLayout")
local resizeStart = assert(source:find('stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
local resizeEnd = assert(source:find('\nstage:GetPropertyChangedSignal("CanvasPosition")', resizeStart, true))
local resizeCallback
local resizeStage = {Visible = true, AbsoluteSize = {Y = 278}, CanvasPosition = {Y = 74}}
function resizeStage:GetPropertyChangedSignal(name)
	assert(name == "AbsoluteSize")
	return {Connect = function(_, fn) resizeCallback = fn end}
end
local resizeEnv = {
	stage = resizeStage, Layout = layoutModule, GuiService = {},
	positions = layoutModule.vertical(342, 42, 80, true, true, false, 40, true), lastViewportHeight = 342,
	viewScrollRevision = 0, scrollRevision = 1, pending = false, recovering = false,
	speech = {TextSize = 16, Font = "GothamBold"},
	TextService = {GetTextSize = function() return {Y = 20} end},
	Vector2 = {new = function(x, y) return {X = x, Y = y} end},
}
resizeEnv.reflow = function() resizeEnv.positions = layoutModule.vertical(278, 42, 80, true, true, false, 40, true) end
local setResizeBusy = luau.load(source:sub(resizeStart, resizeEnd - 1) .. "\nreturn function(p, r, manual) pending = p recovering = r if manual ~= nil then viewScrollRevision = manual and 0 or scrollRevision end end", {environment = resizeEnv})()
resizeCallback()
assert(resizeStage.CanvasPosition.Y == 62)
resizeStage.CanvasPosition.Y = 150
resizeCallback()
assert(resizeStage.CanvasPosition.Y == 150)
resizeStage.CanvasPosition.Y = 74
setResizeBusy(true, false)
resizeCallback()
assert(resizeStage.CanvasPosition.Y == 74)
setResizeBusy(false, true)
resizeCallback()
assert(resizeStage.CanvasPosition.Y == 74)
for _, busy in { {true, false}, {false, true} } do
	resizeStage.CanvasPosition.Y = 74
	setResizeBusy(busy[1], busy[2], false)
	resizeCallback()
	assert(resizeStage.CanvasPosition.Y == 74, "resize while waiting must not refocus automatically")
end
setResizeBusy(false, false, false)
resizeCallback()
assert(resizeStage.CanvasPosition.Y ~= 74, "automatic refocus resumes after waiting")
-- A resize restores the initial item only when the user has not scrolled or selected a control.
local function compactResize(manual, busy, focused)
	local callback
	local compactStage = {Visible = true, AbsoluteSize = {Y = 196}, CanvasPosition = {Y = 312}}
	function compactStage:GetPropertyChangedSignal() return {Connect = function(_, fn) callback = fn end} end
	local p = layoutModule.vertical(196, 42, 80, true, true, false, 40, false, 772)
	local env = {stage = compactStage, Layout = layoutModule, positions = p, lastViewportHeight = 342,
		GuiService = {SelectedObject = focused and {IsDescendantOf = function() return false end} or nil}, selectedClue = nil,
		viewScrollRevision = 0, scrollRevision = manual and 1 or 0, pending = busy, recovering = false,
		reflow = function() end, speech = {TextSize = 16, Font = "GothamBold"},
		TextService = {GetTextSize = function() return {Y = 20} end},
		Vector2 = {zero = {X = 0, Y = 0}, new = function(x, y) return {X = x, Y = y} end}}
	luau.load(source:sub(resizeStart, resizeEnd - 1), {environment = env})()
	callback()
	return compactStage.CanvasPosition.Y
end
assert(compactResize(false, false, false) == 0)
assert(compactResize(true, false, false) == 312)
assert(compactResize(false, true, false) == 312)
assert(compactResize(false, false, true) == 312)
local function signal()
	local result = {}
	function result:Connect(fn) self.fn = fn end
	function result:fire(...) if self.fn then self.fn(...) end end
	return result
end
local began, changed, ended, lost = signal(), signal(), signal(), signal()
local preview = {InputBegan = began, Visible = true, AbsolutePosition = {X = 20, Y = 20}, AbsoluteSize = {X = 100, Y = 100}}
local stage = {Visible = true, ScrollingEnabled = true, AbsolutePosition = {X = 0, Y = 0}, AbsoluteSize = {X = 140, Y = 100}}
local service = {InputChanged = changed, InputEnded = ended, WindowFocusReleased = lost}
local types = {MouseButton1 = "button", MouseMovement = "move", Touch = "touch"}
local pivot = roblox.CFrame.new(2, 3, 4)
local model = {}
function model:GetPivot() return pivot end
function model:PivotTo(value) pivot = value end
local refits = 0
local env = {PreviewDrag = Drag, preview = preview, stage = stage, UserInputService = service,
	Enum = {UserInputType = types, UserInputState = {Cancel = "cancel"}},
	model = model, previewCamera = {CFrame = roblox.CFrame.new()}, CFrame = roblox.CFrame, fitPreviewCamera = function() refits += 1 end}
local first = assert(source:find("local drag = PreviewDrag.new()", 1, true))
local last = assert(source:find("\nlocal rotationEntryName", first, true))
luau.load(source:sub(first, last - 1), {environment = env})()
local outside = {UserInputType = types.Touch, Position = {X = 130, Y = 30}}
began:fire(outside)
assert(stage.ScrollingEnabled)
local touch = {UserInputType = types.Touch, Position = {X = 30, Y = 30}}
began:fire(touch)
assert(not stage.ScrollingEnabled)
local other = {UserInputType = types.Touch, Position = {X = 50, Y = 50}}
began:fire(other)
changed:fire(other)
assert(pivot == roblox.CFrame.new(2, 3, 4))
touch.Position = {X = 30, Y = 50}
changed:fire(touch)
assert(pivot.Position == roblox.Vector3.new(2, 3, 4) and pivot ~= roblox.CFrame.new(2, 3, 4))
assert(refits == 1, "dragging refits the rotated model")
local afterVertical = pivot
touch.Position = {X = 50, Y = 50}
changed:fire(touch)
assert(pivot ~= afterVertical)
touch.Position = {X = 50, Y = 101} -- clipped by the scrolling viewport
changed:fire(touch)
assert(not stage.ScrollingEnabled)
local afterExit = pivot
touch.Position = {X = 60, Y = 60}
changed:fire(touch)
assert(pivot ~= afterExit)
ended:fire(touch)
assert(stage.ScrollingEnabled)
began:fire(touch)
touch.UserInputState = "cancel"
changed:fire(touch)
assert(stage.ScrollingEnabled)
touch.UserInputState = nil
began:fire(touch)
ended:fire(touch)
assert(stage.ScrollingEnabled)
local mouse = {UserInputType = types.MouseButton1, Position = {X = 30, Y = 30}}
began:fire(mouse)
changed:fire({UserInputType = types.MouseMovement, Position = {X = 45, Y = 45}})
assert(not stage.ScrollingEnabled and pivot ~= afterExit)
local beforeOutsideMouse = pivot
changed:fire({UserInputType = types.MouseMovement, Position = {X = 190, Y = 150}})
assert(not stage.ScrollingEnabled and pivot ~= beforeOutsideMouse)
lost:fire()
assert(stage.ScrollingEnabled)

-- Repeated short drags cross a full revolution on each screen axis.
pivot = roblox.CFrame.new(2, 3, 4)
for axis = 1, 2 do
	local start = pivot
	for _ = 1, 12 do
		local pointer = {UserInputType = types.Touch, Position = {X = 25, Y = 25}}
		began:fire(pointer)
		pointer.Position = axis == 1 and {X = 85, Y = 25} or {X = 25, Y = 85}
		changed:fire(pointer)
		ended:fire(pointer)
	end
	assert((pivot.LookVector - start.LookVector).Magnitude < 0.0001)
	assert((pivot.UpVector - start.UpVector).Magnitude < 0.0001)
	assert((pivot.Position - start.Position).Magnitude < 0.0001)
end
stage.ScrollingEnabled = false
began:fire(mouse)
ended:fire(mouse)
assert(not stage.ScrollingEnabled)
stage.ScrollingEnabled = true

-- The confirmed item changes the actual model parent without sharing the previous preview.
local renderStart = assert(source:find("render = function()", 1, true))
local modelStart = assert(source:find("local watch = isWatch(state)", renderStart, true))
local modelEnd = assert(source:find("\n\tfor _, mark in watch and watchRepairMarks", modelStart, true))
local musicModel, watchModel, itemViewport = {}, {}, {}
local modelEnv = {musicModel = musicModel, watchModel = watchModel, preview = itemViewport, figma = {previewWorld = itemViewport}, stage = {Visible = true}, updateCounter = function() end,
	isWatch = function(s) return s.itemId == "pocketWatch" end, fitPreviewCamera = function() end}
local selectModel = luau.load("return function(state) " .. source:sub(modelStart, modelEnd - 1)
	.. "\nreturn model end", {environment = modelEnv})()
for _, item in {"musicBox", "pocketWatch", "musicBox"} do
	local current = selectModel({itemId = item})
	assert(current == (item == "pocketWatch" and watchModel or musicModel))
	assert(current.Parent == itemViewport)
	assert((current == watchModel and musicModel or watchModel).Parent == nil)
end

-- Physical clues are hidden until the corresponding tool is selected, then
-- remain visible only while selected or after a confirmed discovery.
local clueFirst = assert(source:find("\tfor _, mark in watch and watchRepairMarks", renderStart, true))
local clueLast = assert(source:find("\n\tfound.Visible", clueFirst, true))
for _, item in {"musicBox", "pocketWatch"} do
	for _, selected in {"none", "mark", "repair"} do
		for _, discovered in {{mark = false, repair = false}, {mark = true, repair = true}} do
			local musicMarks, watchMarks = {{}, {}, {}}, {{}, {}, {}, {}, {}}
			local musicRepairs, watchRepairs = {{}, {}, {}}, {{}, {}, {}}
			local env = {watch = item == "pocketWatch", state = {phase = "inspect", discovered = discovered}, selectedClue = selected, figma = {watchMarkTarget = {}, musicMarkTarget = {}},
				visualMarks = {music = musicMarks, watch = watchMarks}, musicRepairMarks = musicRepairs, watchRepairMarks = watchRepairs}
			luau.load(source:sub(clueFirst, clueLast - 1), {environment = env})()
			local marks, repairs = env.watch and watchMarks or musicMarks, env.watch and watchRepairs or musicRepairs
			for _, mark in marks do assert(mark.Transparency == ((discovered.mark or selected == "mark") and 0 or 1)) end
			for _, mark in repairs do assert(mark.Transparency == ((discovered.repair or selected == "repair") and 0 or 1)) end
		end
	end
end

local drag = Drag.new()
for _ = 1, 8 do
	assert(drag:begin(touch, 0, 0))
	local dx, dy = drag:move(touch, 180, 180, true)
	assert(dx == 180 and dy == 180)
	assert(drag:finish(touch))
end

local selectionStart = assert(source:find("node.SelectionGained:Connect(function(direction)", 1, true))
local selectionEnd = assert(source:find("\n\treturn node", selectionStart, true))
local selectedCallback
local scrollStage = {Visible = true, AbsolutePosition = {Y = 60}, AbsoluteSize = {Y = 260}, CanvasPosition = {Y = 0}, CanvasSize = {Y = {Offset = 800}}}
local selectedNode = {AbsolutePosition = {Y = 460}, AbsoluteSize = {Y = 44}, SelectionGained = {Connect = function(_, fn) selectedCallback = fn end}, IsDescendantOf = function() return true end}
luau.load(source:sub(selectionStart, selectionEnd - 1), {environment = {node = selectedNode, stage = scrollStage, Vector2 = {new = function(x, y) return {X = x, Y = y} end}}})()
selectedCallback()
assert(scrollStage.CanvasPosition.Y == 184)
scrollStage.Visible = false
selectedNode.AbsolutePosition.Y = 760
selectedCallback()
assert(scrollStage.CanvasPosition.Y == 184)

local focusStart = assert(source:find("restoredAction = function(", 1, true))
local focusEnd = assert(source:find("\nrender = function()", focusStart, true))
local restoredAction = luau.load(source:sub(focusStart, focusEnd - 1) .. "\nreturn restoredAction")()
local offerUp = {Active = true, Selectable = true, GetAttribute = function() return false end}
local answer = {Active = true, Selectable = true, GetAttribute = function() return false end}
local actionFrame = {FindFirstChild = function(_, name) return ({OfferUp = offerUp, Answer1 = answer})[name] end}
assert(restoredAction(actionFrame, "OfferUp", nil, nil) == offerUp)
assert(restoredAction(actionFrame, "MarkTool", nil, "mark") == answer)
assert(restoredAction(actionFrame, "RepairTool", nil, "repair") == answer)
assert(restoredAction(actionFrame, "Answer1", "mark", "repair") == nil)
offerUp.Selectable = false
assert(restoredAction(actionFrame, "OfferUp", nil, nil) == nil)

-- Exercise the actual open/close function with a reversible camera and controls.
local camera = {CameraType = "custom", CameraSubject = "subject", CFrame = roblox.CFrame.new(5, 6, 7)}
local oldFrame = camera.CFrame
local controls = {enabled = true}
function controls:Disable() self.enabled = false end
function controls:Enable() self.enabled = true end
local prompt = {Enabled = true}
local openStage = {Visible = false}
local playerList = true
local counterCalls = {}
local character, avatarPart = {}, {Parent = true, LocalTransparencyModifier = 0.25}
local recoverySelection = {}
local openEnv = {
	stopDrag = function() end, viewEpoch = 0, stage = openStage, close = {}, start = {}, intro = {}, GuiService = {}, recoveryNotice = recoverySelection,
	figma = {canTradePreview = function() return true end},
	arrival = {isActive = function() return false end},
	updateCounter = function(watch, hidden, finished) table.insert(counterCalls, {watch = watch, hidden = hidden, finished = finished}) end,
	isWatch = function(state) return state and state.itemId == "pocketWatch" end,
	state = {phase = "inspect", itemId = "musicBox"}, updateHeaderNotice = function() end,
	Vector2 = {zero = {X = 0, Y = 0}}, Vector3 = roblox.Vector3, CFrame = roblox.CFrame,
	task = {defer = function() end}, player = {Character = character}, avatarTransparency = {},
	inspectPrompt = prompt, controls = controls, workspace = {CurrentCamera = camera},
	Enum = {CameraType = {Scriptable = "scriptable"}, CoreGuiType = {PlayerList = "playerlist"}},
	StarterGui = {GetCoreGuiEnabled = function() return playerList end, SetCoreGuiEnabled = function(_, _, value) playerList = value end},
	TweenInfo = {new = function() return {} end},
	TweenService = {Create = function(_, target, _, goal)
		return {Play = function() target.CFrame = goal.CFrame end, Cancel = function() end}
	end},
}
openEnv.watchCharacter = function(value)
	assert(value == character)
	openEnv.avatarTransparency[avatarPart] = avatarPart.LocalTransparencyModifier
	avatarPart.LocalTransparencyModifier = 1
	openEnv.characterDescendantConnection = {Disconnect = function() end}
end
local openStart = assert(source:find("local function setOpen(open)", 1, true))
local openEnd = assert(source:find("\nlocal function enterAppraisal()", openStart, true))
local setOpen = luau.load(source:sub(openStart, openEnd - 1) .. "\nreturn setOpen", {environment = openEnv})()
for _ = 1, 2 do
	setOpen(true)
	assert(openStage.Visible and camera.CameraType == "scriptable" and camera.CFrame ~= oldFrame)
	assert(not controls.enabled and not prompt.Enabled and not playerList and avatarPart.LocalTransparencyModifier == 1)
	assert(counterCalls[#counterCalls].watch == false and counterCalls[#counterCalls].hidden == true)
	setOpen(false)
	assert(not openStage.Visible and camera.CameraType == "custom" and camera.CameraSubject == "subject" and camera.CFrame == oldFrame)
	assert(controls.enabled and prompt.Enabled and playerList and avatarPart.LocalTransparencyModifier == 0.25)
	assert(counterCalls[#counterCalls].watch == false and counterCalls[#counterCalls].hidden == false)
end
openEnv.state.itemId = "pocketWatch"
setOpen(true)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].hidden == true)
setOpen(false)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].hidden == false)
openEnv.state.phase = "negotiate"
setOpen(true)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].hidden == true)
setOpen(false)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].hidden == false)
openEnv.state.phase = "closed"
setOpen(true)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].finished == true)
setOpen(false)
openEnv.state.phase = "waiting"
setOpen(true)
assert(counterCalls[#counterCalls].finished == false)
setOpen(false)
setOpen(true)
openEnv.GuiService.SelectedObject = recoverySelection
setOpen(false)
assert(openEnv.GuiService.SelectedObject == nil, "closing the panel clears a hidden recovery notice")
local externalSelection = {IsDescendantOf = function() return false end}
setOpen(true)
openEnv.GuiService.SelectedObject = externalSelection
setOpen(false)
assert(openEnv.GuiService.SelectedObject == externalSelection, "closing the panel preserves external selection")
setOpen(true)
setOpen(true)
setOpen(false)
assert(camera.CameraType == "custom" and camera.CFrame == oldFrame, "repeated open must retain the original camera snapshot")
setOpen(true)
camera.CameraType, camera.CameraSubject = "custom", "external-subject"
camera.CFrame = roblox.CFrame.new(9, 8, 7)
setOpen(false)
assert(camera.CameraType == "custom" and camera.CameraSubject == "external-subject" and camera.CFrame == roblox.CFrame.new(9, 8, 7), "closing must not claim an externally changed camera")
camera.CameraType, camera.CameraSubject, camera.CFrame = "custom", "subject", oldFrame
camera.CameraType, camera.CameraSubject, camera.CFrame = "scriptable", "external-scriptable", roblox.CFrame.new(10, 11, 12)
setOpen(true)
assert(camera.CameraType == "scriptable" and camera.CameraSubject == "external-scriptable" and camera.CFrame == roblox.CFrame.new(10, 11, 12), "opening must not claim an external Scriptable camera")
setOpen(false)
assert(camera.CameraType == "scriptable" and camera.CameraSubject == "external-scriptable" and camera.CFrame == roblox.CFrame.new(10, 11, 12), "closing must not change an external Scriptable camera")
camera.CameraType, camera.CameraSubject, camera.CFrame = "custom", "subject", oldFrame
setOpen(true)
local replacement = {CameraType = "custom", CameraSubject = "external", CFrame = roblox.CFrame.new(1, 2, 3)}
openEnv.workspace.CurrentCamera = replacement
setOpen(false)
assert(replacement.CameraType == "custom" and replacement.CameraSubject == "external" and replacement.CFrame == roblox.CFrame.new(1, 2, 3), "closing must not take over a replacement camera")
openEnv.workspace.CurrentCamera = camera
-- Skip reaches the customer without sending a transaction; the next activation uses the server.
local entryStart = assert(source:find("local function enterAppraisal()", 1, true))
local entryEnd = assert(source:find("\nstart.Activated:Connect", entryStart, true))
local arrivalActive, arrivalFinishes, actionsSent = true, 0, {}
local entryEnv = {
	stage = {Visible = false}, state = {phase = "waiting"}, pending = false, recovering = false,
	arrival = {isActive = function() return arrivalActive end, finish = function() arrivalActive = false arrivalFinishes += 1 end},
	invoke = function(action) table.insert(actionsSent, action) end,
	setOpen = function() error("unexpected resume") end,
}
local activate = luau.load(source:sub(entryStart, entryEnd - 1) .. "\nreturn enterAppraisal", {environment = entryEnv})()
activate()
assert(arrivalFinishes == 1 and #actionsSent == 0)
activate()
assert(#actionsSent == 1 and actionsSent[1] == "start")
print("CurioPreview: input and open/close restoration passed")
