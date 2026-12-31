-- Review-only v5: pending purchases are private and older readers must refuse them.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioInstanceEnvelope"))
local Pending = {capacity = 40, limit = Previous.limit}
local oldMarker, marker = "curio-progress-envelope-v4", "curio-progress-envelope-v5"
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {} for k,v in pairs(value) do result[k] = copy(v) end return result
end
local function integer(n, lo, hi) return type(n) == "number" and n == n and n % 1 == 0 and n >= lo and n <= hi end
local function validPending(pending, rules)
    if type(pending) ~= "table" or pending.version ~= 1 or not integer(pending.daySales, 0, 2) or type(pending.records) ~= "table" then return false end
    local n, seen = #pending.records, {}
    for k in pairs(pending.records) do if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > n then return false end end
    for i=1,n do
        local r = pending.records[i]
        if type(r) ~= "table" or type(r.id) ~= "string" or #r.id == 0 or #r.id > 80 or seen[r.id] or type(r.ready) ~= "boolean"
            or type(r.origin) ~= "table" or type(r.trade) ~= "table"
            or not rules.validState(r.origin) or not rules.validState(r.trade)
            or (r.origin.phase ~= "night" and r.origin.phase ~= "sell") or not r.origin.owned
            or (r.trade.phase ~= "night" and r.trade.phase ~= "sell") or not r.trade.owned
            or (r.origin.itemId ~= "musicBox" and r.origin.itemId ~= "pocketWatch" and r.origin.itemId ~= "paperLantern" and r.origin.itemId ~= "teaCup" and r.origin.itemId ~= "deskPhone" and r.origin.itemId ~= "compass")
            or r.trade.itemId ~= r.origin.itemId then return false end
        seen[r.id] = true
    end
    return true
end
local function validCombined(ledger, trial, rules, trade)
    if not ledger or not validPending(ledger.pending, rules) then return false end
    local seen={}
    for _,r in ipairs(ledger.instances.records) do seen[r.id]=true end
    local heldFound=false
    for _,r in ipairs(ledger.pending.records) do
        if seen[r.id] then return false end
        if trade and trade.result == "held" and r.id == trade.pendingHoldId and r.origin.itemId == trade.itemId then heldFound=true end
    end
    if trade and trade.result == "held" and not heldFound then return false end
    if trial.status == "legacy" and ledger.pending.daySales ~= 0 then return false end
    if trial.sales == "unknown" and ledger.pending.daySales ~= 0 then return false end
    if type(trial.sales) == "number" and trial.sales + ledger.pending.daySales > 2 then return false end
    return true
end
function Pending.freshLedger()
    local out=Previous.freshLedger()
    out.pending={version=1, daySales=0, records={}}
    return out
end
Pending.fresh = Previous.fresh
Pending.afterLegacy = Previous.afterLegacy
function Pending.decode(raw, rules)
    local prior=copy(raw)
    local pending
    if type(prior) == "table" and prior.phase == nil and prior.format == marker then
        if type(prior.exhibition) ~= "table" then return nil end
        pending=prior.exhibition.pending
        if not validPending(pending,rules) then return nil end
        prior.exhibition.pending=nil
        prior.format=oldMarker
    elseif type(prior) == "table" and prior.phase == nil and prior.format ~= marker
        and type(prior.exhibition) == "table" and prior.exhibition.pending ~= nil then
        return nil
    end
    local trade,trial,ledger=Previous.decode(prior,rules)
    if not trade then return nil end
    ledger.pending=copy(pending or {version=1,daySales=0,records={}})
    if not validCombined(ledger,trial,rules,trade) then return nil end
    return trade,trial,ledger
end
function Pending.encode(trade,trial,rules,previous,ledger)
    if not validCombined(ledger,trial,rules,trade) then return nil end
    if previous ~= nil and not Pending.decode(previous,rules) then return nil end
    local prior=copy(previous)
    if type(prior) == "table" and prior.phase == nil and prior.format == marker then
        prior.format=oldMarker
        prior.exhibition.pending=nil
    end
    local oldLedger=copy(ledger)
    oldLedger.pending=nil
    local out=Previous.encode(trade,trial,rules,prior,oldLedger)
    if not out then return nil end
    out.format=marker
    out.exhibition.pending=copy(ledger.pending)
    return out
end
function Pending.record(...) return Previous.record(...) end
function Pending.clone(value) return copy(value) end
return Pending
