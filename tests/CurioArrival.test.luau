local Arrival = require("../src/shared/CurioArrival")
local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			local node = {fn = fn, connected = true}
			table.insert(listeners, node)
			return {Disconnect = function() node.connected = false end}
		end,
		fire = function(_, ...) for _, node in listeners do if node.connected then node.fn(...) end end end,
	}
end
local function scenario()
	local originalPart = {LocalTransparencyModifier = 0.4}
	function originalPart:IsA(class) return class == "BasePart" end
	function originalPart:IsDescendantOf(model) return self.owner == model end
	local late = {LocalTransparencyModifier = 0.7}
	function late:IsA(class) return class == "BasePart" end
	function late:IsDescendantOf(model) return self.owner == model end
	local clonedPart = {LocalTransparencyModifier = 0.9}
	function clonedPart:IsA(class) return class == "BasePart" end
	local prompt = {}
	function prompt:IsA() return false end
	function prompt:Destroy() self.destroyed = true end
	local copy = {parts = {clonedPart, prompt}, pivot = 0}
	function copy:GetDescendants() return self.parts end
	function copy:PivotTo(value) self.pivot = value end
	function copy:GetPivot() return self.pivot end
	function copy:Destroy() self.destroyed = true end
	local original = {DescendantAdded = signal(), DescendantRemoving = signal(), AncestryChanged = signal()}
	originalPart.owner = original
	function original:IsA(class) return class == "Model" end
	function original:FindFirstChild(name)
		if name == "Body" and not self.missingBody then return originalPart end
		if name == "Head" and not self.missingHead then return originalPart end
		if name == "Hair" and not self.missingHair then return originalPart end
	end
	function original:Clone() return copy end
	function original:GetDescendants() return {originalPart} end
	function original:GetPivot() return 4 end
	function original:IsDescendantOf() return not self.removed end
	local driver = {Changed = signal()}
	function driver:Destroy() self.destroyed = true end
	local tween = {Completed = signal()}
	function tween:Play() self.playing = true end
	function tween:Cancel() self.cancelled = true end
	local delayed, deferred, updates = {}, {}, 0
	local world = {}
	function world:FindFirstChild(name) assert(name == "Customer") return self.original end
	world.original = original
	local env = {
		workspace = world, Vector3 = {new = function(_, _, z) return z end},
		Instance = {new = function(class) assert(class == "CFrameValue") return driver end},
		TweenInfo = {new = function(t) assert(t == 1.6) return t end},
		TweenService = {Create = function(_, _, _, goal) assert(goal.Value == 4) return tween end},
		task = {delay = function(_, fn) table.insert(delayed, fn) end, defer = function(fn) table.insert(deferred, fn) end},
		changed = function() updates += 1 end,
	}
	local arrival = Arrival.new(env)
	return {arrival = arrival, original = original, part = originalPart, late = late, clone = copy, copyPart = clonedPart,
		prompt = prompt, tween = tween, driver = driver, delayed = delayed, deferred = deferred, world = world, env = env, updates = function() return updates end}
