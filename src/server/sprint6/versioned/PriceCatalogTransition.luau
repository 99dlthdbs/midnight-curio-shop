-- Pure comparison only: neither input is trusted or approved by this module.
-- A caller must separately authenticate an exhaustive retained baseline and
-- ensure that its observations cannot race policy publication or issuance.
local M = {}
local fields = {"base", "mark", "repair", "general", "collector"}
local allowed = {base=true, mark=true, repair=true, general=true, collector=true}

local function integer(value, minimum, maximum)
    return type(value)=="number" and value==value and value%1==0 and value>=minimum and value<=maximum
end

local function validPrices(prices)
    if type(prices)~="table" or getmetatable(prices)~=nil then return false end
    for key in pairs(prices) do if not allowed[key] then return false end end
    if not integer(prices.base,1,1000000) or not integer(prices.mark,-1000000,1000000)
        or not integer(prices.repair,-1000000,1000000) or not integer(prices.general,1,1000000)
        or not integer(prices.collector,1,1000000) then return false end
    for _,value in {prices.base,prices.base+prices.mark,prices.base+prices.repair,prices.base+prices.mark+prices.repair} do
        if value<1 or value>1000000 then return false end
    end
    return true
end

local function validCatalog(catalog)
    if type(catalog)~="table" or getmetatable(catalog)~=nil then return false end
    for version,prices in pairs(catalog) do
        if type(version)~="string" or #version==0 or #version>80 or not validPrices(prices) then return false end
    end
    return true
end

function M.compare(retained, proposed)
    if not validCatalog(retained) then return false, "invalid retained catalog" end
    if not validCatalog(proposed) then return false, "invalid proposed catalog" end
    for version,old in pairs(retained) do
        local current=proposed[version]
        if not current then return false, "retained version missing" end
        for _,field in fields do
            if current[field]~=old[field] then return false, "retained version changed" end
        end
    end
    return true
end
return M
