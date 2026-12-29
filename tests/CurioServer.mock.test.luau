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
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
local added, removing, remote, stored, mode, now = nil, nil, nil, nil, "normal", 0
local distance, customerPresent, studio = 0, true, false
local rootPresent, humanoidPresent, health = true, true, 100
local part = { Position = setmetatable({}, { __sub = function() return { Magnitude = distance } end }), IsA = function(_, name) return name == "BasePart" end }
local root = { Position = setmetatable({}, { __sub = function() return { Magnitude = distance } end }), IsA = part.IsA }
local player = { UserId = 1, Character = { FindFirstChild = function() return rootPresent and root or nil end, FindFirstChildOfClass = function() return humanoidPresent and { Health = health } or nil end } }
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
	if mode == "retry-same-version" then
		stored.money = 900
		nextValue = callback(clone(stored))
	elseif mode == "retry-unchanged" then
		nextValue = callback(clone(stored))
	end
	if nextValue ~= nil then stored = clone(nextValue) end
	if mode == "uncertain" then error("response lost after commit") end
	return clone(stored)
end
local tokenSequence, failToken = 0, false
local services = {
    HttpService = {GenerateGUID = function() if failToken then error("unavailable") end tokenSequence += 1 return "token-" .. tokenSequence end},
	Players = players,
	DataStoreService = { GetDataStore = function() return store end },
	ReplicatedStorage = { WaitForChild = function() return "rules" end },
	RunService = { IsStudio = function() return studio end },
}
local env = {
	workspace = { FindFirstChild = function() if customerPresent then return { FindFirstChild = function() return part end } end end },
	game = { GetService = function(_, name) return services[name] end },
	Instance = { new = function(kind) if kind == "RemoteEvent" then return {OnServerEvent = {Connect = function() end}, FireClient = function() end} end remote = {} return remote end },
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
stored = rules.newState()
added(player)
stored = nil -- an existing version-zero record was deleted after load
assert(not call("negotiate", nil, 0).ok and stored == nil)
assert(not call("get").ok)
removing(player)
for _, version in { 0, 42 } do
	stored = rules.newState()
	stored.version = version
	stored.legacy = { note = "keep", count = 1 }
	added(player)
	stored.money = 900 -- valid external replacement at the same version
	assert(not call("negotiate", nil, version).ok and stored.money == 900 and stored.version == version)
	assert(not call("get").ok)
	removing(player)
end
stored = rules.newState()
stored.legacy = { note = "keep", count = 1 }
added(player)
stored.legacy.count = 2 -- unknown nested fields must be compared too
assert(not call("negotiate", nil, 0).ok and stored.legacy.count == 2)
removing(player)
stored = rules.newState()
added(player)
mode = "retry-same-version"
assert(not call("negotiate", nil, 0).ok and stored.money == 900 and stored.version == 0)
removing(player)
stored = rules.newState()
stored.legacy = { note = "keep", count = 1 }
added(player)
mode = "retry-unchanged"
assert(call("negotiate", nil, 0).ok and stored.version == 1 and stored.legacy.note == "keep")
removing(player)
mode = "normal"
stored = nil
added(player)
stored = rules.newState() -- a record appeared after loading an empty slot
assert(not call("start", nil, 0).ok and stored.version == 0 and stored.phase == "inspect")
assert(not call("get").ok)
removing(player)
stored = rules.newState()
added(player)
assert(call("get").state.money == 1000)
mode = "busy"
assert(call("negotiate", nil, 0).ok)
mode = "normal"
assert(not call("offer", 350, 0).ok) -- lost response / stale replay
assert(call("offer", 350, 1).state.money == 650)
assert(not call("offer", 350, 1).ok)
removing(player)
added(player)
local beforeObservation = call("get")
assert(beforeObservation.state.phase == "night" and not beforeObservation.state.observed)
assert(beforeObservation.message == "350코인에 산 오르골을 열어보세요.")
assert(call("observe", nil, 2).ok)
removing(player)
added(player)
local afterObservation = call("get")
assert(afterObservation.state.phase == "night" and afterObservation.state.observed)
assert(afterObservation.message == "350코인에 산 오르골을 진열장에 넣어보세요.")
assert(call("store", nil, 3).ok)
removing(player)
added(player)
local saleChoice = call("get")
assert(saleChoice.state.phase == "sell" and saleChoice.state.money == 650)
assert(saleChoice.message == "오르골을 팔거나 가게에 전시할지 골라보세요.")
mode = "uncertain"
assert(not call("sell", "collector", 4).ok)
assert(stored.money == 1150 and stored.version == 5 and stored.salePrice == 500 and stored.purchasePrice == 350)
assert(not call("sell", "collector", 4).ok)
removing(player)
mode = "normal"
added(player)
local recoveredSale = call("get")
assert(recoveredSale.state.money == 1150 and recoveredSale.state.salePrice == 500 and recoveredSale.state.purchasePrice == 350)
assert(call("next", nil, 5).state.salePrice == nil)
stored.version += 1 -- competing server changes the persisted revision
assert(not call("start", nil, 6).ok)
assert(stored.version == 7)
assert(not call("get").ok)
removing(player)
-- A failed sale cannot produce a receipt; a retry after reconnect can commit once.
stored = rules.newState()
assert(rules.apply(stored, "negotiate"))
assert(rules.apply(stored, "offer", 350))
assert(rules.apply(stored, "observe"))
assert(rules.apply(stored, "store"))
added(player)
mode = "fail"
assert(not call("sell", "general", 0).ok and stored.phase == "sell" and stored.salePrice == nil and stored.money == 650)
assert(not call("get").ok)
removing(player)
mode = "normal"
added(player)
local soldGeneral = call("sell", "general", 0)
assert(soldGeneral.ok and soldGeneral.state.salePrice == 350 and soldGeneral.state.money == 1000)
assert(not call("sell", "general", 0).ok and stored.money == 1000)
removing(player)
added(player)
assert(call("get").state.salePrice == 350)
removing(player)
-- Historical sold records have no confirmed sale price, even if the result names a buyer.
stored.salePrice, stored.purchasePrice = nil, nil
added(player)
local oldSale = call("get")
assert(oldSale.ok and oldSale.state.salePrice == nil and oldSale.state.purchasePrice == nil)
assert(oldSale.message == "오르골을 팔았어요!")
assert(rules.saleSummary(oldSale.state) == "산 가격: 확인 안 됨\n판 가격: 확인 안 됨\n차이: 확인 안 됨")
removing(player)
stored = rules.newState()
assert(rules.apply(stored, "negotiate"))
assert(rules.apply(stored, "offer", 350))
assert(rules.apply(stored, "observe"))
stored.purchasePrice = nil -- older valid saves may not contain the purchase price
assert(rules.validState(stored))
added(player)
assert(call("get").message == "오르골을 진열장에 넣어보세요.")
removing(player)
stored = rules.newState()
added(player)
for _ = 1, 5 do assert(remote.OnServerInvoke(player, "get").ok) end
assert(not remote.OnServerInvoke(player, "get").ok)
now += 3
assert(not remote.OnServerInvoke(player, {}, nil, 0).ok)
mode = "fail"
assert(not call("negotiate", nil, 0).ok and stored.version == 0)
removing(player)
mode = "retry-conflict"
stored = rules.newState()
added(player)
assert(not call("negotiate", nil, 0).ok and stored.version == 1 and stored.phase == "inspect")
removing(player)
mode = "normal"
stored = rules.newState()
stored.phase, stored.counter = "counter", 1
added(player)
assert(not call("get").ok and stored.phase == "counter" and stored.counter == 1 and stored.money == 1000)
removing(player)
stored = rules.newState()
added(player)
stored.phase, stored.counter = "counter", 1
assert(not call("negotiate", nil, 0).ok and stored.phase == "counter" and stored.counter == 1 and stored.money == 1000)
removing(player)
stored = rules.newState()
stored.displayed = 2
added(player)
mode = "uncertain"
assert(not call("decline", nil, 0).ok and stored.result == "declined" and stored.money == 1000 and stored.displayed == 2)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.result == "declined")
mode = "uncertain"
assert(not call("next", nil, 1).ok and stored.phase == "curio2:waiting" and stored.version == 2)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.displayed == 2)
assert(not call("next", nil, 1).ok and stored.version == 2)
assert(call("start", nil, 2).ok)
assert(call("negotiate", nil, 3).ok)
assert(call("offer", 1, 4).ok)
assert(call("offer", 1, 5).ok)
assert(call("offer", 1, 6).state.result == "declined")
assert(not call("offer", 1, 6).ok)
removing(player)
added(player)
assert(call("get").state.result == "declined")
assert(call("next", nil, 7).state.displayed == 2)
assert(stored.money == 1000 and stored.phase == "curio2:waiting" and stored.version == 8)
removing(player)
stored = rules.newState()
stored.displayed = 2
added(player)
assert(call("negotiate", nil, 0).ok)
assert(call("offer", 320, 1).state.counter == 333)
mode = "uncertain"
assert(not call("decline", nil, 2).ok)
assert(stored.phase == "curio2:closed" and stored.result == "declined" and stored.counter == 0 and stored.money == 1000)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.result == "declined")
assert(not call("decline", nil, 2).ok and stored.version == 3)
assert(call("next", nil, 3).state.displayed == 2)
assert(not call("next", nil, 3).ok and stored.version == 4 and stored.money == 1000)
removing(player)
stored = rules.newState()
stored.phase, stored.result, stored.offers, stored.counter, stored.version = "closed", "declined", 1, 333, 3
stored.legacy = { important = "persist", nested = { amount = 5 } }
stored.discovered.extra = { retained = true }
stored.disclosed.extra = "retained"
stored.estimate = 600
added(player)
assert(call("get").state.counter == 333)
assert(call("next", nil, 3).state.phase == "waiting")
assert(stored.counter == 0 and stored.money == 1000 and stored.version == 4)
assert(stored.estimate == nil and stored.purchasePrice == nil)
assert(stored.legacy.important == "persist" and stored.legacy.nested.amount == 5)
assert(stored.discovered.extra.retained and stored.disclosed.extra == "retained")
removing(player)
added(player)
assert(call("get").state.legacy.nested.amount == 5)
assert(call("start", nil, 4).ok)
assert(call("negotiate", nil, 5).ok and stored.legacy.important == "persist")
removing(player)
stored.counter, stored.phase, stored.result, stored.offers = 334, "closed", "declined", 1
added(player)
assert(not call("get").ok)

