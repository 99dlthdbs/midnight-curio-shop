local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Rules = require("../src/shared/CurioRules")
local source = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(source:find("local function discoverySummary(s)", 1, true))
local last = assert(source:find("\nrender = function()", first, true))
local summary = luau.load(source:sub(first, last - 1) .. "\nreturn discoverySummary", {
    environment = {isWatch = function(s) return Rules.itemId(s) == "pocketWatch" end},
})()

for _, item in {"musicBox", "pocketWatch", "legacy"} do
    local state = Rules.newState()
    if item == "legacy" then state.itemId = nil else state.itemId = item end
    local markAnswer = item == "pocketWatch" and "star" or "dot-diamond-dot"
    local markText = item == "pocketWatch" and "찾은 표시: 별" or "찾은 표시: 점, 마름모, 점"
    assert(summary(state) == "")
    for _, clue in {"mark", "repair"} do
        local wrong = clue == "mark" and "diamond-dot-diamond" or "1"
        if item == "pocketWatch" and clue == "mark" then wrong = "diamond" end
        local before = summary(state)
        assert(Rules.apply(state, "answer", {clue = clue, answer = wrong}))
        assert(summary(state) == before, "a wrong answer must not reveal a clue")
        assert(Rules.apply(state, "answer", {clue = clue, answer = clue == "mark" and markAnswer or "3"}))
        if clue == "mark" then assert(summary(state) == markText) end
    end
    local expected = markText .. "\n찾은 자국: 세 줄"
    assert(summary(state) == expected)
    local expectedPrice = Rules.priceInfo(state).expected
    assert(Rules.apply(state, "disclose", "mark"))
    assert(summary(state) == expected and Rules.priceInfo(state).expected == expectedPrice + 20)
    assert(Rules.apply(state, "disclose", "mark"))
    assert(summary(state) == expected and Rules.priceInfo(state).expected == expectedPrice)
    assert(Rules.apply(state, "disclose", "repair"))
    assert(summary(state) == expected and Rules.priceInfo(state).expected == expectedPrice - 20)
    assert(Rules.apply(state, "disclose", "repair"))
    assert(summary(state) == expected and Rules.priceInfo(state).expected == expectedPrice)
    local version, mistakes = state.version, state.appraisalMistakes
    summary(state)
    assert(state.version == version and state.appraisalMistakes == mistakes, "reading is local and does not change state")
end

local tipStart = assert(source:find('\t\t\ttip.Text = "물건을 돌려 살펴봐요."', last, true))
local tipEnd = assert(source:find('\n\t\t\tlocal function clue(', tipStart, true))
local tipCode = source:sub(tipStart, tipEnd - 1)
for _, item in {"musicBox", "pocketWatch"} do
    local state = Rules.newState()
    state.itemId = item
    local env = {state = state, watch = item == "pocketWatch", tip = {}, Rules = Rules, discoverySummary = summary, quotaBlocked = function() return false end}
    local renderTip = luau.load(tipCode, {environment = env})
    renderTip()
    assert(not env.tip.Text:find("찾은 표시", 1, true) and not env.tip.Text:find("찾은 자국", 1, true))
    state.discovered.mark, state.discovered.repair = true, true
    renderTip()
    assert(env.tip.Text:find(summary(state), 1, true), "the inspect tool view exposes the confirmed summary")
    assert(not env.tip.Text:find("희망 가격", 1, true), "price effects stay on the tools rather than repeat in the description")
end
print("CurioDiscoverySummary: confirmed facts, retries, legacy item and disclosure passed")
