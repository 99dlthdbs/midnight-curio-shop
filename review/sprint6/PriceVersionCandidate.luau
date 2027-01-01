-- Research-only outer envelope. Never referenced by a game project or trusted as approval.
-- The caller must supply a trusted source verifier and authenticated policy in any real design.
local Candidate = {}
local FORMAT = "curio-price-snapshot-research-v1"
local function clone(value, seen)
 if type(value) ~= "table" then return value end
 seen = seen or {}
 if seen[value] then error("cyclic data") end
 seen[value] = true
 local out = {}
 for k, v in value do out[clone(k, seen)] = clone(v, seen) end
 seen[value] = nil
 return out
end
local function name(x) return type(x) == "string" and #x > 0 and #x <= 128 end
local function integer(x, low, high) return type(x) == "number" and x == x and x >= low and x <= high and x % 1 == 0 end
local function amounts(p)
 if type(p) ~= "table" or not integer(p.base,1,1000000) or not integer(p.mark,-1000000,1000000)
  or not integer(p.repair,-1000000,1000000) or not integer(p.general,0,1000000) or not integer(p.collector,0,1000000) then return false end
 for _, x in {p.base, p.base+p.mark, p.base+p.repair, p.base+p.mark+p.repair} do
  if x < 1 or x > 1000000 then return false end
 end
 return true
end
local function same(a,b)
 return a.base==b.base and a.mark==b.mark and a.repair==b.repair and a.general==b.general and a.collector==b.collector
end
local function valid(raw, verify)
 if type(raw) ~= "table" or raw.format ~= FORMAT or type(raw.source) ~= "table" or type(raw.entries) ~= "table" or type(verify) ~= "function" then return false end
 local ok, recognized = pcall(function() return verify(clone(raw.source)) end)
 if not ok or recognized ~= true then return false end
 local count=0
 for k in raw.entries do if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end count+=1 end
 if count ~= #raw.entries then return false end
 local tokens, versions = {}, {}
 for _, e in raw.entries do
  if type(e) ~= "table" or not name(e.token) or not name(e.version) or not amounts(e.values) or tokens[e.token] then return false end
  if versions[e.version] and not same(versions[e.version],e.values) then return false end
  tokens[e.token]=true versions[e.version]=e.values
 end
 return true
end
function Candidate.wrap(source, verify)
 if type(source) ~= "table" or source.format == FORMAT then return nil, "ambiguous source" end
 local ok, out = pcall(function() return {format=FORMAT, source=clone(source), entries={}} end)
 if not ok or not valid(out,verify) then return nil, "unrecognized source" end
 return out
end
function Candidate.read(raw, token, verify)
 local ok, result = pcall(function()
  if not name(token) or not valid(raw,verify) then return nil end
  for _, e in raw.entries do if e.token == token then return clone(e) end end
  return nil
 end)
 if not ok then return nil end
 return result
end
-- approved is a synthetic fixture input, not proof of production approval.
function Candidate.bind(raw, token, policy, verify)
 local ok, result, reason = pcall(function()
  if not valid(raw,verify) then return nil,"invalid envelope" end
  if not name(token) or type(policy) ~= "table" or policy.approved ~= true or not name(policy.version) or not amounts(policy.values) then return nil,"unapproved or invalid policy" end
  for _, e in raw.entries do
   if e.version == policy.version and not same(e.values,policy.values) then return nil,"version collision" end
   if e.token == token then
    if e.version ~= policy.version or not same(e.values,policy.values) then return nil,"token collision" end
    return clone(raw)
   end
  end
  local out = clone(raw)
  local p=policy.values
  table.insert(out.entries,{token=token,version=policy.version,values={base=p.base,mark=p.mark,repair=p.repair,general=p.general,collector=p.collector}})
  return out
 end)
 if not ok then return nil,"malformed input" end
 return result,reason
end
return Candidate