end
local a, b = scenario(), scenario()
assert(a.arrival:start() and a.arrival:isActive())
assert(a.clone.pivot == 26 and a.part.LocalTransparencyModifier == 1 and b.part.LocalTransparencyModifier == 0.4)
assert(a.prompt.destroyed and a.copyPart.Anchored and not a.copyPart.CanCollide and not a.copyPart.CanTouch and not a.copyPart.CanQuery)
a.late.owner = a.original
a.original.DescendantAdded:fire(a.late)
assert(a.late.LocalTransparencyModifier == 1)
a.original.DescendantRemoving:fire(a.late)
a.late.owner = nil
a.deferred[1]()
assert(a.late.LocalTransparencyModifier == 0.7)
a.driver.Changed:fire(13)
assert(a.clone.pivot == 13)
a.arrival:finish()
assert(not a.arrival:isActive() and a.part.LocalTransparencyModifier == 0.4 and a.late.LocalTransparencyModifier == 0.7)
assert(a.clone.destroyed and a.tween.cancelled and a.updates() == 1)
assert(a.arrival:start())
a.delayed[1]()
assert(a.arrival:isActive() and a.part.LocalTransparencyModifier == 1)
a.arrival:finish()
a.tween.Completed:fire()
assert(a.updates() == 2 and a.part.LocalTransparencyModifier == 0.4)
local c = scenario()
assert(c.arrival:start())
c.delayed[1]()
assert(not c.arrival:isActive() and c.part.LocalTransparencyModifier == 0.4 and c.updates() == 1)
local d = scenario()
assert(d.arrival:start())
d.original.removed = true
d.world.original = nil
d.original.AncestryChanged:fire()
assert(d.arrival:isActive() and d.part.LocalTransparencyModifier == 0.4)
local replacement = scenario()
d.world.original = replacement.original
d.delayed[2]()
assert(d.arrival:isActive() and replacement.part.LocalTransparencyModifier == 1)
d.arrival:finish()
assert(replacement.part.LocalTransparencyModifier == 0.4)
local e = scenario()
local originalCreate, creationAttempts = e.env.TweenService.Create, 0
e.env.TweenService.Create = function(...)
	creationAttempts += 1
	if creationAttempts == 1 then error("temporary failure") end
	return originalCreate(...)
end
assert(e.arrival:start() and e.arrival:isActive() and e.part.LocalTransparencyModifier == 0.4 and e.clone.destroyed)
e.delayed[2]()
assert(e.arrival:isActive() and creationAttempts == 2 and e.part.LocalTransparencyModifier == 1)
e.arrival:finish()
assert(e.part.LocalTransparencyModifier == 0.4)
local f = scenario()
f.world.original = nil
assert(f.arrival:start() and f.arrival:isActive())
f.world.original = f.original
f.delayed[2]()
assert(f.arrival:isActive() and f.part.LocalTransparencyModifier == 1)
f.arrival:finish()
assert(f.part.LocalTransparencyModifier == 0.4)
local g = scenario()
assert(g.arrival:start())
g.arrival:destroy()
assert(not g.arrival:isActive() and g.part.LocalTransparencyModifier == 0.4 and g.updates() == 0)
local delayedModel = scenario()
delayedModel.world.original = nil
assert(delayedModel.arrival:start() and delayedModel.arrival:isActive(), "missing customer should be retryable and skippable")
delayedModel.arrival:finish()
delayedModel.world.original = delayedModel.original
delayedModel.delayed[2]()
assert(not delayedModel.arrival:isActive() and delayedModel.part.LocalTransparencyModifier == 0.4)
local incomplete = scenario()
incomplete.original.missingHead = true
assert(incomplete.arrival:start() and incomplete.arrival:isActive())
incomplete.original.missingHead = false
incomplete.delayed[2]()
assert(incomplete.arrival:isActive() and incomplete.part.LocalTransparencyModifier == 1)
incomplete.arrival:finish()
local exhausted = scenario()
exhausted.world.original = nil
assert(exhausted.arrival:start())
for index = 2, 8 do exhausted.delayed[index]() end
assert(not exhausted.arrival:isActive() and #exhausted.delayed == 8 and exhausted.updates() == 1)
local duplicate = scenario()
duplicate.world.original = nil
assert(duplicate.arrival:start() and duplicate.arrival:start())
duplicate.world.original = duplicate.original
duplicate.delayed[2]()
assert(duplicate.arrival:isActive() and duplicate.part.LocalTransparencyModifier == 0.4)
duplicate.delayed[4]()
assert(duplicate.part.LocalTransparencyModifier == 1)
duplicate.arrival:finish()
assert(duplicate.part.LocalTransparencyModifier == 0.4)
local moving = scenario()
assert(moving.arrival:start())
local moveNormally = moving.clone.PivotTo
moving.clone.PivotTo = function() error("temporary pivot failure") end
moving.driver.Changed:fire(10)
assert(moving.arrival:isActive() and moving.part.LocalTransparencyModifier == 0.4)
moving.clone.PivotTo = moveNormally
moving.delayed[2]()
assert(moving.arrival:isActive() and moving.part.LocalTransparencyModifier == 1)
moving.arrival:finish()
print("CurioArrival: bounded retries, replacement, skip, timeout and isolation passed")
