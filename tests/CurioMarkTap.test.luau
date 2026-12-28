local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Drag = require("../src/shared/CurioPreviewDrag")
local V, C = roblox.Vector3, roblox.CFrame
local camera = {CFrame = C.new(0, 0, 10), FieldOfView = 50}
local size = {X = 320, Y = 200}
local target = {Position = V.new(0, 0, 0)}
local surface, occluder = {}, {}
local firstHit, secondHit = target, surface
local calls = 0
local world = {Raycast = function(_, origin, direction)
    calls += 1
    if calls % 2 == 1 then return firstHit and {Instance = firstHit} or nil end
    return secondHit and {Instance = secondHit} or nil
end}
local function hit(x, y, normal)
    calls = 0
    return Drag.contains(camera, size, world, target, surface, normal or V.new(0, 0, 1), x, y)
end
assert(hit(160, 100))
assert(hit(182, 100))
assert(not hit(183, 100))
assert(not Drag.contains(camera, size, world, target, surface, V.new(0, 0, 1), 160, 100,
	{left = 161, right = 320, top = 0, bottom = 200}), "clipped target must not activate")
assert(not hit(160, 100, V.new(0, 0, -1)))
firstHit = occluder assert(not hit(160, 100))
firstHit, secondHit = target, occluder assert(not hit(160, 100))
secondHit = nil assert(not hit(160, 100))
secondHit = target assert(hit(160, 100))
local rotated = C.Angles(0, math.rad(35), 0)
assert(hit(160, 100, rotated:VectorToWorldSpace(V.new(0, 0, 1))))

local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local drag = PreviewDrag.new()", 1, true))
local last = assert(source:find("\nlocal rotationEntryName", first, true))
local function signal() return {Connect = function(self, fn) self.fn = fn end, fire = function(self, ...) self.fn(...) end} end
local began, changed, ended, lost = signal(), signal(), signal(), signal()
local stage = {Visible = true, ScrollingEnabled = true, AbsolutePosition = {X = 0, Y = 0}, AbsoluteSize = {X = 200, Y = 200}}
local preview = {Visible = true, InputBegan = began, AbsolutePosition = {X = 20, Y = 20}, AbsoluteSize = {X = 160, Y = 160}}
local count = 0
local env = {PreviewDrag = Drag, stage = stage, preview = preview, UserInputService = {InputChanged = changed, InputEnded = ended, WindowFocusReleased = lost},
	Enum = {UserInputType = {MouseButton1 = "mouse", MouseMovement = "move", Touch = "touch"}, UserInputState = {Cancel = "cancel"}},
	model = {GetPivot = function() return C.new() end, PivotTo = function() end}, previewCamera = {CFrame = C.new()}, CFrame = C,
	fitPreviewCamera = function() end, figma = {openMarkFromPreview = function() count += 1 end}}
luau.load(source:sub(first, last - 1), {environment = env})()
local function tap(start, finish, cancel)
	local input = {UserInputType = "touch", Position = start}
	began:fire(input)
	input.Position = finish
	if cancel then input.UserInputState = "cancel" changed:fire(input) end
	ended:fire(input)
end
tap({X = 30, Y = 30}, {X = 38, Y = 30})
assert(count == 1 and stage.ScrollingEnabled)
tap({X = 30, Y = 30}, {X = 39, Y = 30})
tap({X = 21, Y = 30}, {X = 19, Y = 30})
tap({X = 30, Y = 30}, {X = 30, Y = 30}, true)
assert(count == 1 and stage.ScrollingEnabled)
local input = {UserInputType = "touch", Position = {X = 30, Y = 30}}
began:fire(input) input.Position = {X = 45, Y = 30} changed:fire(input)
input.Position = {X = 30, Y = 30} changed:fire(input) ended:fire(input)
assert(count == 1 and stage.ScrollingEnabled, "a drag returning to its origin is not a tap")
tap({X = 30, Y = 30}, {X = 30, Y = 30})
assert(count == 2)
began:fire(input) lost:fire() ended:fire(input)
assert(count == 2 and stage.ScrollingEnabled)

local callbackStart = assert(source:find("figma.openMarkFromPreview = function(position)", 1, true))
local callbackEnd = assert(source:find("\nend", callbackStart, true))
local marked = {Position = V.new(0, 0, 0), CFrame = C.new()}
firstHit, secondHit = marked, surface
local selected = {phase = "inspect", discovered = {mark = false}}
local renders, focuses = 0, 0
local cbEnv = {stage = stage, preview = preview, state = selected, isWatch = function(s) return s.itemId == "pocketWatch" end,
	figma = {musicMarkTarget = marked, watchMarkTarget = marked, previewWorld = world}, model = {FindFirstChild = function() return surface end}, previewCamera = camera, PreviewDrag = Drag,
	render = function() renders += 1 end, focusContent = function() focuses += 1 end}
local open, set = luau.load(source:sub(callbackStart, callbackEnd + 3) .. "\nreturn figma.openMarkFromPreview, function(p, r, h, c) pending, recovering, helpReading, selectedClue = p, r, h, c end", {environment = cbEnv})()
for _, item in {"musicBox", "pocketWatch"} do
	selected.itemId = item
	-- Music marks face up, watch marks face forward.
	marked.CFrame = item == "musicBox" and C.Angles(math.rad(90), 0, 0) or C.new()
	set(false, false, false, nil)
	open({X = 100, Y = 100})
	assert(renders > 0 and renders == focuses)
	local n = renders
	open({X = 100, Y = 100})
	set(true, false, false, nil) open({X = 100, Y = 100})
	set(false, true, false, nil) open({X = 100, Y = 100})
	set(false, false, true, nil) open({X = 100, Y = 100})
	selected.discovered.mark = true set(false, false, false, nil) open({X = 100, Y = 100})
	assert(renders == n)
	selected.discovered.mark = false
end
print("CurioMarkTap: projected targets, gesture boundaries and guards passed")
