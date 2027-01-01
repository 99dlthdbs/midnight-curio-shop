-- Review-only v11. Tombstones have no automatic expiry or deletion policy.
local Previous=require(game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild("CurioLosslessEnvelope"))
local Envelope={capacity=Previous.capacity,limit=Previous.limit}
local marker="curio-progress-envelope-v11"
local function copy(x) if type(x)~="table" then return x end local out={} for k,v in pairs(x) do out[k]=copy(v) end return out end
local function valid(tombstones,ledger)
 if type(tombstones)~="table" or not ledger or not ledger.instances or not ledger.pending then return false end
 local count=#tombstones local ids={} local requests={}
 for k in pairs(tombstones) do if type(k)~="number" or k%1~=0 or k<1 or k>count then return false end end
 for _,t in ipairs(tombstones) do
  if type(t)~="table" or type(t.id)~="string" or #t.id==0 or #t.id>80 or ids[t.id] then return false end
  if t.requestId~=nil and (type(t.requestId)~="string" or #t.requestId==0 or #t.requestId>80 or requests[t.requestId]) then return false end
  ids[t.id]=true if t.requestId then requests[t.requestId]=true end
 end
 for _,r in ipairs(ledger.instances.records) do if ids[r.id] then return false end end
 for _,r in ipairs(ledger.pending.records) do if ids[r.id] then return false end end
 return true
end
Envelope.fresh,Envelope.freshLedger,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.freshLedger,Previous.afterLegacy,Previous.record
function Envelope.hasCompaction(raw)
 if type(raw)=="table" and raw.phase==nil and raw.format==marker then raw=raw.source end
 return type(raw)=="table" and raw.phase==nil and raw.format=="curio-progress-envelope-v10"
    and type(raw.refs)=="table" and #raw.refs>0
end
function Envelope.decode(raw,rules)
 local ok,trade,trial,ledger,token,tombs=pcall(function()
  local wrapped=type(raw)=="table" and raw.phase==nil and raw.format==marker
  if wrapped and (type(raw.source)~="table" or type(raw.tombstones)~="table") then return nil end
  local prior=wrapped and raw.source or raw
  local a,b,c,d=Previous.decode(prior,rules)
  local ts=wrapped and copy(raw.tombstones) or {}
  if not a or not valid(ts,c) then return nil end
  return a,b,c,d,ts
 end)
 if not ok then return nil end
 return trade,trial,ledger,token,tombs
end
function Envelope.encode(trade,trial,rules,previous,ledger,token,force,tombstones)
 if tombstones==nil then
  if previous~=nil then local _,_,_,_,prior=Envelope.decode(previous,rules) tombstones=prior else tombstones={} end
 end
 if not valid(tombstones,ledger) or (previous~=nil and not Envelope.decode(previous,rules)) then return nil end
 local was=type(previous)=="table" and previous.phase==nil and previous.format==marker
 local prior=was and previous.source or previous
 local source=Previous.encode(trade,trial,rules,prior,ledger,token,force)
 if not source then return nil end
 if not was and #tombstones==0 then return source end
 local out=was and copy(previous) or {}
 out.format,out.source,out.tombstones=marker,source,copy(tombstones)
 return out
end
return Envelope
