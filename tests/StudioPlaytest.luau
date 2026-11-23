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
 assert(gui,'missing UI')
 local object=workspace:WaitForChild('MusicBox',10)
 assert(object and object:FindFirstChild('Body') and object.Body:FindFirstChild('InspectPrompt'),'missing world item')
 local open=gui:WaitForChild('OpenAppraisal',10)
 local panel=gui:WaitForChild('AppraisalPanel',10)
 assert(open and open.Visible and panel and not panel.Visible,'world view or appraisal entry missing')
 local input=game:GetService('UserInputService'):CreateVirtualInput()
 assert(input,'virtual input unavailable')
 local function click(node)
  local inset=game:GetService('GuiService'):GetGuiInset()
  local position=node.AbsolutePosition+node.AbsoluteSize/2+inset
  input:SendMousePosition(position)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,true,1)
  task.wait(.1)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,false,1)
  task.wait(.2)
 end
 task.wait(1)
 click(open)
 assert(panel.Visible,'appraisal did not open')
 local preview=panel:FindFirstChild('ItemPreview',true)
 local zoomIn=panel:FindFirstChild('ZoomIn',true)
 local zoomOut=panel:FindFirstChild('ZoomOut',true)
 assert(preview and zoomIn and zoomOut and preview.AbsoluteSize.Y>=300,'inspection view or zoom missing')
 local camera=preview:FindFirstChild('AppraisalCamera')
 assert(camera and camera.FieldOfView==50,'inspection camera missing')
 click(zoomIn)
 assert(camera.FieldOfView==42,'zoom in did not work')
 click(zoomOut)
 assert(camera.FieldOfView==50,'zoom out did not work')
 assert(panel:FindFirstChild('MarkReference',true),'reference material missing')
 local hasEstimateInput=false
 local deadline=os.clock()+10
 repeat
  for _,node in gui:GetDescendants() do
   if node:IsA('TextBox') and node.PlaceholderText=='나의 가치 추정액 입력' then hasEstimateInput=true end
  end
  if not hasEstimateInput then task.wait(.1) end
 until hasEstimateInput or os.clock()>=deadline
 for _,node in gui:GetDescendants() do
  if node:IsA('TextLabel') then
   assert(not string.find(node.Text,'250~450',1,true),'automatic estimate visible')
   assert(not string.find(node.Text,'300~400',1,true),'automatic estimate visible')
  end
 end
 assert(hasEstimateInput,'missing estimate input')
 local record=panel:FindFirstChild('EvidenceRecord',true)
 local repairMark=preview:FindFirstChild('RepairMark1',true)
 assert(record and string.find(record.Text,'제작 각인 미확인',1,true),'initial evidence status')
 assert(repairMark and repairMark.Transparency==1,'repair mark should start hidden')
 local scroll=preview.Parent
 local function findButton(text)
  for _,node in panel:GetDescendants() do
   if node:IsA('TextButton') and node.Text==text then return node end
  end
 end
 local function clickInScroll(node)
  assert(node,'tool button missing')
  scroll.CanvasPosition=Vector2.new(0,math.max(0,node.AbsolutePosition.Y-scroll.AbsolutePosition.Y+scroll.CanvasPosition.Y-30))
  task.wait(.2)
  click(node)
 end
 clickInScroll(findButton('확대경으로 각인 확인'))
 local evidenceDeadline=os.clock()+5
 while not string.find(record.Text,'제작 각인 확인:',1,true) and os.clock()<evidenceDeadline do task.wait(.1) end
 assert(string.find(record.Text,'점·마름모·점',1,true),'maker evidence missing')
 clickInScroll(findButton('자외선등으로 수선 흔적 확인'))
 evidenceDeadline=os.clock()+5
 while repairMark.Transparency~=0 and os.clock()<evidenceDeadline do task.wait(.1) end
 assert(repairMark.Transparency==0 and string.find(record.Text,'수선 흔적 확인:',1,true),'repair evidence missing')
 local res=remote:InvokeServer('get')
 assert(res and res.state,'missing state')
 local version=res.state.version
 local function go(a,v)
  local r=remote:InvokeServer(a,v,version)
  assert(r and r.ok,r and r.message or 'no response')
  version=r.state.version
  return r.state
 end
 go('estimate',700)
 go('disclose','mark');go('disclose','repair');go('negotiate')
 local invalid=remote:InvokeServer('offer',-10,version)
 assert(invalid and not invalid.ok and invalid.state.version==version,'invalid offer accepted')
 local s=go('offer',320);assert(s.counter==333 and s.estimate==700,'counter or estimate')
 local beforeBuy=version
 s=go('counterAccept');assert(s.money==667,'buy')
 local duplicate=remote:InvokeServer('counterAccept',nil,beforeBuy)
 assert(duplicate and not duplicate.ok and duplicate.state.money==667,'duplicate buy')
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
