-- A review-only v3 wrapper fences older v1/v2 writers from persisted exhibitions.
local Base = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioProgressEnvelope"))
local Persistent = {}
local marker, previousMarker, oldMarker = "curio-progress-envelope-v3", "curio-progress-envelope-v2", "curio-progress-envelope-v1"
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {} for key, item in pairs(value) do result[key] = copy(item) end return result
end
local function validLedger(ledger)
    if type(ledger) ~= "table" or ledger.version ~= 1 or type(ledger.historyUnknown) ~= "boolean" or type(ledger.types) ~= "table" then return false end
    for _, id in {"musicBox", "pocketWatch", "paperLantern", "teaCup", "deskPhone", "compass"} do
        local value = ledger.types[id]
        if value ~= nil and value ~= true then return false end
    end
    return true
end
-- A missing key does not prove that no earlier record ever existed.
function Persistent.freshLedger() return {version=1, historyUnknown=true, types={}} end
function Persistent.unknownLedger() return {version=1, historyUnknown=true, types={}} end
function Persistent.fresh() return Base.fresh() end
function Persistent.afterLegacy(...) return Base.afterLegacy(...) end
function Persistent.decode(raw, rules)
    if type(raw) ~= "table" then return nil end
    local wrapper = raw.phase == nil and (raw.format == previousMarker or raw.format == oldMarker or raw.format == marker)
    if wrapper and raw.format ~= marker and raw.exhibition ~= nil then return nil end
    if wrapper and raw.format == marker then
        if not validLedger(raw.exhibition) then return nil end
        local legacyView = copy(raw)
        legacyView.format, legacyView.exhibition = previousMarker, nil
        local trade, progress = Base.decode(legacyView, rules)
        if not trade then return nil end
        return trade, progress, copy(raw.exhibition)
    end
    local trade, progress = Base.decode(raw, rules)
    if not trade then return nil end
    return trade, progress, Persistent.unknownLedger()
end
function Persistent.encode(trade, progress, rules, previous, ledger)
    if not validLedger(ledger) then return nil end
    if previous ~= nil and not Persistent.decode(previous, rules) then return nil end
    local wrapper = type(previous) == "table" and previous.phase == nil and (previous.format == marker or previous.format == previousMarker or previous.format == oldMarker)
    if wrapper and previous.format ~= marker and previous.exhibition ~= nil then return nil end
    local prior = wrapper and copy(previous) or previous
    if wrapper and previous.format == marker then prior.format, prior.exhibition = previousMarker, nil end
    local out = Base.encode(trade, progress, rules, prior)
    if not out then return nil end
    out.format, out.exhibition = marker, copy(ledger)
    return out
end
function Persistent.record(ledger, id)
    if not validLedger(ledger) then return nil end
    local nextLedger = copy(ledger)
    if id == "musicBox" or id == "pocketWatch" or id == "paperLantern" or id == "teaCup" or id == "deskPhone" or id == "compass" then nextLedger.types[id] = true end
    return nextLedger
end
return Persistent
