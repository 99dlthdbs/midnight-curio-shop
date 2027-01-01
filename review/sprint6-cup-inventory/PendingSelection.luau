-- Only the server-confirmed owner list is selectable; never infer an ID from a row index.
local M={}
function M.validate(records)
 if type(records)~='table' then return false end
 local n=#records local seen={}
 for k in pairs(records) do if type(k)~='number' or k%1~=0 or k<1 or k>n then return false end end
 for _,r in ipairs(records) do
  if type(r)~='table' or type(r.id)~='string' or #r.id==0 or #r.id>80 or seen[r.id]
   or type(r.ready)~='boolean' or type(r.trade)~='table' then return false end
  seen[r.id]=true
 end
 return true
end
function M.find(records,id)
 if not M.validate(records) or type(id)~='string' then return nil end
 for _,r in ipairs(records) do if r.id==id then return r end end
 return nil
end
function M.action(records,id,action,prices)
 local record=M.find(records,id)
 if not record then return nil,'보류품을 다시 선택해 주세요.' end
 if not record.ready then return nil,'다음 날 선택할 수 있어요.' end
 local phase=record.trade.phase
 if action=='pendingPrepare' then
  if phase~='night' then return nil,'이 보류품은 이미 준비했어요.' end
 elseif action=='pendingDisplay' or action=='pendingSellGeneral' or action=='pendingSellCollector' then
  if phase~='sell' then return nil,'먼저 이 보류품을 준비해 주세요.' end
  if action~='pendingDisplay' then
   local price=type(prices)=='table' and prices[id]
   local amount=type(price)=='table' and price[action=='pendingSellGeneral' and 'general' or 'collector']
   if type(amount)~='number' or amount~=amount or amount%1~=0 or amount<1 or amount>1000000 then
    return nil,'이 보류품의 가격을 확인할 수 없어요.'
   end
  end
 else return nil,'알 수 없는 행동이에요.' end
 return record.id
end
return M
