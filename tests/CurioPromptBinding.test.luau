local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Binding = require("../src/shared/CurioPromptBinding")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function enterAppraisal()", 1, true))
local last = assert(source:find("\nstart.Activated:Connect", first, true))
local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			local node = {fn = fn, connected = true}
			table.insert(listeners, node)
			return {Disconnect = function() node.connected = false end}
		end,
		fire = function(_, ...) for _, node in listeners do if node.connected then node.fn(...) end end end,
		fireStale = function(_, ...) for _, node in listeners do node.fn(...) end end,
	}
end
local function node(class)
	local item = {class = class, children = {}, ChildAdded = signal(), ChildRemoved = signal()}
	function item:IsA(kind) return self.class == kind or (kind == "BasePart" and self.class == "Part") end
	function item:FindFirstChild(name) return self.children[name] end
	function item:set(name, value)
		local previous = self.children[name]
		if previous then self.ChildRemoved:fire(previous) end
		self.children[name] = value
		if value then self.ChildAdded:fire(value) end
	end
	return item
end
local function makePrompt()
	local item = node("ProximityPrompt")
	item.Triggered = signal()
	return item
end
local function scenario()
	local queue, starts, changes = {}, 0, {}
	local workspace = node("Workspace")
	local actor = {active = false, isActive = function(self) return self.active end, finish = function(self) self.active = false end}
	local entryEnv = {
		pending = false, recovering = false, stage = {Visible = false}, state = {phase = "waiting"}, arrival = actor,
		invoke = function(action) assert(action == "start") starts += 1 end,
		setOpen = function() error("unexpected resume") end,
	}
	local entry, setStatus = luau.load(source:sub(first, last - 1) .. "\n" .. [[
return enterAppraisal, function(p, r, phase) pending = p recovering = r state.phase = phase end
]], {environment = entryEnv})()
	local current
	local controller = Binding.new({workspace = workspace, task = {defer = function(fn) table.insert(queue, fn) end},
		triggered = entry, changed = function(prompt) current = prompt table.insert(changes, prompt or false) end})
	local function flush() while #queue > 0 do table.remove(queue, 1)() end end
	return {world = workspace, actor = actor, binding = controller, flush = flush, setStatus = setStatus,
		starts = function() return starts end, current = function() return current end, changes = changes}
end
local a, b = scenario(), scenario()
local firstModel, secondModel = node("Model"), node("Model")
a.world:set("Customer", firstModel)
a.flush()
-- The first model never gets a Body before replacement.
a.world:set("Customer", secondModel)
a.flush()
local staleBody = node("Part")
firstModel:set("Body", staleBody)
firstModel.ChildAdded:fireStale(staleBody)
a.flush()
assert(a.current() == nil)
local body1, body2 = node("Part"), node("Part")
secondModel:set("Body", body1)
a.flush()
-- A Body that never gets a prompt is replaced as well.
secondModel:set("Body", body2)
a.flush()
local stalePrompt, prompt = makePrompt(), makePrompt()
body1:set("InspectPrompt", stalePrompt)
body1.ChildAdded:fireStale(stalePrompt)
a.flush()
assert(a.current() == nil)
body2:set("InspectPrompt", prompt)
a.flush()
assert(a.current() == prompt)
prompt.Triggered:fire()
assert(a.starts() == 1 and b.starts() == 0)
-- During deferred removal even an already queued callback cannot trigger the old customer.
local replacementModel, replacementBody, replacementPrompt = node("Model"), node("Part"), makePrompt()
replacementBody:set("InspectPrompt", replacementPrompt)
replacementModel:set("Body", replacementBody)
a.world:set("Customer", replacementModel)
prompt.Triggered:fireStale()
assert(a.starts() == 1)
a.flush()
assert(a.current() == replacementPrompt)
prompt.Triggered:fireStale()
replacementPrompt.Triggered:fire()
assert(a.starts() == 2)
local finalPrompt = makePrompt()
replacementBody:set("InspectPrompt", finalPrompt)
replacementPrompt.Triggered:fireStale()
assert(a.starts() == 2)
a.flush()
assert(a.current() == finalPrompt)
replacementPrompt.Triggered:fireStale()
finalPrompt.Triggered:fire()
assert(a.starts() == 3)
replacementPrompt = finalPrompt
-- Pending, recovery and resumed transactions retain the existing entry guard.
a.setStatus(true, false, "waiting")
replacementPrompt.Triggered:fire()
a.setStatus(false, true, "waiting")
replacementPrompt.Triggered:fire()
assert(a.starts() == 3)
a.setStatus(false, false, "waiting")
a.actor.active = true
replacementPrompt.Triggered:fire()
assert(not a.actor.active and a.starts() == 3)
replacementPrompt.Triggered:fire()
assert(a.starts() == 4)
local otherModel, otherBody, otherPrompt = node("Model"), node("Part"), makePrompt()
otherBody:set("InspectPrompt", otherPrompt)
otherModel:set("Body", otherBody)
b.world:set("Customer", otherModel)
b.flush()
otherPrompt.Triggered:fire()
assert(b.starts() == 1 and a.starts() == 4)
-- Destroy invalidates queued work and connections without affecting the other client.
a.world:set("Customer", nil)
a.binding:destroy()
a.flush()
replacementPrompt.Triggered:fireStale()
otherPrompt.Triggered:fire()
assert(a.starts() == 4 and b.starts() == 2 and a.current() == nil)
-- The client binds each new prompt using the live pending, recovery and arrival state.
local hookStart = assert(source:find("local promptBinding = PromptBinding.new({", 1, true))
local hookEnd = assert(source:find("\nlocal viewportMeasure", hookStart, true))
local config, active = nil, false
local hookEnv = {
	PromptBinding = {new = function(env) config = env return {destroy = function() end} end},
	workspace = {}, task = {}, enterAppraisal = function() end, stage = {Visible = false},
	arrival = {isActive = function() return active end},
	gui = {Destroying = signal()}, script = {Destroying = signal()}, pending = false, recovering = false,
}
local setFlags = luau.load(source:sub(hookStart, hookEnd - 1) .. [[
return function(p, r) pending = p recovering = r end
]], {environment = hookEnv})()
local item = {}
config.changed(item)
assert(item.Enabled)
setFlags(true, false)
config.changed(item)
assert(not item.Enabled)
setFlags(false, true)
config.changed(item)
assert(not item.Enabled)
setFlags(false, false)
active = true
config.changed(item)
assert(not item.Enabled)
active = false
config.changed(item)
assert(item.Enabled)
print("CurioPromptBinding: late children, replacement, stale callbacks and isolation passed")
