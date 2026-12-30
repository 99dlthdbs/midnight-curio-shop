-- Independent recovery progress transition, operating on an isolated snapshot.
local Recovery = {}
local function copy(v)
    if type(v) ~= "table" then return v end
    local result = {}
    for key, value in pairs(v) do result[key] = copy(value) end
    return result
end
function Recovery.advance(progress, before, after, action)
    local result = copy(progress)
    if action == "restart" then
        result.status, result.day, result.customers, result.sales = "active", 1, 0, 0
        return result
    end
    if result.status == "legacy" then
        local start = before.phase == "waiting" or (before.phase == "closed" and action == "next" and after.phase == "waiting")
        if start then result.status, result.day, result.customers, result.sales = "active", 1, 0, 0 end
        return result
    end
    if result.status ~= "active" then return result end
    if action == "sell" and after.phase == "closed" and (after.result == "general" or after.result == "collector") and type(result.sales) == "number" then
        result.sales += 1
    end
    if action == "next" and result.customers == 3 then
        result.day, result.customers, result.sales = result.day + 1, 0, 0
    elseif before.phase ~= "closed" and after.phase == "closed" then
        result.customers += 1
        if result.day == 3 and result.customers == 3 then result.status = "complete" end
    end
    return result
end
return Recovery
