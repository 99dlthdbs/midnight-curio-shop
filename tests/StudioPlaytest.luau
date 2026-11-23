local server = Instance.new('Script')
server.Name = 'AutomatedPlayTest'
server.Source = [=[
local Players=game:GetService('Players')
local svc=game:GetService('StudioTestService')
local done=Instance.new('RemoteEvent')
done.Name='AutomatedTestResult'
done.Parent=game:GetService('ReplicatedStorage')
local finished=false
local function finish(value)
 if finished then return end
 finished=true
 print('CURIO_PLAYTEST_STATUS', value)
 svc:EndTest(value)
end
done.OnServerEvent:Connect(function(player, status)
 local ch=player.Character
 local root=ch and ch:FindFirstChild('HumanoidRootPart')
 local humanoid=ch and ch:FindFirstChildOfClass('Humanoid')
 if not root or not humanoid or humanoid.Health<=0 or root.Position.Y < -5 then
  finish('FAIL character not safely spawned')
 else
  finish(status)
 end
end)
task.delay(30,function() finish('FAIL timeout') end)
]=]
server.Parent=game:GetService('ServerScriptService')
local client=Instance.new('LocalScript')
client.Name='AutomatedPlayClient'
client.Source=[=[
local p=game:GetService('Players').LocalPlayer
local rep=game:GetService('ReplicatedStorage')
local done=rep:WaitForChild('AutomatedTestResult',15)
local remote=rep:WaitForChild('CurioAction',15)
if not done then return end
local ok,err=pcall(function()
 assert(remote,'no remote')
 local gui=p:WaitForChild('PlayerGui'):WaitForChild('CurioPrototype',15)
 assert(gui,'missing UI')
 local res=remote:InvokeServer('get')
 assert(res and res.state,'missing state')
 local version=res.state.version
 local function go(a,v)
  local r=remote:InvokeServer(a,v,version)
  assert(r and r.ok,r and r.message or 'no response')
  version=r.state.version
  return r.state
 end
 go('discover','mark');go('discover','repair');go('disclose','mark');go('disclose','repair');go('negotiate')
 local s=go('offer',320);assert(s.counter==333,'counter')
 s=go('counterAccept');assert(s.money==667,'buy')
 go('observe');go('store');s=go('sell','collector')
 assert(s.money==1167 and s.result=='collector','sell')
 task.wait(3)
end)
done:FireServer(ok and 'PLAYTEST_PASS' or ('FAIL '..tostring(err)))
]=]
client.Parent=game:GetService('StarterPlayer').StarterPlayerScripts
print('PLAYTEST_START')
local ok,result=pcall(function() return game:GetService('StudioTestService'):ExecutePlayModeAsync('curio') end)
print('PLAYTEST_RESULT',ok,result)
if ok and result == nil then
 task.wait(35)
end
