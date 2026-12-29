-- Review-only v12: provenance is recorded only by a confirmed new display transition.
-- It assumes trusted storage writers; in-data metadata cannot prove an untrusted writer.
local Previous=require(game:GetService("ReplicatedStorage"):WaitForChild("CurioDeletionEnvelope"))
local Envelope={capacity=Previous.capacity,limit=Previous.limit}
local marker="curio-progress-envelope-v12"
local function copy(x) if type(x)~="table" then return x end local out={} for k,v in pairs(x) do out[k]=copy(v) end return out end
local function same(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not same(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function integer(v) return type(v)=="number" and v==v and v%1==0 and v>=0 and v<=1000000000 end
local function valid(entries)
 if type(entries)~="table" then return false end
 local n,ids=#entries,{}
 for k in pairs(entries) do if type(k)~="number" or k%1~=0 or k<1 or k>n then return false end end
 for _,e in ipairs(entries) do
  if type(e)~="table" or type(e.id)~="string" or #e.id==0 or #e.id>80 or ids[e.id]
   or (e.item~="musicBox" and e.item~="pocketWatch") or (e.kind~="direct" and e.kind~="pending")
   or not integer(e.beforeVersion) or not integer(e.issuedVersion) or e.issuedVersion~=e.beforeVersion+1
   or not integer(e.originVersion) or type(e.original)~="table" or type(e.record)~="table" then return false end
  ids[e.id]=true
 end
 return true
end
local function verify(e,record,rules)
 if not e or not record or e.id~=record.id or e.item~=record.item or not same(e.record,record) then return false end
 if e.kind=="direct" then
  return rules.validState(e.original) and e.original.phase=="sell" and e.original.owned
   and e.original.itemId==e.item and e.original.version==e.originVersion and e.originVersion==e.beforeVersion
 end
 local o=e.original
 return type(o)=="table" and o.id==e.id and o.ready==true and type(o.origin)=="table" and type(o.trade)=="table"
  and rules.validState(o.origin) and rules.validState(o.trade) and o.origin.owned and o.trade.owned
  and (o.origin.phase=="night" or o.origin.phase=="sell") and e.originVersion<=e.beforeVersion
  and o.origin.itemId==e.item and o.trade.itemId==e.item and o.trade.phase=="sell"
  and o.origin.version==e.originVersion and same(record.retainedPending,o) and same(record.origin,o.origin)
end
function Envelope.findVerified(entries,record,rules,currentVersion)
 if not valid(entries) or not integer(currentVersion) then return nil end
 for index,e in ipairs(entries) do
  if e.id==record.id then local ok,result=pcall(verify,e,record,rules) if ok and result and e.issuedVersion<=currentVersion then return index end return nil end
 end
 return nil
end
function Envelope.makeEvidence(kind,record,original,beforeVersion,rules)
 local origin=kind=="pending" and type(original)=="table" and original.origin or original
 if type(origin)~="table" then return nil end
 local e={id=record.id,item=record.item,kind=kind,beforeVersion=beforeVersion,issuedVersion=beforeVersion+1,
  originVersion=origin.version,original=copy(original),record=copy(record)}
 if not valid({e}) or not verify(e,record,rules) then return nil end
 return e
end
Envelope.fresh,Envelope.freshLedger,Envelope.afterLegacy,Envelope.record=Previous.fresh,Previous.freshLedger,Previous.afterLegacy,Previous.record
function Envelope.hasCompaction(raw)
 if type(raw)=="table" and raw.phase==nil and raw.format==marker then raw=raw.source end
 return Previous.hasCompaction(raw)
end
function Envelope.decode(raw,rules)
 local ok,trade,trial,ledger,token,tombs,issued=pcall(function()
  local wrapped=type(raw)=="table" and raw.phase==nil and raw.format==marker
  if wrapped and (type(raw.source)~="table" or not valid(raw.issued)) then return nil end
  local a,b,c,d,e=Previous.decode(wrapped and raw.source or raw,rules)
  if not a then return nil end
  return a,b,c,d,e,wrapped and copy(raw.issued) or {}
 end)
 if not ok then return nil end
 return trade,trial,ledger,token,tombs,issued
end
function Envelope.encode(trade,trial,rules,previous,ledger,token,force,tombs,issued)
 if issued==nil then if previous~=nil then local _,_,_,_,_,old=Envelope.decode(previous,rules) issued=old else issued={} end end
 if not valid(issued) or (previous~=nil and not Envelope.decode(previous,rules)) then return nil end
 local was=type(previous)=="table" and previous.phase==nil and previous.format==marker
 local source=Previous.encode(trade,trial,rules,was and previous.source or previous,ledger,token,force,tombs)
 if not source then return nil end
 if not was and #issued==0 then return source end
 local out=was and copy(previous) or {}
 out.format,out.source,out.issued=marker,source,copy(issued)
 return out
end
return Envelope
