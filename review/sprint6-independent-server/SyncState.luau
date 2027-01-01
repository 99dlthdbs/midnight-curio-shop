-- Client-only coordinator: accept only ordered server snapshots.
local M={}
local function copy(v,seen)
 if type(v)~="table" then return v end
 seen=seen or {} if seen[v] then error("cyclic snapshot") end seen[v]=true
 local t={} for k,x in pairs(v) do t[copy(k,seen)]=copy(x,seen) end seen[v]=nil return t
end
local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
M.copy=copy
function M.new()
 local active,seq,uncertain,latest,token,persisted=nil,0,false,nil,nil,nil
 local api={}
 function api.begin(action)
  if active then return nil,"busy" end
  if uncertain and action~="get" then return nil,"unknown" end
  seq+=1 active={id=seq,action=action} return seq
 end
 function api.timeout(id)
  if not active or active.id~=id then return false end
  active=nil uncertain=true return true
 end
 function api.finish(id,ok,result)
  if not active or active.id~=id then return "ignored" end
  local action=active.action active=nil
  if ok and type(result)=="table" and result.ok==false and result.reason=="throttled" then return "known",result end
  if not ok or type(result)~="table" or type(result.state)~="table" or type(result.state.version)~="number" or result.state.version~=result.state.version or result.state.version%1~=0 or result.state.version<0 then
   uncertain=true return "unknown"
  end
  local s=result.state local prev=latest and latest.state
  if result.story~=nil then
   local x=result.story
   if type(x)~="table" or type(x.item)~="string" or x.item~=s.itemId or type(x.token)~="string" or x.token~=s.curioPriceRef
    or (x.id~=x.item..":first" and x.id~=x.item..":followup") or type(x.finished)~="boolean" then uncertain=true return "unknown" end
  end
  if prev and s.version==prev.version and not equal(latest.story,result.story) then uncertain=true return "unknown" end
  if prev and (s.version<prev.version or (s.version==prev.version and not equal(prev,s))) then
   uncertain=true return "unknown"
  end
  if result.ok~=true then
   if action=="get" or not prev or s.version~=prev.version then uncertain=true return "unknown" end
   return "known",result
  end
  if uncertain and (action~="get" or result.ok~=true) then return "unknown" end
  local wasUncertain=uncertain
  if action=="get" and result.ok==true then uncertain=false end
  if result.storyToken~=nil and (type(result.storyToken)~="string" or result.storyToken=="" or result.storyToken~=s.curioPriceRef) then uncertain=true return "unknown" end
  if type(result.storyToken)=="string" and result.storyToken~="" and result.storyToken==s.curioPriceRef then
   token=result.storyToken persisted=result.storyPersisted
  elseif action=="get" or not token or token~=s.curioPriceRef then token=nil persisted=nil end
  local changed=wasUncertain or not prev or s.version>prev.version
  latest=copy(result)
  if token then latest.storyToken=token if persisted~=nil then latest.storyPersisted=persisted end end
  return changed and "changed" or "same",copy(result),copy(latest)
 end
 function api.unknown() return uncertain end
 function api.latest() return latest and copy(latest) or nil end
 return api
end
return M
