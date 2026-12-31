-- Review-only v8: preserve the entire pending record when it becomes an exhibition.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioEarlyCloseEnvelope"))
local Envelope = {capacity=Previous.capacity, limit=Previous.limit}
local marker, oldMarker = "curio-progress-envelope-v8", "curio-progress-envelope-v7"
local function copy(value)
    if type(value) ~= "table" then return value end
    local out={} for key,item in pairs(value) do out[key]=copy(item) end return out
end
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for key,value in pairs(a) do if not same(value,b[key]) then return false end end
    for key in pairs(b) do if a[key]==nil then return false end end
    return true
end
local function valid(ledger,rules)
    if not ledger or not ledger.instances or type(ledger.instances.records)~="table" then return false end
    for _,shown in ipairs(ledger.instances.records) do
        local kept=shown.retainedPending
        if kept~=nil then
            if type(kept)~="table" or kept.id~=shown.id or type(kept.ready)~="boolean"
                or type(kept.origin)~="table" or type(kept.trade)~="table"
                or not rules.validState(kept.origin) or not rules.validState(kept.trade)
                or not kept.origin.owned or not kept.trade.owned
                or (kept.origin.phase~="night" and kept.origin.phase~="sell")
                or (kept.trade.phase~="night" and kept.trade.phase~="sell")
                or kept.origin.itemId~=shown.item or kept.trade.itemId~=shown.item
                or not same(shown.origin,kept.origin) then return false end
        end
    end
    return true
end
function Envelope.freshLedger() return Previous.freshLedger() end
Envelope.fresh,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.afterLegacy,Previous.record
function Envelope.decode(raw,rules)
    local prior=copy(raw)
    local isNew=type(prior)=="table" and prior.phase==nil and prior.format==marker
    if isNew then
        prior.format=oldMarker
    elseif type(prior)=="table" and prior.phase==nil and type(prior.exhibition)=="table"
        and type(prior.exhibition.instances)=="table" and type(prior.exhibition.instances.records)=="table" then
        -- A previously unknown name cannot become our field by accident.
        for _,shown in pairs(prior.exhibition.instances.records) do
            if type(shown)=="table" and shown.retainedPending~=nil then return nil end
        end
    end
    local trade,trial,ledger=Previous.decode(prior,rules)
    if not trade or not valid(ledger,rules) then return nil end
    return trade,trial,ledger
end
function Envelope.encode(trade,trial,rules,previous,ledger)
    if not valid(ledger,rules) or (previous~=nil and not Envelope.decode(previous,rules)) then return nil end
    local prior=copy(previous)
    if type(prior)=="table" and prior.phase==nil and prior.format==marker then prior.format=oldMarker end
    local out=Previous.encode(trade,trial,rules,prior,ledger)
    if not out then return nil end
    out.format=marker
    return out
end
return Envelope
