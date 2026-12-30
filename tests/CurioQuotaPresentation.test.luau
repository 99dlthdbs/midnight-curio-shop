local fs = require("@lune/fs")
local luau = require("@lune/luau")
local src = fs.readFile("src/client/CurioClient.client.luau")
local first = assert(src:find("local function quotaBlocked()", 1, true))
local last = assert(src:find("local function recordSelectionScroll", first, true))
local functions = src:sub(first, last - 1)
local factory = luau.load("local trial\n" .. functions .. "\nreturn function(value) trial = value; return quotaBlocked(), quotaReason(), trialText() end")()
local blocked, reason, text = factory({status = "active", day = 1, customers = 2, sales = 2})
assert(blocked and reason:find("기회", 1, true) and reason:find("안 살래요", 1, true) and text:find("2/2", 1, true))
blocked, reason, text = factory({status = "active", day = 2, customers = 1, sales = "unknown"})
assert(blocked and reason:find("확인할 수 없어요", 1, true) and text:find("확인 안 됨", 1, true))
assert(not factory({status = "active", day = 2, customers = 1, sales = 1}))
assert(not factory({status = "legacy"}))
local start = assert(src:find([[if not quotaBlocked() then button("Negotiate"]], 1, true))
local line = src:sub(start, assert(src:find("\n", start, true)) - 1)
for _, isBlocked in {true, false} do
    local created = 0
    local env = {quotaBlocked = function() return isBlocked end, button = function(name) assert(name == "Negotiate") created += 1 end, invoke = function() end}
    luau.load(line, {environment = env})()
    assert(created == (isBlocked and 0 or 1))
end
assert(src:find("decline.Visible = state.phase == \"inspect\"", 1, true))
print("CurioQuotaPresentation: reason, unknown count and inspect/decline controls passed")
