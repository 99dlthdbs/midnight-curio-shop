local Envelope = require("../src/server/CurioProgressEnvelope")
local Rules = require("../src/shared/CurioRules")
local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {} for k, v in pairs(value) do out[k] = copy(v) end return out
end
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local old = Rules.newState()
old.itemId, old.displayed = nil, nil
old.unknown = {nested = {value = 17}}
old.format = "curio-progress-envelope-v1" -- a legacy unknown key cannot be mistaken for an envelope
local state, progress = Envelope.decode(old, Rules)
assert(state and progress.status == "legacy" and state.displayed == nil and same(state.unknown, old.unknown))
local encoded = assert(Envelope.encode(state, progress, Rules))
assert(same(encoded.trade, old) and same(old.unknown, encoded.trade.unknown))
encoded.futureEnvelopeField = {keep = true}
local decoded, loaded = Envelope.decode(encoded, Rules)
assert(same(decoded, old) and loaded.status == "legacy")
assert(Envelope.afterLegacy(loaded, decoded, decoded, "get").status == "legacy")
local closed = copy(decoded)
assert(Rules.apply(closed, "decline"))
assert(Envelope.afterLegacy(loaded, decoded, closed, "decline").status == "legacy")
local waiting = copy(closed)
assert(Rules.apply(waiting, "next"))
local start = Envelope.afterLegacy(loaded, closed, waiting, "next")
assert(start.status == "active" and start.day == 1 and start.customers == 0)
assert(waiting.money == old.money and waiting.displayed == nil and same(waiting.unknown, old.unknown))
local updated = assert(Envelope.encode(waiting, start, Rules, encoded))
assert(updated.futureEnvelopeField.keep and updated.trade.unknown.nested.value == 17)
assert(not Rules.validState(updated), "old servers must reject the wrapper")
local resumed, resumedProgress = Envelope.decode(updated, Rules)
assert(same(resumed, waiting) and same(resumedProgress, start))
local bad = copy(updated) bad.progress.customers = 4
assert(Envelope.decode(bad, Rules) == nil)
bad = copy(updated) bad.progress = {status = "complete", day = 2, customers = 3, opportunities = 2}
assert(Envelope.decode(bad, Rules) == nil)
local completed = {status = "complete", day = 3, customers = 3, opportunities = 2}
assert(Envelope.encode(waiting, completed, Rules) == nil)
assert(Envelope.decode(assert(Envelope.encode(closed, completed, Rules)), Rules))
local tagged = copy(old) tagged.phase = "curio2:inspect"
assert(Envelope.decode(tagged, Rules).phase == "inspect")
-- Simulated exact-snapshot compare, including unknown fields and a lost response.
local saved = copy(encoded)
local expectedA, expectedB = copy(saved), copy(saved)
local function commit(expected, value, lost)
    if not same(expected, saved) then return false end
    saved = copy(value)
    if lost then return false end
    return true
end
assert(not commit(expectedA, updated, true))
assert(not commit(expectedA, updated, false) and not commit(expectedB, updated, false))
assert(same(saved, updated))
print("CurioProgressEnvelope: codec, legacy boundary and snapshot model passed")
