local Rules = require("../src/shared/CurioRules")

for _, case in { { false, false, 350 }, { true, false, 370 }, { false, true, 330 }, { true, true, 350 } } do
	local state = Rules.newState()
	state.discovered.mark, state.discovered.repair = case[1], case[2]
	state.disclosed.mark, state.disclosed.repair = case[1], case[2]
	local info = Rules.priceInfo(state)
	assert(info.expected == case[3] and info.base + (case[1] and info.mark or 0) + (case[2] and info.repair or 0) == info.expected)
	local ok, message = Rules.apply(state, "negotiate")
	assert(ok and string.find(message, tostring(info.expected), 1, true))
	assert(Rules.apply(state, "offer", math.ceil(info.expected * 0.95)))
	assert(state.phase == "night" and Rules.validState(state))
end

local function act(state, action, value)
	local ok, message = Rules.apply(state, action, value)
	assert(ok, message)
	assert(Rules.validState(state), "invalid state after " .. action)
end

local trial = Rules.newState()
act(trial, "answer", { clue = "mark", answer = "diamond-dot-diamond" })
assert(trial.appraisalMistakes == 1 and not trial.discovered.mark)
assert(not Rules.apply(trial, "answer", { clue = "mark", answer = "invalid" }))
assert(trial.appraisalMistakes == 1)
act(trial, "answer", { clue = "mark", answer = "dot-diamond-dot" })
assert(trial.discovered.mark and trial.appraisalMistakes == 1)
assert(not Rules.apply(trial, "answer", { clue = "mark", answer = "dot-diamond-dot" }))
local state = Rules.newState()
assert(state.estimate == nil)
assert(not Rules.apply(state, "estimate", -10))
assert(not Rules.apply(state, "estimate", 0/0))
act(state, "estimate", 700)
assert(state.estimate == 700)
act(state, "answer", { clue = "mark", answer = "dot-diamond-dot" })
act(state, "answer", { clue = "repair", answer = "3" })
act(state, "disclose", "mark")
act(state, "disclose", "repair")
act(state, "negotiate")
act(state, "offer", 320)
assert(state.phase == "counter" and state.counter == 333)
assert(state.estimate == 700)
act(state, "counterAccept")
assert(state.money == 667 and state.owned and not state.hiddenMark)
act(state, "observe")
act(state, "store")
act(state, "sell", "collector")
assert(state.money == 1167 and not state.owned and state.result == "collector")
assert(state.salePrice == 500)
assert(Rules.saleSummary(state) == "산 가격: 333코인\n판 가격: 500코인\n번 돈: 167코인")
assert(not Rules.apply(state, "sell", "collector"))

local hidden = Rules.newState()
act(hidden, "answer", { clue = "mark", answer = "dot-diamond-dot" })
act(hidden, "answer", { clue = "repair", answer = "3" })
act(hidden, "disclose", "repair")
act(hidden, "negotiate")
act(hidden, "offer", 320)
assert(hidden.money == 680 and hidden.hiddenMark and not hidden.hiddenRepair)
assert(not Rules.apply(hidden, "store"))

local rejected = Rules.newState()
act(rejected, "negotiate")
assert(not Rules.apply(rejected, "offer", -1))
assert(not Rules.apply(rejected, "offer", 0/0))
for _ = 1, 3 do act(rejected, "offer", 1) end
assert(rejected.phase == "closed" and rejected.offers == 3)

local lastCounter = Rules.newState()
act(lastCounter, "negotiate")
act(lastCounter, "offer", 1)
act(lastCounter, "offer", 1)
act(lastCounter, "offer", 320)
assert(lastCounter.phase == "counter" and lastCounter.counter == 333 and lastCounter.offers == 3)
act(lastCounter, "counterAccept")
assert(lastCounter.money == 667 and lastCounter.owned)

local lastRefusal = Rules.newState()
act(lastRefusal, "negotiate")
act(lastRefusal, "offer", 1)
act(lastRefusal, "offer", 1)
act(lastRefusal, "offer", 320)
act(lastRefusal, "counterReject")
assert(lastRefusal.phase == "closed" and not lastRefusal.owned)

local poor = Rules.newState()
poor.money = 320
act(poor, "negotiate")
act(poor, "offer", 320)
assert(not Rules.apply(poor, "counterAccept"))
assert(poor.phase == "counter" and poor.money == 320 and not poor.owned)
assert(not Rules.apply(Rules.newState(), "disclose", "mark"))
local olderState = Rules.newState()
olderState.estimate = nil
act(olderState, "estimate", 425)
assert(olderState.estimate == 425)

