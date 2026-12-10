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
 if status ~= 'PLAYTEST_PASS' then finish(status) return end
 local ch=player.Character or player.CharacterAdded:Wait()
 local root=ch:WaitForChild('HumanoidRootPart',10)
 local humanoid=ch:WaitForChild('Humanoid',10)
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
 local panel=gui:WaitForChild('AppraisalPanel',10)
 local input=game:GetService('UserInputService'):CreateVirtualInput()
 local function click(node)
  assert(node, 'missing button')
  local inset=game:GetService('GuiService'):GetGuiInset()
  local position=node.AbsolutePosition+node.AbsoluteSize/2+inset
  input:SendMousePosition(position)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,true,1)
  task.wait(.1)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,false,1)
  task.wait(.4)
 end
 local function action(name)
  local node=panel:FindFirstChild(name,true)
  assert(node, 'missing action '..name)
  click(node)
 end
 task.wait(1)
 click(gui:WaitForChild('OpenAppraisal',10))
 assert(panel.Visible, 'appraisal did not open')
 assert(panel:FindFirstChild('ItemPreview',true), 'missing preview')
 local function getState() return remote:InvokeServer('get').state end
 action('MarkTool'); assert(getState().discovered.mark, 'mark not found')
 action('MarkTool'); assert(getState().disclosed.mark, 'mark not shared')
 action('RepairTool'); assert(getState().discovered.repair, 'repair not found')
 action('RepairTool'); assert(getState().disclosed.repair, 'repair not shared')
 action('Negotiate'); assert(getState().phase=='negotiate', 'negotiation did not open')
 action('Offer'); assert(getState().phase=='counter' and getState().counter==333, 'counter offer incorrect')
 action('CounterAccept'); assert(getState().money==667, 'purchase incorrect')
 action('Observe'); assert(getState().observed, 'observation missing')
 action('Store'); assert(getState().phase=='sell', 'storage missing')
 action('SellCollector'); assert(getState().money==1167 and getState().result=='collector', 'sale incorrect')
 action('Done'); assert(not panel.Visible, 'could not return to shop')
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