-- New sessions remain unsaved until a valid nearby start; old inspect saves resume unchanged.
stored = nil
added(player)
assert(call("get").state.phase == "waiting" and stored == nil)
assert(not call("start", {}, 0).ok and stored == nil)
distance = 12.01
local far = call("start", nil, 0)
assert(not far.ok and far.message == "손님에게 가까이 가서 다시 눌러 주세요." and stored == nil)
distance = 12
local savedCharacter = player.Character
player.Character = nil
local absent = call("start", nil, 0)
assert(not absent.ok and absent.message == "캐릭터가 준비되면 다시 눌러 주세요." and stored == nil)
player.Character = savedCharacter
rootPresent = false
assert(call("start", nil, 0).message == absent.message and stored == nil)
rootPresent = true
humanoidPresent = false
assert(call("start", nil, 0).message == absent.message and stored == nil)
humanoidPresent = true
health = 0
assert(call("start", nil, 0).message == absent.message and stored == nil)
health = 100
customerPresent = false
local missingCustomer = call("start", nil, 0)
assert(not missingCustomer.ok and missingCustomer.message == "손님을 찾을 수 없어요. 잠시 후 다시 눌러 주세요." and stored == nil)
customerPresent = true
assert(call("start", nil, 0).state.phase == "inspect" and stored.version == 1)
assert(not call("start", nil, 0).ok and stored.version == 1)
removing(player)
added(player)
distance = 100
assert(call("get").state.phase == "inspect")
assert(call("negotiate", nil, 1).ok) -- existing progress is never distance-gated
removing(player)
distance = 0
stored = nil
added(player)
mode = "fail"
assert(not call("start", nil, 0).ok and stored == nil)
assert(not call("get").ok)
removing(player)
mode = "uncertain"
added(player)
assert(not call("start", nil, 0).ok and stored.phase == "curio2:inspect" and stored.version == 1)
assert(not call("start", nil, 0).ok)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.phase == "inspect" and stored.version == 1)
removing(player)
-- Two isolated in-memory Studio sessions: one player can leave without resetting the other.
studio = true
local other = { UserId = 2, Character = player.Character }
added(player)
added(other)
now += 3
assert(remote.OnServerInvoke(player, "start", nil, 0).ok)
now += 3
assert(remote.OnServerInvoke(other, "get").state.phase == "waiting")
removing(player)
now += 3
assert(remote.OnServerInvoke(other, "start", nil, 0).state.phase == "inspect")
assert(not remote.OnServerInvoke(player, "start", nil, 0).ok)
removing(other)
-- Legacy missing counts remain unknown through display and next, even after an uncertain write.
studio = false
mode = "normal"
stored = rules.newState()
assert(rules.apply(stored, "negotiate"))
assert(rules.apply(stored, "offer", 350))
assert(rules.apply(stored, "observe"))
assert(rules.apply(stored, "store"))
stored.displayed = nil
stored.legacy = { note = "retain" }
added(player)
assert(call("get").state.displayed == nil and stored.displayed == nil)
mode = "uncertain"
assert(not call("display", nil, 0).ok)
assert(stored.displayed == nil and stored.money == 650 and stored.legacy.note == "retain")
assert(not call("display", nil, 0).ok)
removing(player)
mode = "normal"
added(player)
assert(call("get").state.displayed == nil)
assert(call("next", nil, 1).state.displayed == nil)
removing(player)

