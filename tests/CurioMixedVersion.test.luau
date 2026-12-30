local fs = require("@lune/fs")
local luau = require("@lune/luau")
local currentRules = require("../src/shared/CurioRules")
local legacyRules = require("./fixtures/LegacyCurioRules")
local compatibleRules = require("./fixtures/CompatCurioRules")
local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = clone(item) end
    return result
end
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
local saved, mode, now, tokenNumber = nil, "normal", 0, 0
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
        HttpService = {GenerateGUID = function() tokenNumber += 1 return "mixed-token-" .. tokenNumber end},
    }
    local part = {Position = setmetatable({}, {__sub = function() return {Magnitude = 0} end}), IsA = function(_, kind) return kind == "BasePart" end}
    local env = {
        workspace = {FindFirstChild = function() return {FindFirstChild = function() return part end} end},
        game = {GetService = function(_, name) return services[name] end},
        Instance = {new = function(kind) if kind == "RemoteEvent" then return {OnServerEvent = {Connect = function() end}, FireClient = function() end} end remote = {}; return remote end},
        require = function() return rules end,
        os = {clock = function() return now end},
        task = {spawn = function(fn, ...) fn(...) end},
    }
    luau.load(fs.readFile(path), {environment = env})()
    local player = {UserId = 1, Character = {FindFirstChild = function() return part end, FindFirstChildOfClass = function() return {Health = 100} end}}
    return {
        join = function() added(player) end,
        leave = function() removed(player) end,
        call = function(action, value, version) now += 3; return remote.OnServerInvoke(player, action, value, version) end,
    }
end
local old = makeServer("tests/fixtures/LegacyCurioServer.luau", legacyRules)
local new = makeServer("src/server/CurioServer.server.luau", currentRules)
local otherNew = makeServer("src/server/CurioServer.server.luau", currentRules)
local fallback = makeServer("tests/fixtures/CompatCurioServer.luau", compatibleRules)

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
new.join()
local indistinguishable = new.call("get")
assert(indistinguishable.ok and indistinguishable.state.itemId == "pocketWatch")
assert(indistinguishable.state.discovered.mark and indistinguishable.state.displayed == nil)
local legitimate = currentRules.newState()
legitimate.itemId, legitimate.displayed = "pocketWatch", nil
assert(currentRules.apply(legitimate, "answer", {clue = "mark", answer = "star"}))
legitimate.version += 1
assert(same(indistinguishable.state, legitimate))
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

-- A pinned schema-compatible candidate continues watch state without downgrading storage.
saved = currentRules.newState()
saved.itemId, saved.displayed = "pocketWatch", nil
saved.legacy = {nested = {note = "keep"}}
new.join()
assert(new.call("answer", {clue = "mark", answer = "star"}, 0).ok)
assert(saved.phase == "curio2:inspect" and saved.version == 1)
fallback.join()
local fallbackRead = fallback.call("get")
assert(fallbackRead.ok and fallbackRead.state.itemId == "pocketWatch" and fallbackRead.state.discovered.mark)
assert(fallback.call("answer", {clue = "repair", answer = "3"}, 1).ok)
assert(saved.phase == "curio2:inspect" and saved.version == 2 and saved.displayed == nil)
assert(saved.legacy.nested.note == "keep" and saved.discovered.repair and saved.money == 1000)
assert(not new.call("disclose", "mark", 1).ok)
new.leave()
fallback.leave()
old.join()
assert(not old.call("get").ok)
old.leave()
new.join()
local afterFallback = new.call("get")
assert(afterFallback.ok and afterFallback.state.discovered.repair and afterFallback.state.displayed == nil)
new.leave()

-- A failed or uncertain fallback write does not confirm a client result.
fallback.join()
mode = "fail"
assert(not fallback.call("disclose", "repair", 2).ok and saved.version == 2 and not saved.disclosed.repair)
fallback.leave()
mode = "uncertain"
fallback.join()
assert(not fallback.call("disclose", "repair", 2).ok and saved.version == 3 and saved.disclosed.repair)
assert(not fallback.call("get").ok)
fallback.leave()
mode = "normal"
new.join()
assert(new.call("get").state.disclosed.repair and saved.phase == "curio2:inspect")
new.leave()

-- Unsupported or malformed records are never repaired speculatively.
for _, phase in { "curio3:inspect", "curio2:bad", "curio2:curio2:inspect" } do
    saved = legacyRules.newState()
    saved.phase = phase
    new.join()
    assert(not new.call("get").ok and saved.phase == phase)
    new.leave()
end
-- Older response consumers ignore the additive token; neither state nor storage contains it.
saved = currentRules.newState(true)
new.join()
local legacyRead = new.call("get")
local legacyStart = new.call("start", nil, legacyRead.state.version)
assert(legacyStart.ok and legacyStart.storyToken and legacyStart.state.storyToken == nil and saved.storyToken == nil)
local legacyAnswer = new.call("answer", {clue = "mark", answer = "dot-diamond-dot"}, legacyStart.state.version)
assert(legacyAnswer.ok and legacyAnswer.state.discovered.mark and legacyAnswer.state.version == 2)
assert(new.call("get").storyToken == legacyStart.storyToken)
otherNew.join()
assert(otherNew.call("get").storyToken == nil, "another server cannot recover a session token from storage")
otherNew.leave()
new.leave()
new.join()
assert(new.call("get").storyToken == nil, "a loaded inspect record has no prior session token")
new.leave()
-- Older servers have no optional field and clients must treat it as unavailable.
saved = legacyRules.newState()
old.join()
assert(old.call("get").storyToken == nil)
old.leave()
print("CurioMixedVersion: historical server, snapshot conflicts and fail-closed rollback passed in memory")
