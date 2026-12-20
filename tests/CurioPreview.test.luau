-- Run the real input and counter-visibility code with isolated client doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Drag = require("../src/shared/CurioPreviewDrag")
local source = fs.readFile("src/client/CurioClient.client.luau")
local tipLine = assert(source:match('(tip%.Text = %(watch and [^\n]+)'))
local tipEnv = {tip = {}}
local renderTip = luau.load("return function(watch) " .. tipLine .. " end", {environment = tipEnv})()
for _, watch in { false, true } do
	renderTip(watch)
	assert(string.find(tipEnv.tip.Text, "상하좌우로 밀어서 돌려봐요", 1, true))
	assert(string.find(tipEnv.tip.Text, watch and "오래된 회중시계" or "오르골", 1, true))
end
local clueFirst = assert(source:find("local function clueInstruction(", 1, true))
local clueLast = assert(source:find("\nlocal function reflow()", clueFirst, true))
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
local fitLast = assert(source:find("\nlocal function reflow()", fitFirst, true))
local measuredWidth, injectedHeight = 0, 59
local nodes = {}
for _, label in { "표시 찾기", "자국 찾기", "가격 정하기 →", "● ◆ ●", "세 줄" } do
	table.insert(nodes, {Text = label, TextSize = 16, Font = "GothamBold", IsA = function(_, class) return class == "TextButton" end})
end
local fitEnv = {
	actions = {GetChildren = function() return nodes end},
	TextService = {GetTextSize = function(_, _, _, _, bounds) measuredWidth = bounds.X return {Y = injectedHeight} end},
	Vector2 = {new = function(x, y) return {X = x, Y = y} end},
}
local actionsFitWidth = luau.load(source:sub(fitFirst, fitLast - 1) .. "\nreturn actionsFitWidth", {environment = fitEnv})()
assert(actionsFitWidth(700))
assert(math.abs(measuredWidth - (700 * 0.44 * 0.31 - 14)) < 0.001)
injectedHeight = 61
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
	stage = resizeStage, Layout = layoutModule,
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
local env = {PreviewDrag = Drag, preview = preview, stage = stage, UserInputService = service,
	Enum = {UserInputType = types, UserInputState = {Cancel = "cancel"}},
	model = model, previewCamera = {CFrame = roblox.CFrame.new()}, CFrame = roblox.CFrame}
local first = assert(source:find("local drag = PreviewDrag.new()", 1, true))
local last = assert(source:find("\nlocal tip =", first, true))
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

local drag = Drag.new()
for _ = 1, 8 do
	assert(drag:begin(touch, 0, 0))
	local dx, dy = drag:move(touch, 180, 180, true)
	assert(dx == 180 and dy == 180)
	assert(drag:finish(touch))
end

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
local openEnv = {
	stopDrag = function() end, viewEpoch = 0, stage = openStage, close = {}, start = {}, intro = {},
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
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].hidden == false)
setOpen(false)
openEnv.state.phase = "closed"
setOpen(true)
assert(counterCalls[#counterCalls].watch == true and counterCalls[#counterCalls].finished == true)
setOpen(false)
openEnv.state.phase = "waiting"
setOpen(true)
assert(counterCalls[#counterCalls].finished == false)
setOpen(false)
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
