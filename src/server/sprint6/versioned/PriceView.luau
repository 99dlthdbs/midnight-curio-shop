-- Client presentation only. The server remains the sole transaction authority.
local View={}
local function integer(n,lo,hi) return type(n)=='number' and n==n and n%1==0 and n>=lo and n<=hi end
local function valid(p,state)
 local d=type(state)=='table' and state.disclosed
 if type(d)~='table' or type(d.mark)~='boolean' or type(d.repair)~='boolean' then return false end
 return type(p)=='table' and integer(p.base,1,1000000) and integer(p.mark,-1000000,1000000)
  and integer(p.repair,-1000000,1000000) and integer(p.expected,1,1000000)
  and integer(p.general,1,1000000) and integer(p.collector,1,1000000)
  and p.expected==p.base+(d.mark and p.mark or 0)+(d.repair and p.repair or 0)
end
function View.read(result)
 if type(result)~='table' or type(result.state)~='table' or not integer(result.state.version,0,1000000000) or type(result.prices)~='table'
  or result.prices.revision~=result.state.version then return nil,{} end
 local current=valid(result.prices.current,result.state) and result.prices.current or nil
 local pending={}
 if type(result.pending)=='table' and type(result.prices.pending)=='table' then
  for _,record in ipairs(result.pending) do
   if type(record)=='table' and type(record.id)=='string' and valid(result.prices.pending[record.id],record.trade) then
    pending[record.id]=result.prices.pending[record.id]
   end
  end
 end
 return current,pending
end
function View.info(current)
 return current or {expected='확인 안 됨'}
end
function View.effect(value)
 return type(value)=='number' and string.format('%+d',value)..'코인' or '가격 확인 안 됨'
end
function View.saleLabel(label, current, kind)
 local value=current and current[kind]
 return label..'\n'..(type(value)=='number' and (tostring(value)..'코인') or '가격 확인 안 됨')
end
return View
