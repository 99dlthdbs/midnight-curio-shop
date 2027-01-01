-- Isolated v14 review wrapper: reject any legacy occurrence of the new identifier.
local Previous = require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioIssuedEnvelope"))
local E = {capacity=Previous.capacity, limit=Previous.limit}
local marker = "curio-sprint6-review-v14"
local function copy(x)
 if type(x)~="table" then return x end
 local r={} for k,v in pairs(x) do r[k]=copy(v) end return r
end
local function containsIdentifier(x, seen)
 if x=="paperLantern" then return true end
 if type(x)~="table" then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if containsIdentifier(k,seen) or containsIdentifier(v,seen) then return true end end
 seen[x]=nil return false
end
local function unwrap(raw)
 if raw==nil then return nil,true end
 if type(raw)~="table" then return nil,false end
 if raw.phase==nil and raw.format==marker then
  if type(raw.source)~="table" then return nil,false end
  return raw.source,true
 end
 if containsIdentifier(raw) then return nil,false end
 return raw,true
end
E.fresh,E.freshLedger,E.afterLegacy,E.record=Previous.fresh,Previous.freshLedger,Previous.afterLegacy,Previous.record
E.findVerified,E.makeEvidence,E.hasCompaction=Previous.findVerified,Previous.makeEvidence,function(raw)
 local source,ok=unwrap(raw) return ok and Previous.hasCompaction(source) or false
end
function E.decode(raw,rules)
 local source,ok=unwrap(raw) if not ok or not source then return nil end
 return Previous.decode(source,rules)
end
function E.encode(trade,trial,rules,previous,ledger,token,force,tombs,issued,request)
 local source,ok=unwrap(previous) if not ok then return nil end
 if previous~=nil and not E.decode(previous,rules) then return nil end
 local encoded=Previous.encode(trade,trial,rules,source,ledger,token,force,tombs,issued,request)
 if not encoded then return nil end
 local result = type(previous)=="table" and previous.phase==nil and previous.format==marker and copy(previous) or {}
 result.format,result.source=marker,encoded
 return result
end
return E
