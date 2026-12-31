-- Review-only extension: a closed held trade has transferred its item to the private ledger.
local Base = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioRules"))
local Rules = {}
for key,value in pairs(Base) do Rules[key]=value end
local function copy(value)
    if type(value) ~= "table" then return value end
    local out={} for k,v in pairs(value) do out[k]=copy(v) end return out
end
function Rules.validState(state)
    if type(state) == "table" and state.result == "held" then
        if state.phase ~= "closed" or state.owned ~= false or type(state.pendingHoldId) ~= "string" or #state.pendingHoldId == 0 then return false end
        local held=copy(state)
        held.phase=held.stable and "sell" or "night"
        held.result,held.owned="",true
        return Base.validState(held)
    end
    return Base.validState(state)
end
return Rules
