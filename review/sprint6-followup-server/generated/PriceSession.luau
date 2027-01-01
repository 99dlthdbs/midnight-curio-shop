-- Private candidate; caller supplies a server-owned retained policy registry.
-- Untrusted writers or colliding legacy markers cannot be authenticated here.
local Catalog=(function()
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

end)()
local M={}
local MARKER='curio-followup-price-v19'
local COMPASS_MARKER='curio-compass-price-v18'
local PHONE_MARKER='curio-phone-price-v17'
local CUP_MARKER='curio-cup-price-v16'
local OLD_MARKER='curio-sprint6-price-v15'
local REF='curioPriceRef'
local function copy(x,seen)
 if type(x)~='table' then return x end
 seen=seen or {} if seen[x] then error('cycle') end seen[x]=true
 local out={} for k,v in pairs(x) do out[copy(k,seen)]=copy(v,seen) end seen[x]=nil return out
end
local function name(x) return type(x)=='string' and #x>0 and #x<=80 end
local function number(x,lo,hi) return type(x)=='number' and x==x and x%1==0 and x>=lo and x<=hi end
local function values(v)
 if type(v)~='table' then return false end
 local known={base=true,mark=true,repair=true,general=true,collector=true}
 for k in pairs(v) do if not known[k] then return false end end
 if not number(v.base,1,1000000) or not number(v.mark,-1000000,1000000)
  or not number(v.repair,-1000000,1000000) or not number(v.general,1,1000000) or not number(v.collector,1,1000000) then return false end
 for _,n in {v.base,v.base+v.mark,v.base+v.repair,v.base+v.mark+v.repair} do if n<1 or n>1000000 then return false end end
 return true
end
local function hasReserved(x,seen)
 if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x==CUP_MARKER or x==OLD_MARKER or x=="paperLantern" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if k==REF or hasReserved(k,seen) or hasReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function hasCupReserved(x,seen)
 if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x==CUP_MARKER or x=="teaCup" or x=="cupWater" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasCupReserved(k,seen) or hasCupReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function hasPhoneReserved(x,seen)
 if x==MARKER or x==COMPASS_MARKER or x==PHONE_MARKER or x=="deskPhone" or x=="phoneDisconnected" or x=="phoneChoice" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasPhoneReserved(k,seen) or hasPhoneReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function hasCompassReserved(x,seen)
 if x==MARKER or x==COMPASS_MARKER or x=="compass" or x=="compassOpen" or x=="compassLid" or x=="compassNeedle" or x=="compassChoice" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasCompassReserved(k,seen) or hasCompassReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function hasFollowupReserved(x,seen)
 if x==MARKER or x=="curioFollowup" then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasFollowupReserved(k,seen) or hasFollowupReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function samePrice(a,b)
 for _,k in {'base','mark','repair','general','collector'} do if a[k]~=b[k] then return false end end
 return true
end
local function list(entries,registry)
 if type(entries)~='table' then return nil end
 local n=0 for k in pairs(entries) do if type(k)~='number' or k%1~=0 or k<1 then return nil end n+=1 end
 if n~=#entries then return nil end
 local byToken={}
 for _,e in ipairs(entries) do
  if type(e)~='table' or not name(e.token) or not name(e.version) or type(e.retired)~='boolean' or byToken[e.token] or not values(registry[e.version]) or not values(e.values) or not samePrice(e.values,registry[e.version]) then return nil end
  byToken[e.token]=e.version
 end
 return byToken
end
local function refs(source,byToken)
 local found={}
 local function scan(x,seen)
  if type(x)~='table' then return true end
  seen=seen or {} if seen[x] then return false end seen[x]=true
  for k,v in pairs(x) do
   if k==REF then
    if not name(v) or not byToken[v] then return false end
    found[v]=true
   elseif not scan(k,seen) or not scan(v,seen) then return false end
  end
  seen[x]=nil return true
 end
 if not scan(source) then return nil end
 return found
