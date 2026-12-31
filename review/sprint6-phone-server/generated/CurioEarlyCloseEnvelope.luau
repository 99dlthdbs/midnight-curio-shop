-- Review candidate: record explicit early closes without inventing old history.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioCarryEnvelope"))
local Envelope = {capacity=Previous.capacity, limit=Previous.limit}
local marker, oldMarker = "curio-progress-envelope-v7", "curio-progress-envelope-v6"
local function copy(x)
    if type(x) ~= "table" then return x end
    local out={} for k,v in pairs(x) do out[k]=copy(v) end return out
end
local function integer(x, lo, hi) return type(x)=="number" and x==x and x%1==0 and x>=lo and x<=hi end
local function valid(log)
    if type(log)~="table" or log.version~=1 or not integer(log.cycle,0,1000000000)
        or type(log.previousUnknown)~="boolean" or type(log.entries)~="table" then return false end
    local count, seen=0,{}
    for k,e in pairs(log.entries) do
        count+=1
        if not integer(k,1,1000000000) or type(e)~="table" or not integer(e.cycle,0,log.cycle)
            or not integer(e.day,1,3) or not integer(e.completed,0,2) or e.skipped~=3-e.completed then return false end
        local key=tostring(e.cycle)..":"..tostring(e.day)
        if seen[key] then return false end
        seen[key]=true
    end
    return count==#log.entries
end
function Envelope.freshLedger()
    local ledger=Previous.freshLedger()
    ledger.pending.earlyCloseLog={version=1,cycle=0,previousUnknown=false,entries={}}
    return ledger
end
Envelope.fresh,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.afterLegacy,Previous.record
function Envelope.decode(raw,rules)
    local prior=copy(raw)
    local log
    if type(prior)=="table" and prior.phase==nil and prior.format==marker then
        if type(prior.exhibition)~="table" or type(prior.exhibition.pending)~="table" then return nil end
        log=prior.exhibition.pending.earlyCloseLog
        if log == nil then return nil end
        prior.exhibition.pending.earlyCloseLog=nil
        prior.format=oldMarker
    elseif type(prior)=="table" and prior.phase==nil and type(prior.exhibition)=="table"
        and type(prior.exhibition.pending)=="table" then
        if prior.exhibition.pending.earlyCloseLog~=nil then return nil end
        local carry=prior.exhibition.pending.currentCarry
        if prior.format==oldMarker and type(carry)=="table" and carry.final
            and (type(prior.progress)~="table" or prior.progress.customers~=2) then return nil end
    end
    local trade,trial,ledger=Previous.decode(prior,rules)
    if not trade then return nil end
    if not log then
        log={version=1,cycle=0,previousUnknown=trial.status~="active" or trial.day~=1 or ledger.pending.currentCarry~=nil,entries={}}
    end
    if not valid(log) then return nil end
    ledger.pending.earlyCloseLog=copy(log)
    return trade,trial,ledger
end
function Envelope.encode(trade,trial,rules,previous,ledger)
    if not ledger or not ledger.pending or not valid(ledger.pending.earlyCloseLog) then return nil end
    if previous~=nil and not Envelope.decode(previous,rules) then return nil end
    local prior=copy(previous)
    if type(prior)=="table" and prior.phase==nil and prior.format==marker then
        prior.format=oldMarker prior.exhibition.pending.earlyCloseLog=nil
    end
    local clean=copy(ledger) clean.pending.earlyCloseLog=nil
    local out=Previous.encode(trade,trial,rules,prior,clean)
    if not out then return nil end
    out.format=marker out.exhibition.pending.earlyCloseLog=copy(ledger.pending.earlyCloseLog)
    return out
end
return Envelope
