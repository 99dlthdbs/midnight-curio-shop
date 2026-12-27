local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(string.find(source, "local counterMusicBox, counterAdded, counterRemoving", 1, true))
local last = assert(string.find(source, "\nlocal previewCamera =", first, true))

local function signal()
	local slots = {}
	return {
		Connect = function(_, callback)
			local slot = {active = true, callback = callback}
			table.insert(slots, slot)
			return {Disconnect = function() slot.active = false end}
		end,
		fire = function(_, value)
			for _, slot in slots do if slot.active then slot.callback(value) end end
		end,
		count = function()
			local count = 0
			for _, slot in slots do if slot.active then count += 1 end end
			return count
		end,
		first = function()
			for _, slot in slots do if slot.active then return slot.callback end end
		end,
	}
end
local function part(value)
	return {
		LocalTransparencyModifier = value,
		IsA = function(_, name) return name == "BasePart" end,
		IsDescendantOf = function(self, model) return self.owner == model end,
	}
end
local function model()
	local object = {Name = "MusicBox", DescendantAdded = signal(), DescendantRemoving = signal(), parts = {}}
	function object:GetDescendants() return table.clone(self.parts) end
	function object:add(node)
		node.owner = self
		table.insert(self.parts, node)
		self.DescendantAdded:fire(node)
	end
	function object:remove(node)
		self.DescendantRemoving:fire(node)
		for index, item in self.parts do if item == node then table.remove(self.parts, index) break end end
		node.owner = nil
	end
	return object
end
local function client()
	local deferred = {}
	local refreshCalls = 0
	local workspace = {ChildAdded = signal(), ChildRemoved = signal()}
	function workspace:FindFirstChild(name) assert(name == "MusicBox") return self.current end
	function workspace:add(object) self.current = object self.ChildAdded:fire(object) end
	function workspace:remove() local old = self.current self.current = nil self.ChildRemoved:fire(old) end
	local watch = {Destroy = function(self) self.destroyed = true self.Parent = nil end}
	local gui = {Destroying = signal(), AncestryChanged = signal(), Parent = {}}
	local script = {Destroying = signal(), AncestryChanged = signal(), Parent = {}}
	local env = {
		workspace = workspace, counterWatch = watch, gui = gui, script = script,
		task = {defer = function(fn) table.insert(deferred, fn) end},
		requestDisplayRefresh = function() refreshCalls += 1 end,
	}
	local update = luau.load(string.sub(source, first, last - 1) .. "\nreturn updateCounter", {environment = env})()
	local function flush()
		local pending = deferred
		deferred = {}
		for _, fn in pending do fn() end
	end
	return {workspace = workspace, watch = watch, gui = gui, script = script, update = update, flush = flush,
		refreshCalls = function() return refreshCalls end}
end

local one, two = client(), client()
local secondBox, secondPart = model(), part(0.8)
secondBox:add(secondPart)
two.workspace:add(secondBox)
one.update(false, true)
local firstBox = model()
one.workspace:add(firstBox)
assert(one.refreshCalls() == 1)
local firstPart, latePart = part(0.4), part(0.7)
firstBox:add(firstPart)
firstBox:add(latePart)
assert(one.refreshCalls() == 3)
assert(firstPart.LocalTransparencyModifier == 1 and latePart.LocalTransparencyModifier == 1)
assert(secondPart.LocalTransparencyModifier == 0.8)
firstBox:remove(latePart)
one.flush()
assert(latePart.LocalTransparencyModifier == 0.7)
one.update(false, false)
assert(firstPart.LocalTransparencyModifier == 0.4)
one.update(false, true)
one.update(true, false)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == one.workspace)
one.update(true, true)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == nil)
one.update(true, false)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == one.workspace)
one.update(false, false)
assert(firstPart.LocalTransparencyModifier == 0.4 and one.watch.Parent == nil)
one.update(false, false, true)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == nil)
one.update(true, false, true)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == nil)
one.update(true, false, false)
assert(firstPart.LocalTransparencyModifier == 1 and one.watch.Parent == one.workspace)
one.update(false, false, false)
assert(firstPart.LocalTransparencyModifier == 0.4 and one.watch.Parent == nil)

one.update(false, true)
local staleAdded = firstBox.DescendantAdded:first()
one.workspace:remove()
assert(firstPart.LocalTransparencyModifier == 0.4)
assert(firstBox.DescendantAdded:count() == 0 and firstBox.DescendantRemoving:count() == 0)
local replacement, replacementPart = model(), part(0.25)
replacement:add(replacementPart)
one.workspace:add(replacement)
assert(replacementPart.LocalTransparencyModifier == 1)
assert(one.refreshCalls() >= 5)
local stalePart = part(0.55)
stalePart.owner = firstBox
staleAdded(stalePart)
assert(stalePart.LocalTransparencyModifier == 0.55)
one.update(false, false)
assert(replacementPart.LocalTransparencyModifier == 0.25)
one.update(false, true)
local moved = part(0.6)
replacement:add(moved)
replacement:remove(moved)
replacement:add(moved)
one.flush()
assert(moved.LocalTransparencyModifier == 1)
one.gui.Destroying:fire()
assert(replacementPart.LocalTransparencyModifier == 0.25 and moved.LocalTransparencyModifier == 0.6)
assert(replacement.DescendantAdded:count() == 0 and replacement.DescendantRemoving:count() == 0)
assert(one.workspace.ChildAdded:count() == 0 and one.workspace.ChildRemoved:count() == 0)
assert(one.gui.Destroying:count() == 0 and one.script.Destroying:count() == 0)
assert(one.gui.AncestryChanged:count() == 0 and one.script.AncestryChanged:count() == 0)
assert(one.watch.destroyed and secondPart.LocalTransparencyModifier == 0.8)
one.script.Destroying:fire()
one.update(true, false)
assert(one.watch.Parent == nil and secondPart.LocalTransparencyModifier == 0.8)
two.update(false, true)
assert(secondPart.LocalTransparencyModifier == 1)
two.script.Destroying:fire()
assert(secondPart.LocalTransparencyModifier == 0.8 and two.watch.destroyed)
assert(two.workspace.ChildAdded:count() == 0 and two.workspace.ChildRemoved:count() == 0)
two.gui.Destroying:fire()
local three = client()
local thirdBox, thirdPart = model(), part(0.35)
thirdBox:add(thirdPart)
three.workspace:add(thirdBox)
three.update(false, true)
three.gui.Parent = nil
three.gui.AncestryChanged:fire()
assert(thirdPart.LocalTransparencyModifier == 0.35 and three.watch.destroyed)
assert(three.workspace.ChildAdded:count() == 0 and three.workspace.ChildRemoved:count() == 0)

assert(string.find(source, 'updateCounter(isWatch(state), open and state and (state.phase == "inspect" or (figma and figma.canTradePreview', 1, true))
assert(string.find(source, 'updateCounter(watch, stage.Visible and (state.phase == "inspect" or (figma and figma.canTradePreview', 1, true))
print("CurioCounter: restore, late creation, replacement, local isolation and cleanup passed")