end
-- A caller must supply a registry whose published versions never change.
function M.open(raw,registry,legacy,factory,trustedProvenance)
 local ok,result=pcall(function()
  if trustedProvenance~=true or type(registry)~='table' or type(legacy)~='table' or type(factory)~='function' then return nil end
  if not Catalog.compare(registry,registry) then return nil end
  registry=copy(registry)
  local outer,source,entries
  if raw==nil then entries={}
  elseif type(raw)=='table' and raw.phase==nil and raw.format==MARKER then
   if type(raw.source)~='table' then return nil end
   outer=copy(raw) source=copy(raw.source) entries=copy(raw.entries)
  elseif type(raw)=='table' and raw.phase==nil and raw.format==COMPASS_MARKER and not hasFollowupReserved(raw) then
   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)
  elseif type(raw)=='table' and raw.phase==nil and raw.format==PHONE_MARKER and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then
   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)
  elseif type(raw)=='table' and raw.phase==nil and raw.format==CUP_MARKER and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then
   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)
  elseif type(raw)=='table' and raw.phase==nil and raw.format==OLD_MARKER and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then
   outer=copy(raw) outer.format=MARKER source=copy(raw.source) entries=copy(raw.entries)
  elseif type(raw)=='table' and not hasReserved(raw) and not hasCupReserved(raw) and not hasPhoneReserved(raw) and not hasCompassReserved(raw) and not hasFollowupReserved(raw) then source=copy(raw) entries={}
  else return nil end
  local byToken=list(entries,registry) if not byToken then return nil end
  if outer then
   local found=refs(source,byToken) if not found then return nil end
   for _,e in ipairs(entries) do if (found[e.token] == true) == e.retired then return nil end end
  end
  local instances={}
  local facade={} for k,v in pairs(legacy) do facade[k]=v end
  local function forState(state)
   if type(state)~='table' then return nil end
   local token=state[REF]
   if token==nil then
    if (state.itemId=="teaCup" or state.itemId=="deskPhone" or state.itemId=="compass") and state.phase~="waiting" then return nil end
    return legacy
   end
   if not name(token) or not byToken[token] then return nil end
   local version=byToken[token]
   if not instances[version] then instances[version]=factory(copy(registry[version])) end
   return instances[version]
  end
  function facade.validState(state)
   local rules=forState(state) if not rules then return false end
   if state.result=='held' then
    if state.phase~='closed' or state.owned~=false or not name(state.pendingHoldId) then return false end
    local held=copy(state) held.phase=held.stable and 'sell' or 'night' held.result='' held.owned=true
    return rules.validState(held)
   end
   return rules.validState(state)
  end
  function facade.apply(state,action,value)
   local rules=forState(state) if not rules then return false,'Unknown price history' end
   return rules.apply(state,action,value)
  end
  function facade.priceInfo(state)
   local rules=forState(state) if not rules then return nil end
   return rules.priceInfo(state)
  end
  local session={source=source,entries=entries,rules=facade}
  function session.view(state)
   if type(state)~='table' or not name(state[REF]) or not facade.validState(state) then return nil end
   local version=byToken[state[REF]] local policy=version and registry[version]
   if not policy then return nil end
   local info=facade.priceInfo(state)
   if type(info)~='table' then return nil end
   return {base=info.base,mark=info.mark,repair=info.repair,expected=info.expected,
    general=policy.general,collector=policy.collector}
  end
  function session.consistent(ledger,issued)
   if type(ledger)~='table' or type(ledger.pending)~='table' or type(ledger.pending.records)~='table' or type(issued)~='table' then return false end
   local function matches(row)
    return type(row)=='table' and type(row.origin)=='table' and type(row.trade)=='table'
     and row.origin[REF]==row.trade[REF]
   end
   for _,row in ipairs(ledger.pending.records) do if not matches(row) then return false end end
   if type(ledger.instances)~='table' or type(ledger.instances.records)~='table' then return false end
   for _,record in ipairs(ledger.instances.records) do
    if record.retainedPending~=nil and (not matches(record.retainedPending) or type(record.origin)~='table'
     or record.origin[REF]~=record.retainedPending.origin[REF]) then return false end
   end
   for _,e in ipairs(issued) do
    if e.kind=='pending' and not matches(e.original) then return false end
   end
   return true
  end
  function session.issue(state,token,version)
   if type(state)~='table' or state[REF]~=nil or not name(token) or byToken[token] or not name(version) or not values(registry[version]) then return false end
   table.insert(entries,{token=token,version=version,values=copy(registry[version]),retired=false}) byToken[token]=version state[REF]=token return true
  end
  function session.clearForNext(state)
   if type(state)~='table' then return false end
   local token=state[REF] if token==nil then return true end
   if not name(token) or not byToken[token] then return false end
   state[REF]=nil return true
  end
  function session.wrap(sourceNext)
   if type(sourceNext)~='table' or not list(entries,registry) then return nil end
   local found=refs(sourceNext,byToken) if not found then return nil end
   local nextEntries=copy(entries)
   for _,e in ipairs(nextEntries) do
    if e.retired and found[e.token] then return nil end
    if not found[e.token] then e.retired=true end
   end
   local out=outer and copy(outer) or {}
   out.format=MARKER out.source=copy(sourceNext) out.entries=nextEntries
   return out
  end
  return session
 end)
 if not ok then return nil end
 return result
end
return M
