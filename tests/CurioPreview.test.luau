-- Run the real input and counter-visibility code with isolated client doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Drag = require("../src/shared/CurioPreviewDrag")
local source = fs.readFile("src/client/CurioClient.client.luau")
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
assert(stage.ScrollingEnabled)
local afterExit = pivot
touch.Position = {X = 60, Y = 60}
changed:fire(touch)
assert(pivot == afterExit)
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

local musicPart = {Parent = true, LocalTransparencyModifier = 0.35}
local watchPart = {Parent = true, LocalTransparencyModifier = 0}
function musicPart:IsA(kind) return kind == "BasePart" end
watchPart.IsA = musicPart.IsA
local music = {GetDescendants = function() return {musicPart} end}
local watch = {GetDescendants = function() return {watchPart} end}
local objects = {MusicBox = music, PersonalPocketWatch = watch}
local added = signal()
local workspace = {DescendantAdded = added, FindFirstChild = function(_, name) return objects[name] end}
local visibilityStart = assert(source:find("local counterTransparency = {}", 1, true))
local visibilityEnd = assert(source:find("\nworkspace.DescendantAdded:Connect", visibilityStart, true))
local visibility = luau.load(source:sub(visibilityStart, visibilityEnd - 1) .. "\nreturn syncCounterVisibility", {environment = {workspace = workspace, stage = stage, preview = preview}})()
visibility()
assert(musicPart.LocalTransparencyModifier == 1 and watchPart.LocalTransparencyModifier == 1)
visibility() -- repeated render must not overwrite saved modifiers
stage.Visible = false
visibility()
assert(musicPart.LocalTransparencyModifier == 0.35 and watchPart.LocalTransparencyModifier == 0)
stage.Visible = true
visibility()
preview.Visible = false
visibility()
assert(musicPart.LocalTransparencyModifier == 0.35 and watchPart.LocalTransparencyModifier == 0)

-- Exercise the actual PR item update and visibility functions in render order.
local counterWatch = {Parent = nil, GetDescendants = function() return {watchPart} end}
workspace.FindFirstChild = function(_, name)
	if name == "MusicBox" then return music end
	if name == "PersonalPocketWatch" and counterWatch.Parent then return counterWatch end
end
local updateStart = assert(source:find("local counterMusicBox\n", 1, true))
local updateEnd = assert(source:find("\nlocal previewCamera", updateStart, true))
local integrationSource = source:sub(updateStart, updateEnd - 1) .. "\n" .. source:sub(visibilityStart, visibilityEnd - 1)
	.. "\nreturn updateCounter, restoreCounterVisibility, syncCounterVisibility"
local updateCounter, restoreCounter, syncCounter = luau.load(integrationSource, {
	environment = {workspace = workspace, counterWatch = counterWatch, stage = stage, preview = preview},
})()
local renderStart = assert(source:find("render = function()", 1, true))
local restoreAt = assert(source:find("restoreCounterVisibility()", renderStart, true))
local updateAt = assert(source:find("updateCounter(watch)", renderStart, true))
local syncAt = assert(source:find("syncCounterVisibility()", updateAt, true))
assert(restoreAt < updateAt and updateAt < syncAt)
preview.Visible, stage.Visible = true, true
musicPart.LocalTransparencyModifier, watchPart.LocalTransparencyModifier = 0, 0
syncCounter()
restoreCounter(); updateCounter(true); syncCounter()
assert(musicPart.LocalTransparencyModifier == 1 and watchPart.LocalTransparencyModifier == 1)
stage.Visible = false; syncCounter()
assert(musicPart.LocalTransparencyModifier == 1 and watchPart.LocalTransparencyModifier == 0)
stage.Visible = true; syncCounter()
restoreCounter(); updateCounter(false); syncCounter()
assert(musicPart.LocalTransparencyModifier == 1 and counterWatch.Parent == nil)
stage.Visible = false; syncCounter()
assert(musicPart.LocalTransparencyModifier == 0 and watchPart.LocalTransparencyModifier == 0)
stage.Visible = true; syncCounter()
stage.Visible = false; syncCounter()
assert(musicPart.LocalTransparencyModifier == 0)

-- Exercise the actual open/close function with a reversible camera and controls.
local camera = {CameraType = "custom", CameraSubject = "subject", CFrame = roblox.CFrame.new(5, 6, 7)}
local oldFrame = camera.CFrame
local controls = {enabled = true}
function controls:Disable() self.enabled = false end
function controls:Enable() self.enabled = true end
local prompt = {Enabled = true}
local openStage = {Visible = false}
local playerList = true
local character, avatarPart = {}, {Parent = true, LocalTransparencyModifier = 0.25}
local openEnv = {
	stopDrag = function() end, viewEpoch = 0, stage = openStage, close = {}, start = {}, intro = {},
	syncCounterVisibility = function() end, updateHeaderNotice = function() end,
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
	setOpen(false)
	assert(not openStage.Visible and camera.CameraType == "custom" and camera.CameraSubject == "subject" and camera.CFrame == oldFrame)
	assert(controls.enabled and prompt.Enabled and playerList and avatarPart.LocalTransparencyModifier == 0.25)
end
print("CurioPreview: input, item visibility and open/close restoration passed")
