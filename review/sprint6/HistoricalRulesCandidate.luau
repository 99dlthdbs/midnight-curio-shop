-- Research only: the caller must authenticate the wrapper, token, registry and
-- rule implementation. No untrusted save field or client value establishes trust.
local Adapter = {}
function Adapter.new(readSnapshot, tokenFor, versions)
 assert(type(readSnapshot)=='function' and type(tokenFor)=='function' and type(versions)=='table')
 local function resolve(state)
  local ok, token = pcall(tokenFor, state)
  if not ok or type(token)~='string' or token=='' then return nil end
  local readOk, entry=pcall(readSnapshot, token)
  if not readOk or type(entry)~='table' or entry.token~=token or type(entry.version)~='string' or type(entry.values)~='table' then return nil end
  local v=versions[entry.version]
  if type(v)~='table' or type(v.rules)~='table' or type(v.values)~='table' then return nil end
  for _,key in {'base','mark','repair','general','collector'} do if entry.values[key]~=v.values[key] then return nil end end
  return v.rules
 end
 local rules={}
 function rules.validState(state)
  local r=resolve(state)
  if not r or type(r.validState)~='function' then return false end
  local ok,value=pcall(r.validState,state)
  return ok and value==true
 end
 function rules.apply(state,action,value)
  local r=resolve(state)
  if not r or type(r.apply)~='function' then return false,'Unverified price history' end
  return r.apply(state,action,value)
 end
 return rules
end
return Adapter
