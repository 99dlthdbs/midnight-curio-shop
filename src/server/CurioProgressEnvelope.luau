-- Versioned envelope for the three-day server; old servers reject the wrapper.
-- The wrapper preserves every field in the original trade snapshot, including unknown keys.
local Envelope = {}
local oldMarker = "curio-progress-envelope-v1"
local marker = "curio-progress-envelope-v2"

local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, item in pairs(value) do out[key] = copy(item) end
    return out
end
local function integer(value, min, max)
    return type(value) == "number" and value == value and value % 1 == 0 and value >= min and value <= max
end
local function validProgress(p)
    if type(p) ~= "table" then return false end
    if p.status == "legacy" then return p.sales == nil end
    if p.status ~= "active" and p.status ~= "complete" then return false end
    if not integer(p.day, 1, 3) or not integer(p.customers, 0, 3) then return false end
    if p.sales ~= "unknown" and (not integer(p.sales, 0, 2) or p.sales > p.customers) then return false end
    if p.status == "complete" then return p.day == 3 and p.customers == 3 end
    return not (p.day == 3 and p.customers == 3)
end
local function consistent(trade, progress)
    if progress.status == "complete" or (progress.status == "active" and progress.customers == 3) then
        return trade.phase == "closed"
    end
    return true
end
local function active()
    return {status = "active", day = 1, customers = 0, sales = 0}
end
function Envelope.fresh() return active() end

-- Keep complete snapshots so the caller can compare them in the same UpdateAsync.
function Envelope.decode(raw, rules)
    if type(raw) ~= "table" then return nil end
    local wrapped = raw.phase == nil and (raw.format == marker or raw.format == oldMarker)
    local trade = copy(wrapped and raw.trade or raw)
    if type(trade) ~= "table" then return nil end
    if not wrapped and type(trade.phase) == "string" and string.sub(trade.phase, 1, 7) == "curio2:" then
        trade.phase = string.sub(trade.phase, 8)
    end
    if not rules.validState(trade) then return nil end
    if wrapped then
        local progress = copy(raw.progress)
        if raw.format == oldMarker then
            if type(progress) ~= "table" or progress.sales ~= nil then return nil end
            if progress.status ~= "legacy" then progress.sales = "unknown" end
        end
        if not validProgress(progress) or not consistent(trade, progress) then return nil end
        return trade, progress
    end
    return trade, {status = "legacy"}
end

function Envelope.encode(trade, progress, rules, previous)
    if not rules.validState(trade) or not validProgress(progress) or not consistent(trade, progress) then return nil end
    local result = type(previous) == "table" and previous.phase == nil and (previous.format == marker or previous.format == oldMarker) and copy(previous) or {}
    result.format = marker
    result.trade = copy(trade)
    result.progress = copy(progress)
    return result
end

-- A historical record starts counting only once its already-open trade is over.
function Envelope.afterLegacy(progress, before, after, action)
    if type(progress) ~= "table" or progress.status ~= "legacy" then return nil end
    if before.phase == "waiting" or (before.phase == "closed" and action == "next" and after.phase == "waiting") then
        local result = copy(progress)
        result.status, result.day, result.customers, result.sales = "active", 1, 0, 0
        return result
    end
    return copy(progress)
end
return Envelope