assert(Rules.validState(Rules.newState()))
assert(not Rules.validState({ version = 0, phase = "inspect" }))
local malformed = Rules.newState()
malformed.money = 0/0
assert(not Rules.validState(malformed))
malformed = Rules.newState()
malformed.disclosed.mark = true
assert(not Rules.validState(malformed))
assert(not Rules.apply(Rules.newState(), "next"))
act(rejected, "next")
act(rejected, "start")
assert(rejected.money == 1000 and rejected.phase == "inspect" and rejected.displayed == 0)
assert(Rules.validState(state))
state.legacy = { important = "persist", nested = { count = 2 } }
state.discovered.extra = { saved = true }
state.disclosed.extra = "persist"
local oldDay, oldVersion = state.day, state.version
act(state, "next")
act(state, "start")
assert(state.phase == "inspect" and state.money == 1167 and state.displayed == 0)
assert(state.day == oldDay and state.version == oldVersion)
assert(state.legacy.important == "persist" and state.legacy.nested.count == 2)
assert(state.discovered.extra.saved and state.disclosed.extra == "persist")
local fresh = Rules.newState()
for _, key in { "phase", "result", "offers", "counter", "owned", "appraisalMistakes", "hiddenMark", "hiddenRepair", "observed", "stable" } do
	assert(state[key] == fresh[key], "next did not reset " .. key)
end
assert(not state.discovered.mark and not state.discovered.repair and not state.disclosed.mark and not state.disclosed.repair)
assert(state.estimate == nil and state.purchasePrice == nil and state.salePrice == nil)
act(state, "negotiate")
act(state, "offer", 350)
act(state, "observe")
act(state, "store")
act(state, "display")
assert(state.money == 817 and state.displayed == 1 and state.owned and Rules.validState(state))
assert(not Rules.apply(state, "display"))
act(state, "next")
act(state, "start")
assert(state.money == 817 and state.displayed == 1 and not state.owned and state.day == 3)
act(state, "negotiate")
act(state, "offer", 350)
act(state, "observe")
act(state, "store")
act(state, "sell", "collector")
assert(state.money == 967 and state.displayed == 1 and not state.owned)
local legacy = Rules.newState()
act(legacy, "negotiate")
act(legacy, "offer", 350)
act(legacy, "observe")
act(legacy, "store")
act(legacy, "display")
legacy.displayed, legacy.purchasePrice = nil, nil
assert(Rules.validState(legacy))
act(legacy, "next")
assert(legacy.displayed == nil)
local declined = Rules.newState()
declined.displayed = 2
act(declined, "decline")
assert(declined.money == 1000 and declined.result == "declined" and declined.displayed == 2)
assert(not Rules.apply(declined, "decline"))
act(declined, "next")
act(declined, "start")
assert(declined.money == 1000 and declined.displayed == 2 and declined.phase == "inspect")
assert(not Rules.apply(declined, "next"))
local invalidCounter = Rules.newState()
invalidCounter.phase, invalidCounter.counter = "counter", 1
assert(not Rules.validState(invalidCounter))
invalidCounter.offers = 1
assert(not Rules.validState(invalidCounter))
local declineCounter = Rules.newState()
declineCounter.displayed = 2
act(declineCounter, "negotiate")
act(declineCounter, "offer", 320)
assert(declineCounter.phase == "counter" and declineCounter.counter == 333)
act(declineCounter, "decline")
assert(declineCounter.counter == 0 and declineCounter.money == 1000 and declineCounter.displayed == 2)
assert(not Rules.apply(declineCounter, "decline"))
act(declineCounter, "next")
act(declineCounter, "start")
assert(declineCounter.phase == "inspect" and declineCounter.money == 1000 and declineCounter.displayed == 2)
print("CurioRules: all scenarios passed")

