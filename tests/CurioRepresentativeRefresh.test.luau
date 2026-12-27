local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "local displayRefreshQueued = false", 1, true))
local last = assert(string.find(source, "\nrequestDisplayRefresh()\n", first, true))
local pending, updates = {}, 0
local workspace = {}
function workspace:FindFirstChild(name) assert(name == "MusicBox") return self.original end
local function original(name, count)
	return {Clone = function()
		local replica = {source = name, parts = {}}
		for _ = 1, count do
			table.insert(replica.parts, {LocalTransparencyModifier = 0.7, IsA = function(_, kind) return kind == "BasePart" end})
		end
		function replica:GetDescendants() return self.parts end
		function replica:PivotTo(value) self.position = value end
		function replica:Destroy() self.destroyed = true end
		return replica
	end}
end
local env = {
	workspace = workspace, counterDisposed = false,
	task = {defer = function(fn) table.insert(pending, fn) end},
	updateDisplay = function() updates += 1 end,
	CFrame = roblox.CFrame,
	Vector3 = roblox.Vector3,
	Instance = {new = function(className) assert(className == "Part") return {} end},
	Enum = {Material = {Wood = "wood"}}, palette = {wood = "brown"},
}
local request, current, dispose = luau.load(string.sub(source, first, last - 1) .. "\n" .. [[
return requestDisplayRefresh, function() return displayModel end, function() counterDisposed = true end
]], {environment = env})()
local function flush()
	local callbacks = pending
	pending = {}
	for _, callback in callbacks do callback() end
end
request()
flush()
assert(current() == nil and updates == 1)
workspace.original = original("first", 1)
request()
request()
assert(#pending == 1)
flush()
local firstModel = current()
assert(firstModel.source == "first" and #firstModel.parts == 1 and updates == 2)
assert(firstModel.parts[1].LocalTransparencyModifier == 0 and not firstModel.parts[1].CanCollide)
workspace.original = original("late-part", 2)
request()
flush()
local secondModel = current()
assert(firstModel.destroyed and secondModel.source == "late-part" and #secondModel.parts == 2)
workspace.original = original("replacement", 3)
request()
flush()
local thirdModel = current()
assert(secondModel.destroyed and thirdModel.source == "replacement" and #thirdModel.parts == 3)
workspace.original = nil
request()
flush()
assert(thirdModel.destroyed and current() == nil)
workspace.original = original("after-disposal", 1)
request()
dispose()
flush()
assert(current() == nil)
print("CurioRepresentative: late parts, replacement, removal and cleanup passed")
