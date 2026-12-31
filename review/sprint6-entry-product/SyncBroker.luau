-- Shared per-client transport; uncertainty is cleared only by a confirmed get.
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local State=require(script.Parent:WaitForChild("Sprint6SyncState"))
local remote=ReplicatedStorage:WaitForChild("CurioAction")
local state=State.new()
local watchers={} local waiting=false
local modalWatchers={} local modalOpen=false local modalOwner=nil
local followupOwner,followupOpener
local Broker={}
local function notify(sender,kind,snapshot)
 for owner,fn in pairs(watchers) do
  if owner~=sender then
   local message=snapshot and State.copy(snapshot) or nil
   task.defer(function() if watchers[owner]==fn then fn(kind,message) end end)
  end
 end
end
function Broker.watch(owner,fn)
 watchers[owner]=fn
 owner.Destroying:Connect(function() watchers[owner]=nil end)
end
function Broker.registerFollowup(owner,fn)
 if followupOwner and followupOwner~=owner then return false end
 followupOwner,followupOpener=owner,fn
 owner.Destroying:Connect(function() if followupOwner==owner then followupOwner,followupOpener=nil,nil end end)
 return true
end
function Broker.openFollowup(origin)
 if modalOpen or not followupOpener then return false end
 return followupOpener(origin)~=false
end
function Broker.watchModal(owner,fn)
 modalWatchers[owner]=fn
 owner.Destroying:Connect(function() modalWatchers[owner]=nil end)
end
function Broker.setModal(open,owner)
 if type(open)~="boolean" or (modalOpen and owner~=modalOwner) or (open and owner==nil) or modalOpen==open then return end
 modalOpen=open modalOwner=open and owner or nil
 for _,fn in pairs(modalWatchers) do pcall(fn,open) end
end
function Broker.isModalOpen() return modalOpen end
function Broker.request(owner,action,value,version)
 if modalOpen and owner~=modalOwner then return {ok=false,reason="throttled",message="후속 부탁을 닫고 다시 시도하세요."} end
 local id,why=state.begin(action)
 if not id then
  if why=="busy" then waiting=true return {ok=false,reason="throttled",message="다른 요청을 처리하고 있어요. 잠시 후 다시 시도하세요."} end
  return nil
 end
 local gate=Instance.new("BindableEvent") local done=false local response
 task.delay(15,function()
  if state.timeout(id) then waiting=false done=true notify(owner,"unknown") gate:Fire() end
 end)
 task.spawn(function()
  local ok,result=pcall(function() return remote:InvokeServer(action,value,version) end)
  local kind,actual,snapshot=state.finish(id,ok,result)
  if kind=="ignored" then return end
  if kind=="unknown" then waiting=false notify(owner,"unknown") else
   response=actual
   if kind=="changed" or waiting then local current=snapshot or state.latest() if current then notify(owner,"changed",current) end end
   waiting=false
  end
  done=true gate:Fire()
 end)
 if not done then gate.Event:Wait() end
 gate:Destroy()
 return response
end
function Broker.client(owner)
 return {InvokeServer=function(_,action,value,version) return Broker.request(owner,action,value,version) end}
end
return Broker
