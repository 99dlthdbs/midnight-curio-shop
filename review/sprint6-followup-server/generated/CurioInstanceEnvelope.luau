-- Review-only v4 envelope: older writers must reject, never silently drop records.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioPersistentEnvelope"))
local InstanceEnvelope = {limit = 40}
local v3, v4 = "curio-progress-envelope-v3", "curio-progress-envelope-v4"
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {} for k, v in pairs(value) do result[k] = copy(v) end return result
end
local function validInstances(instances)
    if type(instances) ~= "table" or instances.version ~= 1 or type(instances.records) ~= "table" then return false end
    local n, seen = #instances.records, {}
    if n > InstanceEnvelope.limit then return false end
    for k in pairs(instances.records) do
        if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > n then return false end
    end
    for i = 1, n do
        local r = instances.records[i]
        if type(r) ~= "table" or type(r.id) ~= "string" or #r.id == 0 or #r.id > 80 or seen[r.id]
            or (r.item ~= "musicBox" and r.item ~= "pocketWatch" and r.item ~= "paperLantern" and r.item ~= "teaCup" and r.item ~= "deskPhone" and r.item ~= "compass") then return false end
        seen[r.id] = true
    end
    return true
end
function InstanceEnvelope.freshLedger()
    local ledger = Previous.freshLedger()
    ledger.instances = {version = 1, records = {}}
    return ledger
end
InstanceEnvelope.fresh = Previous.fresh
InstanceEnvelope.afterLegacy = Previous.afterLegacy
function InstanceEnvelope.decode(raw, rules)
    local prior = copy(raw)
    local instances
    if type(prior) == "table" and prior.phase == nil and prior.format == v4 then
        if type(prior.exhibition) ~= "table" or not validInstances(prior.exhibition.instances) then return nil end
        instances = prior.exhibition.instances
        prior.exhibition.instances = nil
        prior.format = v3
    elseif type(prior) == "table" and prior.phase == nil and prior.format == v3
        and type(prior.exhibition) == "table" and prior.exhibition.instances ~= nil then
        return nil -- This previously unknown field belongs to someone else.
    end
    local trade, progress, ledger = Previous.decode(prior, rules)
    if not trade then return nil end
    ledger.instances = instances or {version = 1, records = {}}
    return trade, progress, ledger
end
function InstanceEnvelope.encode(trade, progress, rules, previous, ledger)
    if not ledger or not validInstances(ledger.instances) then return nil end
    if previous ~= nil and not InstanceEnvelope.decode(previous, rules) then return nil end
    local prior = copy(previous)
    if type(prior) == "table" and prior.phase == nil and prior.format == v4 then
        prior.format, prior.exhibition.instances = v3, nil
    end
    local legacyLedger = copy(ledger)
    legacyLedger.instances = nil
    local out = Previous.encode(trade, progress, rules, prior, legacyLedger)
    if not out then return nil end
    out.format, out.exhibition.instances = v4, copy(ledger.instances)
    return out
end
function InstanceEnvelope.record(ledger, item, id)
    if not ledger or not validInstances(ledger.instances) then return nil end
    local result = copy(ledger)
    if item == nil then return result end -- old in-flight, unspecified item stays unknown
    if item ~= "musicBox" and item ~= "pocketWatch" and item ~= "paperLantern" and item ~= "teaCup" and item ~= "deskPhone" and item ~= "compass" then return nil end
    if #result.instances.records >= InstanceEnvelope.limit then return nil, "full" end
    if type(id) ~= "string" or #id == 0 or #id > 80 then return nil end
    for _, record in ipairs(result.instances.records) do if record.id == id then return nil end end
    table.insert(result.instances.records, {id = id, item = item})
    return result
end
return InstanceEnvelope
