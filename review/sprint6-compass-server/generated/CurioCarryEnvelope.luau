-- Review-only v6: the current purchased trade remains the authoritative item.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioPendingEnvelope"))
local Carry = {capacity = Previous.capacity, limit = Previous.limit}
local oldMarker, marker = "curio-progress-envelope-v5", "curio-progress-envelope-v6"
local function copy(value)
    if type(value) ~= "table" then return value end
    local out={} for k,v in pairs(value) do out[k]=copy(v) end return out
end
local function valid(carry, trade, trial, pending)
    if carry == nil then return true end
    if type(carry) ~= "table" or carry.version ~= 1 or type(carry.final) ~= "boolean"
        or type(carry.sourceDay) ~= "number" or carry.sourceDay % 1 ~= 0 or carry.sourceDay < 1 or carry.sourceDay > 3
        or (trade.phase ~= "night" and trade.phase ~= "sell") or not trade.owned
        or trial.status ~= "active" then return false end
    if carry.final then
        return carry.sourceDay == 3 and trial.day == 3 and type(trial.customers) == "number" and trial.customers >= 0 and trial.customers <= 2
            and type(trial.sales) == "number" and trial.sales + pending.daySales == 2
    end
    local nextDay = carry.sourceDay == 3 and 1 or carry.sourceDay + 1
    return trial.day == nextDay and trial.customers == 0 and trial.sales == 0 and pending.daySales == 0
end
function Carry.freshLedger() return Previous.freshLedger() end
Carry.fresh, Carry.afterLegacy, Carry.record = Previous.fresh, Previous.afterLegacy, Previous.record
function Carry.decode(raw,rules)
    local prior=copy(raw)
    local carry
    if type(prior) == "table" and prior.phase == nil and prior.format == marker then
        if type(prior.exhibition) ~= "table" or type(prior.exhibition.pending) ~= "table" then return nil end
        carry=prior.exhibition.pending.currentCarry
        prior.exhibition.pending.currentCarry=nil
        prior.format=oldMarker
    elseif type(prior) == "table" and prior.phase == nil and type(prior.exhibition) == "table"
        and type(prior.exhibition.pending) == "table" and prior.exhibition.pending.currentCarry ~= nil then
        return nil
    end
    local trade,trial,ledger=Previous.decode(prior,rules)
    if not trade or not valid(carry,trade,trial,ledger.pending) then return nil end
    ledger.pending.currentCarry=copy(carry)
    return trade,trial,ledger
end
function Carry.encode(trade,trial,rules,previous,ledger)
    if not ledger or not ledger.pending or not valid(ledger.pending.currentCarry,trade,trial,ledger.pending) then return nil end
    if previous ~= nil and not Carry.decode(previous,rules) then return nil end
    local prior=copy(previous)
    if type(prior) == "table" and prior.phase == nil and prior.format == marker then
        prior.format=oldMarker
        prior.exhibition.pending.currentCarry=nil
    end
    local clean=copy(ledger)
    clean.pending.currentCarry=nil
    local out=Previous.encode(trade,trial,rules,prior,clean)
    if not out then return nil end
    out.format=marker
    out.exhibition.pending.currentCarry=copy(ledger.pending.currentCarry)
    return out
end
return Carry
