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
print("CurioPreview: pointer lifecycle, two axes and local counter visibility passed")