stored = rules.newState()
assert(rules.apply(stored, "decline"))
stored.displayed = nil
added(player)
assert(call("get").state.displayed == nil)
assert(call("next", nil, 0).state.displayed == nil)
removing(player)
-- A watch answer either fails without mutation or is restored after an uncertain commit.
stored = rules.newState()
stored.itemId = "pocketWatch"
stored.legacy = { note = "keep" }
added(player)
mode = "fail"
assert(not call("answer", { clue = "mark", answer = "star" }, 0).ok)
assert(not stored.discovered.mark and stored.itemId == "pocketWatch" and stored.money == 1000)
removing(player)
mode = "uncertain"
added(player)
assert(not call("answer", { clue = "mark", answer = "star" }, 0).ok)
assert(stored.discovered.mark and stored.version == 1 and stored.legacy.note == "keep")
assert(not call("answer", { clue = "mark", answer = "star" }, 0).ok)
removing(player)
mode = "normal"
added(player)
local restoredWatch = call("get")
assert(restoredWatch.ok and restoredWatch.state.discovered.mark and restoredWatch.state.itemId == "pocketWatch")
assert(not call("answer", { clue = "mark", answer = "star" }, 1).ok)
removing(player)
-- Every legacy phase without an ID continues as the same music box on reconnect.
local legacyPhases = {}
local old = rules.newState(true)
local function keepLegacy() old.itemId = nil; table.insert(legacyPhases, clone(old)) end
keepLegacy()
assert(rules.apply(old, "start")); keepLegacy()
assert(rules.apply(old, "answer", { clue = "mark", answer = "dot-diamond-dot" })); keepLegacy()
assert(rules.apply(old, "negotiate")); keepLegacy()
assert(rules.apply(old, "offer", 320)); keepLegacy()
assert(rules.apply(old, "counterAccept")); keepLegacy()
assert(rules.apply(old, "observe")); keepLegacy()
assert(rules.apply(old, "store")); keepLegacy()
assert(rules.apply(old, "display")); keepLegacy()
for _, saved in legacyPhases do
	stored = clone(saved)
	added(player)
	local read = call("get")
	assert(read.ok and read.state.itemId == nil and rules.itemId(read.state) == "musicBox")
	assert(read.state.phase == saved.phase and read.state.discovered.mark == saved.discovered.mark)
	removing(player)
