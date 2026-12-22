-- Exercise the actual resize callback with deferred execution and camera doubles.
-- This cannot reproduce Studio's device emulator or its camera lifecycle.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find('viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()', 1, true))
local last = assert(source:find('\nfeedback = Instance.new', first, true))
local callback, queued
local camera = {CameraType = "scriptable", CFrame = roblox.CFrame.new(0, 6, -19.55)}
local owner = {camera = camera}
local stage = {Visible = true, CanvasPosition = {Y = 54}}
local cancelled = 0
local env = {
	viewportMeasure = {GetPropertyChangedSignal = function(_, property)
		assert(property == "AbsoluteSize")
		return {Connect = function(_, fn) callback = fn end}
	end},
	stage = stage, cameraState = owner, viewEpoch = 4, workspace = {CurrentCamera = camera},
	cameraTween = {Cancel = function() cancelled += 1 end},
	Enum = {CameraType = {Scriptable = "scriptable"}}, CFrame = roblox.CFrame, Vector3 = roblox.Vector3,
	task = {defer = function(fn) queued = fn end},
}
local setState = luau.load(source:sub(first, last - 1) .. [[
return function(epoch, currentOwner) viewEpoch = epoch cameraState = currentOwner end
]], {environment = env})()
callback() assert(queued) queued()
assert(math.abs(camera.CFrame.Position.Z + 9.2) < 0.0001 and cancelled == 1)
assert(stage.CanvasPosition.Y == 54, "resize must not change user scroll")
for _, change in {"closed", "epoch", "owner", "replacement", "cameraMode"} do
	env.stage.Visible = true setState(4, owner) env.workspace.CurrentCamera = camera camera.CameraType = "scriptable"
	camera.CFrame = roblox.CFrame.new(1, 2, -19.55)
	callback() assert(queued)
	if change == "closed" then env.stage.Visible = false
	elseif change == "epoch" then setState(5, owner)
	elseif change == "owner" then setState(4, {camera = camera})
	elseif change == "replacement" then env.workspace.CurrentCamera = {CameraType = "scriptable"}
	else camera.CameraType = "custom" end
	queued()
	assert(math.abs(camera.CFrame.Position.Z + 19.55) < 0.0001, change .. " must not move the camera")
end
print("CurioCameraResize: owned camera and stale resize guards passed with doubles")
