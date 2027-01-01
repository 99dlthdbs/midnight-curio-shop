-- Disabled-candidate ledger, not a policy authority or a writer fence.
local M={}
local FORMAT='curio-independent-stories-v20'
local names={musicBox=true,pocketWatch=true,paperLantern=true,teaCup=true,deskPhone=true,compass=true}
local function copy(x,seen)
 if type(x)~='table' then return x end
 seen=seen or {} if seen[x] then error('cycle') end seen[x]=true
 local y={} for k,v in pairs(x) do y[copy(k,seen)]=copy(v,seen) end seen[x]=nil return y
end
local function hasReserved(x,seen)
 if x==FORMAT or x=='curioIndependentStories' or x=='curioIndependentRequest' then return true end
 if type(x)~='table' then return false end
 seen=seen or {} if seen[x] then return true end seen[x]=true
 for k,v in pairs(x) do if hasReserved(k,seen) or hasReserved(v,seen) then return true end end
 seen[x]=nil return false
end
local function text(x) return type(x)=='string' and #x>0 and #x<=80 end
local function story(item,id) return names[item] and (id==item..':first' or id==item..':followup') end
local function same(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~='table' then return a==b end
 for k,v in pairs(a) do if not same(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function valid(ledger)
 if type(ledger)~='table' or type(ledger.priorUnknown)~='boolean' or type(ledger.records)~='table' then return false end
 local count=0 for k in pairs(ledger.records) do if type(k)~='number' or k%1~=0 or k<1 then return false end count+=1 end
 if count~=#ledger.records or count>128 then return false end
 local seen={}
 for i,r in ipairs(ledger.records) do
  if type(r)~='table' or not story(r.item,r.storyId) or not text(r.token) or seen[r.token]
   or type(r.finished)~='boolean' or type(r.state)~='table' or r.state.itemId~=r.item or r.state.curioPriceRef~=r.token
   or type(r.state.version)~='number' or r.state.version%1~=0 or r.state.version<0
   or (not r.finished and i~=count) or (r.finished~=(r.state.phase=='closed')) then return false end
  for _,field in {'request','lastRequest'} do
   local q=r[field]
   if q~=nil and (type(q)~='table' or q.token~=r.token or (q.clue~='mark' and q.clue~='repair') or type(q.done)~='boolean') then return false end
   if q and q.curioIndependentRequest~=nil and q.curioIndependentRequest~=r.storyId then return false end
  end
  seen[r.token]=true
 end
 return true
end
function M.open(raw)
 local ok,result=pcall(function()
  local outer,source,ledger
  if type(raw)=='table' and raw.format==FORMAT and raw.phase==nil then
   if type(raw.source)~='table' or not valid(raw.curioIndependentStories) then return nil end
   outer=copy(raw) source=copy(raw.source) ledger=copy(raw.curioIndependentStories)
  else
   if hasReserved(raw) then return nil end
   source=copy(raw) ledger={priorUnknown=raw~=nil,records={}}
  end
  local book={source=source}
  function book.history() return copy(ledger) end
  function book.audit(rules)
   if type(rules)~='table' or type(rules.validState)~='function' then return false end
   for _,r in ipairs(ledger.records) do
    local ok,validState=pcall(rules.validState,copy(r.state))
    if not ok or validState~=true then return false end
   end
   return true
  end
  function book.current()
   local r=ledger.records[#ledger.records]
   return r and not r.finished and copy(r) or nil
  end
  function book.forState(state)
   local r=ledger.records[#ledger.records]
   return r and type(state)=='table' and r.token==state.curioPriceRef and copy(r) or nil
  end
  function book.matches(state,request)
   local current=book.current()
   return not current or (same(current.state,state) and same(current.request,request))
  end
  function book.issue(item,id,token,state,request)
   if not story(item,id) or not text(token) or #ledger.records>=128 or book.current() then return false end
   for _,r in ipairs(ledger.records) do if r.token==token then return false end end
   if type(state)~='table' or state.itemId~=item or state.curioPriceRef~=token or state.phase~='inspect' then return false end
   table.insert(ledger.records,{item=item,storyId=id,token=token,finished=false,state=copy(state),request=copy(request),lastRequest=copy(request)})
   return valid(ledger)
  end
  function book.capture(state,request)
   local r=ledger.records[#ledger.records]
   if not r or r.finished then return true end
   if type(state)~='table' or state.itemId~=r.item or state.curioPriceRef~=r.token then return false end
   r.state=copy(state) r.request=copy(request) if request~=nil then r.lastRequest=copy(request) end r.finished=state.phase=='closed'
   return valid(ledger)
  end
  function book.wrap(nextSource)
   if type(nextSource)~='table' or not valid(ledger) then return nil end
   if not outer and #ledger.records==0 then return copy(nextSource) end
   local out=outer and copy(outer) or {}
   out.format=FORMAT out.source=copy(nextSource) out.curioIndependentStories=copy(ledger)
   return out
  end
  return book
 end)
 if ok then return result end
 return nil
end
return M