for _, case in {
	{ "general", 340, 350, "번 돈: 10코인" },
	{ "general", 360, 350, "잃은 돈: 10코인" },
	{ "general", 350, 350, "차이: 0코인" },
	{ "collector", 500, 500, "차이: 0코인" },
} do
	local sale = Rules.newState()
	act(sale, "negotiate")
	act(sale, "offer", case[2])
	act(sale, "observe")
	act(sale, "store")
	act(sale, "sell", case[1])
	assert(sale.salePrice == case[3])
	assert(string.find(Rules.saleSummary(sale), case[4], 1, true))
	local legacy = table.clone(sale)
	legacy.salePrice = nil
	assert(Rules.validState(legacy))
	assert(Rules.saleSummary(legacy) == "산 가격: " .. case[2] .. "코인\n판 가격: 확인 안 됨\n차이: 확인 안 됨")
	legacy.purchasePrice = nil
	assert(Rules.saleSummary(legacy) == "산 가격: 확인 안 됨\n판 가격: 확인 안 됨\n차이: 확인 안 됨")
	legacy.salePrice = case[3]
	assert(Rules.saleSummary(legacy) == "산 가격: 확인 안 됨\n판 가격: " .. case[3] .. "코인\n차이: 확인 안 됨")
	act(sale, "next")
	assert(sale.salePrice == nil and Rules.saleSummary(sale) == nil)
end
assert(Rules.saleSummary(declined) == nil)
assert(Rules.saleSummary({ phase = "closed", result = "display" }) == nil)
assert(Rules.saleSummary({ phase = "closed", result = "declined" }) == nil)
assert(Rules.saleSummary({ phase = "sell", result = "" }) == nil)
local invalidSale = Rules.newState()
invalidSale.salePrice = 500
assert(not Rules.validState(invalidSale) and Rules.saleSummary(invalidSale) == nil)

-- Display count is a stored aggregate; repeated displays do not affect sale or decline.
local collection = Rules.newState()
collection.money = 2000
for expected = 1, 2 do
	act(collection, "negotiate")
	act(collection, "offer", 350)
	act(collection, "observe")
	act(collection, "store")
	act(collection, "display")
	assert(collection.displayed == expected)
	assert(not Rules.apply(collection, "display") and collection.displayed == expected)
	act(collection, "next")
	act(collection, "start")
end
act(collection, "decline")
assert(collection.displayed == 2)
act(collection, "next")
act(collection, "start")
act(collection, "negotiate")
act(collection, "offer", 350)
act(collection, "observe")
act(collection, "store")
act(collection, "sell", "collector")
assert(collection.displayed == 2)

-- Item identity is server state: each outcome alternates only at next.
for _, outcome in { "decline", "display", "general" } do
	local s = Rules.newState(true)
	s.legacy = { nested = { keep = true } }
	assert(s.itemId == "musicBox")
	act(s, "start")
	if outcome == "decline" then
		act(s, "decline")
	else
		act(s, "negotiate")
		act(s, "offer", 350)
		act(s, "observe")
		act(s, "store")
		act(s, outcome == "display" and "display" or "sell", outcome == "general" and "general" or nil)
	end
	local balance, displayed = s.money, s.displayed
	assert(s.itemId == "musicBox")
	act(s, "next")
	assert(s.itemId == "pocketWatch" and s.money == balance and s.displayed == displayed and s.legacy.nested.keep)
	act(s, "start")
	act(s, "answer", { clue = "mark", answer = "diamond" })
	assert(not s.discovered.mark and s.appraisalMistakes == 1)
	act(s, "answer", { clue = "mark", answer = "star" })
	assert(s.discovered.mark and not Rules.apply(s, "answer", { clue = "mark", answer = "star" }))
	if outcome == "decline" then
		act(s, "decline")
	else
		act(s, "answer", { clue = "repair", answer = "3" })
		act(s, "negotiate")
		act(s, "offer", 350)
		act(s, "observe")
		act(s, "store")
		act(s, outcome == "display" and "display" or "sell", outcome == "general" and "general" or nil)
		balance = balance - 350 + (outcome == "general" and 350 or 0)
		displayed += outcome == "display" and 1 or 0
	end
	assert(s.money == balance and s.displayed == displayed)
	act(s, "next")
	assert(s.itemId == "musicBox" and s.money == balance and s.displayed == displayed)
end
local badItem = Rules.newState()
badItem.itemId = "unknown"
assert(not Rules.validState(badItem))
local oldItem = Rules.newState()
oldItem.itemId, oldItem.displayed = nil, nil
act(oldItem, "negotiate")
act(oldItem, "offer", 350)
act(oldItem, "observe")
act(oldItem, "store")
act(oldItem, "display")
assert(oldItem.itemId == nil and oldItem.displayed == nil and Rules.validState(oldItem))
act(oldItem, "next")
assert(oldItem.itemId == "pocketWatch" and oldItem.displayed == nil)