end
-- Two player sessions do not share item identity or clue discovery.
studio = true
added(player)
added(other)
local function callFor(who, action, value, version)
	now += 3
	return remote.OnServerInvoke(who, action, value, version)
end
assert(callFor(player, "start", nil, 0).ok)
assert(callFor(player, "decline", nil, 1).ok)
assert(callFor(player, "next", nil, 2).state.itemId == "pocketWatch")
assert(callFor(player, "start", nil, 3).ok)
assert(callFor(player, "answer", { clue = "mark", answer = "star" }, 4).state.discovered.mark)
local otherState = callFor(other, "get").state
assert(otherState.itemId == "musicBox" and otherState.phase == "waiting" and not otherState.discovered.mark)
assert(not callFor(player, "answer", { clue = "mark", answer = "star" }, 4).ok)
removing(player)
removing(other)
studio = false
-- A start token belongs to one live player session and never enters saved state.
studio = false stored = nil added(player)
local first = call("start", nil, 0)
assert(first.ok and first.storyToken and stored.storyToken == nil and first.state.storyToken == nil)
local tokenA, savedWithToken = first.storyToken, clone(stored)
assert(call("get").storyToken == tokenA)
assert(call("answer", {clue = "mark", answer = "dot-dot-diamond"}, 1).ok)
assert(call("get").storyToken == tokenA)
assert(call("negotiate", nil, 2).ok and call("get").storyToken == tokenA)
local counter = call("offer", 310, 3)
assert(counter.ok and counter.state.phase == "counter" and call("get").storyToken == tokenA)
assert(call("counterReject", nil, 4).ok and call("get").storyToken == tokenA)
assert(call("decline", nil, 5).ok and call("get").storyToken == nil)
assert(call("next", nil, 6).ok)
local watch = call("start", nil, 7)
assert(watch.ok and watch.storyToken ~= tokenA)
assert(call("decline", nil, 8).ok and call("next", nil, 9).ok)
local sameItemNewCustomer = call("start", nil, 10)
assert(sameItemNewCustomer.ok and sameItemNewCustomer.state.itemId == "musicBox" and sameItemNewCustomer.state.day == first.state.day)
assert(sameItemNewCustomer.storyToken ~= tokenA and stored.storyToken == nil)
removing(player) added(player)
assert(call("get").storyToken == nil, "reconnect must never resurrect an unsaved token")
removing(player)
studio = true added(player) added(other)
local firstPlayer = callFor(player, "start", nil, 0)
local secondPlayer = callFor(other, "start", nil, 0)
assert(firstPlayer.storyToken ~= secondPlayer.storyToken)
assert(callFor(player, "get").storyToken == firstPlayer.storyToken and callFor(other, "get").storyToken == secondPlayer.storyToken)
removing(player) removing(other) studio = false
stored = nil added(player) failToken = true
local noToken = call("start", nil, 0)
assert(noToken.ok and noToken.storyToken == nil and noToken.state.version == 1 and stored.version == 1)
assert(same(first.state, noToken.state) and first.message == noToken.message and same(savedWithToken, stored), "token issuance must not change trade or saved snapshot")
assert(call("get").ok and call("get").storyToken == nil)
failToken = false removing(player)
-- Review-only day counts follow confirmed closures, never the persistent snapshot.
stored = rules.newState(true)
stored.itemId = nil
stored.displayed = nil
stored.unknown = {nested = "preserve"}
added(player)
local initial = call("get")
assert(initial.trial.day == 1 and initial.trial.customers == 0 and initial.trial.sales == 0)
local version = initial.state.version
local function step(action, value)
    local result = call(action, value, version)
    assert(result.ok, result.message)
    version = result.state.version
    assert(stored.trial == nil and stored.unknown.nested == "preserve" and stored.displayed == nil)
    return result
