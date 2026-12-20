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
d.original.AncestryChanged:fire()
assert(not d.arrival:isActive() and d.part.LocalTransparencyModifier == 0.4)
local e = scenario()
e.env.TweenService.Create = function() error("cannot animate") end
assert(not e.arrival:start() and not e.arrival:isActive() and e.part.LocalTransparencyModifier == 0.4 and e.clone.destroyed)
local f = scenario()
f.world.original = nil
assert(not f.arrival:start() and not f.arrival:isActive())
local g = scenario()
assert(g.arrival:start())
g.arrival:destroy()
assert(not g.arrival:isActive() and g.part.LocalTransparencyModifier == 0.4 and g.updates() == 0)
print("CurioArrival: per-client visibility, skip, timeout, failure and cleanup passed")
