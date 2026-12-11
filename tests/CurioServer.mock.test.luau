-- Runs the actual server script with in-memory Roblox service and DataStore doubles.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local function clone(x)
	if type(x) ~= "table" then return x end
	local out = {}
	for k, v in x do out[k] = clone(v) end
	return out
end
local added, removing, remote, stored, mode, now = nil, nil, nil, nil, "normal", 0
local player = { UserId = 1 }
local players = {
	PlayerAdded = { Connect = function(_, fn) added = fn end },
	PlayerRemoving = { Connect = function(_, fn) removing = fn end },
	GetPlayers = function() return {} end,
}
local store = {}
function store:GetAsync() return clone(stored) end
function store:UpdateAsync(_, callback)
	if mode == "fail" then error("write failed") end
	if mode == "busy" then
		assert(not remote.OnServerInvoke(player, "negotiate", nil, 0).ok)
	end
	local nextValue = callback(clone(stored))
	if mode == "retry-conflict" then
		local competitor = clone(stored) or rules.newState()
		competitor.version += 1
		stored = competitor
		nextValue = callback(clone(stored))
	end
	if nextValue ~= nil then stored = clone(nextValue) end
	if mode == "uncertain" then error("response lost after commit") end
	return clone(stored)
end
local services = {
	Players = players,
	DataStoreService = { GetDataStore = function() return store end },
	ReplicatedStorage = { WaitForChild = function() return "rules" end },
	RunService = { IsStudio = function() return false end },
}
local env = {
	game = { GetService = function(_, name) return services[name] end },
	Instance = { new = function() remote = {} return remote end },
	require = function() return rules end,
	os = { clock = function() return now end },
	task = { spawn = function(fn, ...) fn(...) end },
}
luau.load(fs.readFile("src/server/CurioServer.server.luau"), { environment = env })()
local function call(action, value, version)
	now += 3
	return remote.OnServerInvoke(player, action, value, version)
end
stored = { version = 0, phase = "inspect" }
added(player)
assert(not call("get").ok and stored.phase == "inspect")
removing(player)
stored = nil
added(player)
assert(call("get").state.money == 1000)
mode = "busy"
assert(call("negotiate", nil, 0).ok)
mode = "normal"
assert(not call("offer", 350, 0).ok) -- lost response / stale replay
assert(call("offer", 350, 1).state.money == 650)
assert(not call("offer", 350, 1).ok)
assert(call("observe", nil, 2).ok)
assert(call("store", nil, 3).ok)
mode = "uncertain"
assert(not call("sell", "collector", 4).ok)
assert(stored.money == 1150 and stored.version == 5)
assert(not call("sell", "collector", 4).ok)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.money == 1150)
assert(call("next", nil, 5).ok)
stored.version += 1 -- competing server changes the persisted revision
assert(not call("negotiate", nil, 6).ok)
assert(stored.version == 7)
assert(not call("get").ok)
removing(player)
stored = nil
added(player)
for _ = 1, 5 do assert(remote.OnServerInvoke(player, "get").ok) end
assert(not remote.OnServerInvoke(player, "get").ok)
now += 3
assert(not remote.OnServerInvoke(player, {}, nil, 0).ok)
mode = "fail"
assert(not call("negotiate", nil, 0).ok and stored == nil)
removing(player)
mode = "retry-conflict"
added(player)
assert(not call("negotiate", nil, 0).ok and stored.version == 1 and stored.phase == "inspect")
print("CurioServer: mocked persistence, replay, concurrency and rate limit passed")