end
for customer = 1, 9 do
    if customer > 1 then
        local nextResult = step("next")
        assert(nextResult.trial.day == math.floor((customer - 1) / 3) + 1)
        assert(nextResult.trial.customers == (customer - 1) % 3)
    end
    step("start")
    local closed
    if customer <= 3 then
        step("negotiate")
        step("offer", 350)
        step("observe")
        assert(step("store").trial.sales == customer)
        closed = step("sell", "collector")
    else
        closed = step("decline")
    end
    assert(closed.trial.customers == (customer - 1) % 3 + 1)
    assert(closed.trial.sales == (customer <= 3 and customer or 0))
    assert(closed.trial.complete == (customer == 9))
    local duplicate = call(customer <= 3 and "sell" or "decline", customer <= 3 and "collector" or nil, version - 1)
    assert(not duplicate.ok and call("get").trial.customers == closed.trial.customers)
end
step("next")
assert(step("start").trial.complete)
assert(step("decline").trial.customers == 3)
removing(player)
added(player)
local resumed = call("get")
assert(resumed.trial.day == 1 and resumed.trial.customers == 0 and not resumed.trial.complete)
assert(resumed.state.phase == "closed" and resumed.state.unknown.nested == "preserve")
removing(player)
-- Resuming an already purchased item counts its open sell choice only in this session.
stored = rules.newState()
assert(rules.apply(stored, "negotiate"))
assert(rules.apply(stored, "offer", 350))
assert(rules.apply(stored, "observe"))
assert(rules.apply(stored, "store"))
added(player)
assert(call("get").trial.sales == 1)
removing(player)
-- A conflicted or ambiguous write never publishes an unconfirmed tally.
stored = rules.newState()
added(player)
stored.money = 900
assert(not call("decline", nil, 0).ok and not call("get").ok)
removing(player)
stored = rules.newState()
added(player)
mode = "uncertain"
assert(not call("decline", nil, 0).ok and stored.result == "declined")
assert(not call("get").ok)
mode = "normal"
removing(player) added(player)
local ambiguousResume = call("get")
assert(ambiguousResume.state.result == "declined" and ambiguousResume.trial.customers == 0)
removing(player)
print("CurioServer: mocked persistence, replay, concurrency, rate limit and trial progress passed")
