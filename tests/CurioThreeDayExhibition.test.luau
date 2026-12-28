local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rules = require("../src/shared/CurioRules")
local envelope = require("../src/server/CurioProgressEnvelope")
local recovery = require("../src/server/CurioRecoveryProgress")
local process = require("@lune/process")
local serverPath = process.args[1] or "src/server/CurioThreeDayServer.server.luau"
local function clone(x)
    if type(x) ~= "table" then return x end
    local out = {} for k,v in x do out[k] = clone(v) end return out
end
local function display(item)
    local state = rules.newState()
    state.itemId = item
    for _, step in {{"negotiate"}, {"offer", 350}, {"observe"}, {"store"}, {"display"}} do
        assert(rules.apply(state, step[1], step[2]))
    end
    return state
end
local records = {player_1 = display("musicBox"), player_2 = display("pocketWatch")}
local added, removing, remote, event, handler
local messages, mode, now, writes = {}, "normal", 0, 0
local p1 = {UserId = 1, DisplayName = "One"}
local p2 = {UserId = 2, DisplayName = "Two"}
local players = {PlayerAdded = {Connect = function(_, fn) added = fn end},
    PlayerRemoving = {Connect = function(_, fn) removing = fn end}, GetPlayers = function() return {} end}
local store = {}
function store:GetAsync(key) return clone(records[key]) end
function store:UpdateAsync(key, callback)
    writes += 1
    if mode == "fail" then error("before commit") end
    if mode == "conflict" then records[key].version += 1 end
    local result = callback(clone(records[key]))
    if result then records[key] = clone(result) end
    if mode == "uncertain" then error("response lost after write") end
    return clone(records[key])
end
local services = {Players = players, DataStoreService = {GetDataStore = function() return store end},
    HttpService = {GenerateGUID = function() return "token" end},
    ReplicatedStorage = {WaitForChild = function(_, name) return name end}, RunService = {IsStudio = function() return false end}}
local env = {game = {GetService = function(_, name) return services[name] end}, workspace = {},
    require = function(name) return name == "CurioProgressEnvelope" and envelope or (name == "CurioRecoveryProgress" and recovery or rules) end, os = {clock = function() return now end},
    task = {spawn = function(fn, ...) fn(...) end}, Instance = {new = function(kind)
        if kind == "RemoteFunction" then remote = {} return remote end
        event = {OnServerEvent = {Connect = function(_, fn) handler = fn end},
            FireClient = function(_, player, items, own) messages[player] = {items = clone(items), own = own} end}
        return event
    end}}
luau.load(fs.readFile(serverPath), {environment = env})()
local function send(player, action, version) now += 2; handler(player, action, version) end
local function call(player, action, version) now += 3; return remote.OnServerInvoke(player, action, nil, version) end
local function count(player) return #messages[player].items end
added(p1) added(p2)
send(p1, "view") assert(count(p1) == 0 and count(p2) == 0)
send(p1, "show", 999) assert(count(p2) == 0)
send(p1, "show", 0) assert(count(p2) == 1 and count(p1) == 0 and messages[p1].own)
assert(messages[p2].items[1].name == "One" and messages[p2].items[1].item == "musicBox")
for key in pairs(messages[p2].items[1]) do assert(key == "name" or key == "item") end
send(p1, "show", 0) assert(count(p2) == 1)
send(p2, "show", 0) assert(count(p1) == 1 and messages[p1].items[1].item == "pocketWatch")
send(p1, "hide") assert(count(p2) == 0 and count(p1) == 1)
send(p1, "hide") assert(count(p2) == 0)
handler({UserId = 1}, "show", 0) assert(count(p2) == 0)
send(p1, "show", 0) assert(count(p2) == 1)
-- Rejected stale/duplicate requests cannot revoke either owner’s consent.
local before = messages[p2]
assert(not call(p1, "next", 999).ok and count(p2) == 1 and messages[p1].own)
assert(messages[p2] == before and count(p1) == 1 and messages[p2].own)
assert(not call(p1, "next", 999).ok and count(p2) == 1 and messages[p2] == before)
handler({UserId = 1}, "hide") assert(count(p2) == 1)
-- A write error before commit cannot be distinguished by the server from a lost response.
mode = "fail" assert(not call(p1, "next", 0).ok and count(p2) == 0 and count(p1) == 1)
assert(records.player_1.phase == "closed" and records.player_1.version == 0 and records.player_1.money == 650)
local afterFailureWrites = writes
send(p1, "show", 0) assert(count(p2) == 0)
removing(p1) mode = "normal" added(p1)
send(p1, "view") assert(count(p2) == 0 and not messages[p1].own)
local confirmed = call(p1, "get")
assert(confirmed.state.phase == "closed" and confirmed.state.version == 0 and writes == afterFailureWrites)
send(p1, "show", 0) assert(count(p2) == 1 and writes == afterFailureWrites)
mode = "uncertain" assert(not call(p1, "next", 0).ok and count(p2) == 0)
assert(records.player_1.trade.phase == "waiting" and not call(p1, "next", 0).ok)
removing(p1) mode = "normal" added(p1)
send(p1, "view") assert(count(p2) == 0 and not messages[p1].own)
local recovered = call(p1, "get") assert(recovered.state.phase == "waiting" and recovered.state.version == 1)
send(p1, "show", 1) assert(count(p2) == 0)
removing(p1) records.player_1 = display("musicBox") added(p1)
send(p1, "show", 0) assert(count(p2) == 1)
mode = "conflict" assert(not call(p1, "next", 0).ok and count(p2) == 0)
send(p1, "show", 0) assert(count(p2) == 0)
removing(p1) mode = "normal" added(p1)
send(p1, "view") assert(count(p2) == 0 and not messages[p1].own)
assert(call(p1, "get").state.version == 1) -- read the competing snapshot; do not replace it
send(p1, "show", 1) assert(count(p2) == 1)
assert(call(p1, "next", 1).ok and count(p2) == 0)
local afterNext = messages[p2]
assert(not call(p1, "next", 1).ok and messages[p2] == afterNext and count(p1) == 1)
send(p1, "show", 0) assert(count(p2) == 0)
removing(p2) send(p1, "view") assert(count(p1) == 0)
added(p2) send(p2, "view") assert(not messages[p2].own and count(p2) == 0)
removing(p1) records.player_1 = display("musicBox") records.player_1.itemId = nil added(p1)
send(p1, "show", 0) assert(count(p2) == 0)
removing(p1)
local final = display("pocketWatch")
records.player_1 = assert(envelope.encode(final, {status = "complete", day = 3, customers = 3, sales = 0}, rules, nil))
added(p1) send(p1, "show", 0) assert(count(p2) == 1)
local finalBefore = messages[p2]
assert(not call(p1, "next", 0).ok and messages[p2] == finalBefore and count(p2) == 1)
assert(not call(p1, "restart", 999).ok and messages[p2] == finalBefore and count(p2) == 1)
assert(call(p1, "restart", 0).ok and count(p2) == 0)
local restartedBefore = messages[p2]
assert(not call(p1, "restart", 0).ok and messages[p2] == restartedBefore and count(p2) == 0)
assert(records.player_1.trade.phase == "waiting")
print("Three-day exhibition isolation and recovery passed: " .. serverPath)
