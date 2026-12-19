local fs = require("@lune/fs")
local luau = require("@lune/luau")
local currentRules = require("../src/shared/CurioRules")
local legacyRules = require("./fixtures/LegacyCurioRules")
local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = clone(item) end
    return result
end
local saved, mode, now = nil, "normal", 0
local store = {
    GetAsync = function() return clone(saved) end,
    UpdateAsync = function(_, _, callback)
        if mode == "fail" then error("write failed") end
        local value = callback(clone(saved))
        if value ~= nil then saved = clone(value) end
        if mode == "uncertain" then error("response lost") end
        return clone(saved)
    end,
}
local function makeServer(path, rules)
    local added, removed, remote
    local players = {
        PlayerAdded = {Connect = function(_, fn) added = fn end},
        PlayerRemoving = {Connect = function(_, fn) removed = fn end},
        GetPlayers = function() return {} end,
    }
    local services = {
        Players = players, DataStoreService = {GetDataStore = function() return store end},
        ReplicatedStorage = {WaitForChild = function() return "rules" end},
        RunService = {IsStudio = function() return false end},
    }
    local env = {
        game = {GetService = function(_, name) return services[name] end},
        Instance = {new = function() remote = {}; return remote end},
        require = function() return rules end,
        os = {clock = function() return now end},
        task = {spawn = function(fn, ...) fn(...) end},
    }
    luau.load(fs.readFile(path), {environment = env})()
    local player = {UserId = 1}
    return {
        join = function() added(player) end,
        leave = function() removed(player) end,
        call = function(action, value, version) now += 3; return remote.OnServerInvoke(player, action, value, version) end,
    }
end
local old = makeServer("tests/fixtures/LegacyCurioServer.luau", legacyRules)
local new = makeServer("src/server/CurioServer.server.luau", currentRules)

-- Both versions load the unchanged historical record before either server writes.
saved = legacyRules.newState()
saved.displayed = nil
saved.legacy = {nested = {note = "keep"}}
old.join()
new.join()
local before = new.call("get")
assert(before.ok and before.state.phase == "inspect" and before.state.itemId == nil and before.state.displayed == nil)
assert(saved.phase == "inspect")
local first = new.call("answer", {clue = "mark", answer = "dot-diamond-dot"}, 0)
assert(first.ok and first.state.phase == "inspect" and first.state.discovered.mark)
assert(saved.phase == "curio2:inspect" and saved.displayed == nil and saved.legacy.nested.note == "keep")
assert(not legacyRules.validState(saved))
-- The already loaded old server sees the incompatible saved value during UpdateAsync.
assert(not old.call("negotiate", nil, 0).ok and saved.phase == "curio2:inspect")
assert(not old.call("get").ok)
old.leave()
-- A rolled-back or newly started old server cannot load the encoded record.
old.join()
assert(not old.call("get").ok and not old.call("answer", {clue = "mark", answer = "dot-diamond-dot"}, 0).ok)
old.leave()
new.leave()
new.join()
assert(new.call("get").state.discovered.mark and new.call("get").state.displayed == nil)
new.leave()

-- Unencoded records written by the previous candidate remain vulnerable until a new commit.
saved = currentRules.newState()
saved.itemId, saved.displayed = "pocketWatch", nil
old.join()
new.join()
assert(old.call("answer", {clue = "mark", answer = "dot-diamond-dot"}, 0).ok)
assert(saved.phase == "inspect" and saved.discovered.mark and saved.displayed == nil)
assert(not new.call("answer", {clue = "mark", answer = "star"}, 0).ok)
old.leave()
new.leave()

-- An old write before the new write wins; the new server fails closed on conflict.
saved = legacyRules.newState()
old.join()
new.join()
assert(old.call("negotiate", nil, 0).ok)
assert(not new.call("answer", {clue = "mark", answer = "dot-diamond-dot"}, 0).ok)
assert(saved.phase == "negotiate" and saved.version == 1)
old.leave()
new.leave()
new.join()
assert(new.call("get").state.phase == "negotiate")
assert(new.call("decline", nil, 1).ok and saved.phase == "curio2:closed")
new.leave()

-- The new identifier and unknown display history remain protected on later reads.
new.join()
assert(new.call("next", nil, 2).state.itemId == "pocketWatch")
assert(saved.phase == "curio2:waiting" and not legacyRules.validState(saved))
old.join()
assert(not old.call("get").ok)
old.leave()
new.leave()

-- Failed and uncertain writes never expose an unconfirmed client state.
saved = legacyRules.newState()
saved.displayed = nil
new.join()
mode = "fail"
assert(not new.call("negotiate", nil, 0).ok and saved.phase == "inspect" and saved.displayed == nil)
new.leave()
mode = "uncertain"
new.join()
assert(not new.call("negotiate", nil, 0).ok and saved.phase == "curio2:negotiate")
assert(not new.call("get").ok)
new.leave()
mode = "normal"
new.join()
assert(new.call("get").state.phase == "negotiate" and new.call("get").state.displayed == nil)
old.join()
assert(not old.call("get").ok)
old.leave()
new.leave()

-- Unsupported or malformed records are never repaired speculatively.
for _, phase in { "curio3:inspect", "curio2:bad", "curio2:curio2:inspect" } do
    saved = legacyRules.newState()
    saved.phase = phase
    new.join()
    assert(not new.call("get").ok and saved.phase == phase)
    new.leave()
end
print("CurioMixedVersion: historical server, snapshot conflicts and fail-closed rollback passed in memory")
