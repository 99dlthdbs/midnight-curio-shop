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
task.delay(160,function() finish('FAIL timeout') end)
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
 local userInput=game:GetService('UserInputService')
 local input=userInput:CreateVirtualInput()
 local virtualOffset=Vector2.zero
 local lastRequest=0
 local function overlaps(a,b)
  return a.AbsolutePosition.X < b.AbsolutePosition.X+b.AbsoluteSize.X and b.AbsolutePosition.X < a.AbsolutePosition.X+a.AbsoluteSize.X
   and a.AbsolutePosition.Y < b.AbsolutePosition.Y+b.AbsoluteSize.Y and b.AbsolutePosition.Y < a.AbsolutePosition.Y+a.AbsoluteSize.Y
 end
 local function pace()
  local waitFor=1.9-(os.clock()-lastRequest)
  if waitFor>0 then task.wait(waitFor) end
  lastRequest=os.clock()
 end
 local function click(node)
  assert(node, 'missing button')
  pace()
  local inset=game:GetService("GuiService"):GetGuiInset()
  local position=node.AbsolutePosition+node.AbsoluteSize/2+inset+virtualOffset
  input:SendMousePosition(position)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,true,1)
  task.wait(.1)
  input:SendMouseButton(position,Enum.UserInputType.MouseButton1,false,1)
  task.wait(.4)
 end
 local function action(name)
  local node
  local deadline=os.clock()+5
  repeat
   node=panel:FindFirstChild(name,true)
   if not node then task.wait(.1) end
  until node or os.clock()>=deadline
  assert(node, 'missing action '..name)
  local top=node.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
  local bottom=top+node.AbsoluteSize.Y
  local scroll=panel.CanvasPosition.Y
  if top<scroll or node.AbsoluteSize.Y>panel.AbsoluteSize.Y then scroll=top
  elseif bottom>scroll+panel.AbsoluteSize.Y then scroll=bottom-panel.AbsoluteSize.Y end
  local maxScroll=math.max(0,panel.CanvasSize.Y.Offset-panel.AbsoluteSize.Y)
  scroll=math.clamp(scroll,0,maxScroll)
  if scroll~=panel.CanvasPosition.Y then
   panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,scroll)
   task.wait(.2)
  end
  click(node)
 end
 local open=gui:WaitForChild('OpenAppraisal',10)
 local readyDeadline=os.clock()+15
 repeat task.wait(.1) until (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y>200 and open.AbsolutePosition.Y>=0) or os.clock()>=readyDeadline
 assert(workspace.CurrentCamera.ViewportSize.Y>200 and open.AbsolutePosition.Y>=0, 'viewport not ready')
 local character=p.Character or p.CharacterAdded:Wait()
 local root=character:WaitForChild('HumanoidRootPart',10)
 assert(root, 'character not ready')
 root.CFrame=workspace.Customer.Body.CFrame*CFrame.new(0,0,6)
 task.wait(1)
 -- The Studio device emulator may offset virtual touches from GUI coordinates.
 -- Calibrate in an empty part of the temporary scene before activating controls.
 local safe=gui:WaitForChild('ViewportMeasure').AbsoluteSize
 local intended=Vector2.new(safe.X/2,math.max(130,safe.Y-30))
 local inset=game:GetService('GuiService'):GetGuiInset()
 local probe=intended+inset
 local observed
 local connection=userInput.InputBegan:Connect(function(event)
  if event.UserInputType==Enum.UserInputType.Touch or event.UserInputType==Enum.UserInputType.MouseButton1 then
   observed=Vector2.new(event.Position.X,event.Position.Y)
  end
 end)
 input:SendMousePosition(probe)
 task.wait(.1)
 input:SendMouseButton(probe,Enum.UserInputType.MouseButton1,true,1)
 task.wait(.1)
 input:SendMouseButton(probe,Enum.UserInputType.MouseButton1,false,1)
 task.wait(.2)
 connection:Disconnect()
 assert(observed,'virtual input calibration did not produce an input event')
 virtualOffset=intended-observed
 assert(virtualOffset.Magnitude<=150,'virtual input calibration is outside the expected viewport')
 print('CURIO_VIRTUAL_OFFSET',virtualOffset)
 click(open)
 if not panel.Visible then
  local arrivalDeadline=os.clock()+15
  repeat task.wait(.1) until (open.Active and open.Text=='물건 살펴보기') or os.clock()>=arrivalDeadline
  if open.Active and open.Text=='물건 살펴보기' then click(open) end
 end
 assert(panel.Visible, 'appraisal did not open')
 assert(gui:FindFirstChild('ItemPreview',true), 'missing preview')
 task.wait(.6) -- Record the settled inspection camera, not the opening tween.
 local measure=gui:WaitForChild('ViewportMeasure',10)
 local cameraFit=require(rep:WaitForChild('CurioCameraFit'))
 local safe=measure.AbsoluteSize
 print('CURIO_GUI_METRICS',workspace.CurrentCamera.ViewportSize,safe,panel.AbsoluteSize)
 print('CURIO_CAMERA_CONDITION',workspace.CurrentCamera.CFrame,workspace.CurrentCamera.FieldOfView,panel.CanvasPosition)
 local figmaExpected=safe.X>=565 and safe.X<=677 and safe.Y>=260 and safe.Y<=338
 local function checkSceneBounds(item)
  if not figmaExpected then return end
  local camera=workspace.CurrentCamera
  local preview=gui:FindFirstChild('ItemPreview',true)
  local inset=game:GetService('GuiService'):GetGuiInset()
  local function verticalBounds(part, upperHalf)
   local low,high=math.huge,-math.huge
   local mesh=part:FindFirstChildWhichIsA('SpecialMesh')
   local scale=mesh and mesh.Scale or Vector3.one
   local size=Vector3.new(part.Size.X*scale.X,part.Size.Y*scale.Y,part.Size.Z*scale.Z)
   for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
    local py=upperHalf and (y+1)*size.Y/4 or y*size.Y/2
    local world=part.CFrame:PointToWorldSpace(Vector3.new(x*size.X/2,py,z*size.Z/2))
    local point=camera:WorldToViewportPoint(world)
    assert(point.Z>0, item..' customer behind camera')
    low=math.min(low,point.Y) high=math.max(high,point.Y)
   end end end
   return low,high
  end
  local hairTop=verticalBounds(workspace.Customer.Hair,false)
  local _,headBottom=verticalBounds(workspace.Customer.Head,false)
  local _,torsoBottom=verticalBounds(workspace.Customer.Body,true)
  assert(hairTop>=2, item..' hair clips top: '..tostring(hairTop))
  assert(headBottom+8<=preview.AbsolutePosition.Y+inset.Y, item..' face is too close to preview: '..tostring(headBottom))
  assert(torsoBottom<=preview.AbsolutePosition.Y+inset.Y, item..' upper torso overlaps preview: '..tostring(torsoBottom))
	 local window=gui.Parent.NativeShopDecorLayer.NativeShopDecor.DecorWindow
	 if window.Visible then
	  for _,part in {workspace.Customer.Head,workspace.Customer.Hair} do
	   local mesh=part:FindFirstChildWhichIsA('SpecialMesh')
	   local scale=mesh and mesh.Scale or Vector3.one
	   local size=Vector3.new(part.Size.X*scale.X,part.Size.Y*scale.Y,part.Size.Z*scale.Z)
	   local left=math.huge
	   for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
	    local point=camera:WorldToViewportPoint(part.CFrame:PointToWorldSpace(Vector3.new(x*size.X/2,y*size.Y/2,z*size.Z/2)))
	    left=math.min(left,point.X)
	   end end end
	   assert(window.AbsolutePosition.X+window.AbsoluteSize.X+inset.X<=left,item..' night window covers customer')
	  end
	 end
  print('CURIO_SCENE_BOUNDS',item,hairTop,torsoBottom,preview.AbsolutePosition,preview.AbsoluteSize,inset)
  local model=preview:FindFirstChildWhichIsA('Model')
  local itemCamera=preview.CurrentCamera
  local size=preview.AbsoluteSize
  local tangent=math.tan(math.rad(itemCamera.FieldOfView/2))
  local left,right,top,bottom=math.huge,-math.huge,math.huge,-math.huge
  for _,part in model:GetDescendants() do if part:IsA('BasePart') then
   for _,world in cameraFit.partPoints(part,Vector3.new,Enum.PartType.Cylinder) do
    local localPoint=itemCamera.CFrame:PointToObjectSpace(world)
    local depth=-localPoint.Z
    assert(depth>0, item..' part behind preview camera')
    local px=size.X/2+localPoint.X/depth/tangent*size.Y/2
    local py=size.Y/2-localPoint.Y/depth/tangent*size.Y/2
    left=math.min(left,px) right=math.max(right,px) top=math.min(top,py) bottom=math.max(bottom,py)
   end
  end end
  assert(left>=-1 and top>=-1 and right<=size.X+1 and bottom<=size.Y+1,item..' clips preview bounds')
  print('CURIO_ITEM_BOUNDS',item,left,top,right,bottom,size)
 end
 checkSceneBounds('music')
 local function rotatePreview(item)
  local preview=gui:FindFirstChild('ItemPreview',true)
  local model=preview:FindFirstChildWhichIsA('Model')
  local detail=model:FindFirstChild(item=='music' and 'LidTrim' or 'HourIndex0')
  assert(detail and not detail.CanCollide and not detail.CanTouch and not detail.CanQuery, item..' native detail must not interfere with input or physics')
  for index=1,3 do
   local mark=model:FindFirstChild('RepairMark'..index)
   assert(mark and mark.Transparency==1,item..' must not reveal repair clues before discovery')
  end
  for index=1,(item=='music' and 3 or 5) do
   local mark=model:FindFirstChild((item=='music' and 'Mark' or 'Star')..index)
   assert(mark and mark.Transparency==1,item..' must not reveal marks before selecting the tool')
  end
  if item=='music' then
   assert(model.Lid.Size.Y>model.Lid.Size.Z and model:FindFirstChild('MusicBed') and model:FindFirstChild('MusicCylinder'),'open music box is missing its lid or mechanism')
   assert(model.MusicCylinder.Shape==Enum.PartType.Cylinder and model:FindFirstChild('MusicComb'),'music mechanism details missing')
   for _,name in {'MusicTurntable','MusicFigureStand','MusicFigure'} do
    local detail=model:FindFirstChild(name)
    assert(detail and not detail.CanCollide and not detail.CanTouch and not detail.CanQuery,'music figure must not block input')
   end
   for index=1,8 do
    local tooth=model:FindFirstChild('MusicTooth'..index)
    assert(tooth and not tooth.CanCollide and not tooth.CanTouch and not tooth.CanQuery,'mechanism must not block input')
   end
   local bounds={}
   local camera=preview.CurrentCamera
   local tangent=math.tan(math.rad(camera.FieldOfView/2))
   for index=1,3 do
    local mark=model:FindFirstChild('Mark'..index)
    local left,right=math.huge,-math.huge
    for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
     local world=mark.CFrame:PointToWorldSpace(Vector3.new(x*mark.Size.X/2,y*mark.Size.Y/2,z*mark.Size.Z/2))
     local point=camera.CFrame:PointToObjectSpace(world)
     local px=preview.AbsoluteSize.X/2+point.X/(-point.Z)/tangent*preview.AbsoluteSize.Y/2
     left=math.min(left,px) right=math.max(right,px)
    end end end
    assert(right-left>=7,'mark projected width is too small')
    table.insert(bounds,{left=left,right=right})
   end
   table.sort(bounds,function(a,b) return a.left<b.left end)
   assert(bounds[2].left-bounds[1].right>=3 and bounds[3].left-bounds[2].right>=3,'marks overlap')
   print('CURIO_MARK_GEOMETRY',preview.AbsoluteSize,bounds[1].left,bounds[1].right,bounds[2].left,bounds[2].right,bounds[3].left,bounds[3].right)
  end
  for _,name in {'LeftEar','RightEar','Collar','MouthCornerLeft','MouthCornerRight'} do
   local detail=workspace.Customer:FindFirstChild(name)
   assert(detail and not detail.CanCollide and not detail.CanTouch and not detail.CanQuery,'customer detail must not block interaction')
  end
  assert(workspace.Customer.Head:FindFirstChild('HeadMesh') and workspace.Customer.Hair:FindFirstChild('HairMesh'),'customer rounded meshes missing')
  local before=model:GetPivot()
  local inset=game:GetService('GuiService'):GetGuiInset()
  local start=preview.AbsolutePosition+preview.AbsoluteSize/2+inset+virtualOffset
  local finish=start+Vector2.new(28,12)
  input:SendMousePosition(start)
  task.wait(.1)
  input:SendMouseButton(start,Enum.UserInputType.MouseButton1,true,1)
  task.wait(.1)
  input:SendMousePosition(finish)
  task.wait(.2)
  input:SendMouseButton(finish,Enum.UserInputType.MouseButton1,false,1)
  task.wait(.2)
  assert(model:GetPivot()~=before,item..' virtual drag did not rotate the item')
  assert(panel.ScrollingEnabled,item..' drag did not restore scrolling')
  checkSceneBounds(item..' rotated')
  print('CURIO_ROTATION_PASS',item)
 end
 rotatePreview('music')
 if figmaExpected then
  assert(gui:WaitForChild('ClueBoard').Visible,'missing clue board')
  for _,name in {'InspectTool','MarkTool','RepairTool'} do
   local tool=panel:FindFirstChild(name,true)
   local face=tool and tool:FindFirstChild('CompactFace')
   assert(tool and tool.AbsoluteSize.X>=44 and tool.AbsoluteSize.Y>=44 and face and face:FindFirstChild('ToolRim') and face:FindFirstChild('NativeIcon'), 'native icon or hit target missing: '..name)
   assert(tool.Text~='' and face.Text=='', 'default tool is an icon with a full button name: '..name)
  end
  do
   local service=game:GetService('GuiService')
   local before=panel.CanvasPosition
   local preview=gui:FindFirstChild('ItemPreview',true)
   local mark,repair=panel:FindFirstChild('MarkTool',true),panel:FindFirstChild('RepairTool',true)
   service.SelectedObject=mark
   task.wait(.2)
   local hint=mark:FindFirstChild('ToolHint')
   assert(hint and hint.Visible and hint.Text==mark.Text and not hint.Active and not hint.Selectable,'mark focus explanation missing')
   assert(not overlaps(hint,preview) and not overlaps(hint,mark) and not overlaps(hint,repair),'mark explanation covers scene or controls')
   local measured=game:GetService('TextService'):GetTextSize(hint.Text,hint.TextSize,hint.Font,Vector2.new(hint.AbsoluteSize.X,10000))
   assert(measured.Y<=hint.AbsoluteSize.Y,'mark explanation is truncated')
   service.SelectedObject=repair
   task.wait(.2)
   assert(not hint.Visible and repair.ToolHint.Visible and repair.ToolHint.Text==repair.Text,'repair focus explanation missing or stale')
   assert(panel.CanvasPosition==before,'focus explanation changed the user scroll')
   service.SelectedObject=nil
   task.wait(.2)
   assert(not repair.ToolHint.Visible,'explanation persisted after focus left')
  end
  assert(gui.CloseAppraisal:FindFirstChild('NativeIcon') and gui.CloseAppraisal.Text=='가게','back icon or label missing')
  assert(gui.AppraisalHelp.CompactFace:FindFirstChild('NativeIcon'),'help icon missing')
  local boardIcons=0
  for _, child in gui.ClueBoard:GetChildren() do if child.Name=='NativeIcon' then boardIcons+=1 end end
  assert(boardIcons==3 and gui.ClueBoard.MarkMissing.Visible and not gui.ClueBoard.MarkFound.Visible,'clue, story, or missing-state shapes missing')
  assert(not gui.ClueBoard:FindFirstChild('MarkName') and not gui.ClueBoard:FindFirstChild('RepairName'),'repeated clue labels should not appear on the board')
  local decorScreen=gui.Parent:WaitForChild('NativeShopDecorLayer',10)
  local decor=decorScreen:WaitForChild('NativeShopDecor',10)
  assert(decor.Visible and decorScreen.DisplayOrder<gui.DisplayOrder,'native decor must stay behind controls')
	  assert(decor.DecorWindow.Visible and decor.DecorWindow.AbsoluteSize.X>=84 and decor.DecorWindow.AbsoluteSize.Y>=40 and decor.DecorWindow.NightPane:FindFirstChild('Moon') and decor.DecorWindow.NightPane:FindFirstChild('WindowMullion') and decor.DecorWindow:FindFirstChild('WindowSill'),'framed night window missing')
  for _,name in {'DecorWindow','DecorShelf','DecorLamp','DecorSideWindow'} do assert(decor:FindFirstChild(name),'missing native decor '..name) end
  assert((safe.X>=592 and decor.DecorSideWindow.Visible or safe.X<592 and not decor.DecorSideWindow.Visible) and (not decor.DecorSideWindow.Visible or not overlaps(decor.DecorSideWindow,gui.ClueBoard) and not overlaps(decor.DecorSideWindow,gui:FindFirstChild('ItemPreview',true))),'side window must be wide enough and stay outside board and item')
  assert(decor.DecorShelf.Visible and (not decor.DecorWindow.Visible or not overlaps(decor.DecorWindow,gui.ClueBoard)),'small decor should fit outside board and tools')
  for _,node in decor:GetDescendants() do
   if node:IsA('GuiObject') then assert(not node.Active and not node.Selectable,'decor must not intercept input') end
  end
  local balance=gui:WaitForChild('AppraisalBalance')
  assert(balance.Visible and balance.Text:find('1000',1,true),'balance not bound to state')
  assert(gui.ClueBoard.MarkStatus.Text:find('아직 못 찾음',1,true),'undiscovered status missing')
  local fixedPreview=gui:FindFirstChild('ItemPreview',true)
  local sceneBefore=fixedPreview.AbsolutePosition
  -- Inject a legacy overflow range and user scroll to exercise preservation.
  panel.CanvasSize=UDim2.fromOffset(0,panel.AbsoluteSize.Y+300)
  panel.CanvasPosition=Vector2.new(0,250)
  task.wait(.2)
  assert(panel.CanvasPosition.Y==250 and fixedPreview.AbsolutePosition==sceneBefore,'manual stage scroll must not move the item')
  click(gui:WaitForChild('ClueStory'))
  local info=gui:WaitForChild('PriceHelpPanel')
  assert(info.Visible and info.Text.Text:find('표시 공개 +20코인',1,true),'price and story information unavailable')
  assert(info.Text.Text:find('이름표는 표시',1,true) and info.Text.Text:find('렌치는 자국',1,true) and info.Text.Text:find('표시 아직 못 찾음',1,true),'icon meanings and state must remain available in words')
  assert(gui.AppraisalHelp.CompactFace.CloseIcon.Visible and not gui.AppraisalHelp.CompactFace.NativeIcon.Visible,'help must show the close icon')
  local preview=gui:FindFirstChild('ItemPreview',true)
  local previewPosition,stagePosition=preview.AbsolutePosition,panel.CanvasPosition
  assert(preview.Parent==gui and info:FindFirstChild('Message') and info:FindFirstChild('Money') and info:FindFirstChild('Decline'),'independent information content missing')
  assert(info.Decline.AbsoluteSize.X>=44 and info.Decline.AbsoluteSize.Y>=44,'decline target too small')
  local readingOffset=math.min(80,math.max(0,info.CanvasSize.Y.Offset-info.AbsoluteSize.Y))
  assert(readingOffset>0,'information pane cannot scroll')
  info.CanvasPosition=Vector2.new(0,readingOffset)
  task.wait(.2)
  assert(preview.AbsolutePosition==previewPosition and panel.CanvasPosition==stagePosition,'information scroll moved the scene')
  assert(decor.Visible and decor.DecorWindow.Visible and not decor.DecorSideWindow.Visible,'only safe decor should remain during reading')
  assert(not overlaps(decor.DecorWindow,info) and not overlaps(decor.DecorWindow,preview),'night window must not cover information or item')
  click(gui:WaitForChild('AppraisalHelp'))
  assert(not info.Visible,'could not close price and story information')
  assert(not gui.AppraisalHelp.CompactFace.CloseIcon.Visible and gui.AppraisalHelp.CompactFace.NativeIcon.Visible,'help must restore the book icon')
  assert(decor.Visible,'decor should return after help closes')
  click(gui:WaitForChild('ClueStory'))
  assert(info.Visible and info.CanvasPosition.Y==readingOffset and panel.CanvasPosition==stagePosition,'reopening must preserve the reading position')
  -- Resize the actual stage object in this isolated run; this is not a device simulator viewport change.
  panel.CanvasPosition=Vector2.new(0,12)
  local originalSize=panel.Size
  panel.Size=UDim2.new(originalSize.X.Scale,originalSize.X.Offset-112,originalSize.Y.Scale,originalSize.Y.Offset)
  task.wait(.3)
  assert(panel.CanvasPosition.Y==12 and info.CanvasPosition.Y==readingOffset,'narrow stage resize changed user scroll')
  panel.Size=originalSize
  task.wait(.3)
  assert(panel.CanvasPosition.Y==12 and info.CanvasPosition.Y==readingOffset,'return stage resize changed user scroll')
  print('CURIO_STAGE_RESIZE_SCROLL_PASS',panel.CanvasPosition,info.CanvasPosition,panel.CanvasSize,panel.AbsoluteSize)
  click(gui:WaitForChild('AppraisalHelp'))
  panel.CanvasPosition=Vector2.zero -- Simulate the user returning to the tools.
  action('InspectTool')
  assert(gui.ScrollHint.Text.Text:find('돌려봐요',1,true),'inspection instruction unavailable')
  local hintDeadline=os.clock()+8
  repeat task.wait(.1) until gui.AppraisalBalance.Visible or os.clock()>=hintDeadline
  assert(gui.AppraisalBalance.Visible and gui.CustomerBubble.Visible,'short hint did not restore the header')
 end
 local function getState()
  pace()
  local response=remote:InvokeServer('get')
  assert(response and response.ok and response.state, 'state unavailable: '..tostring(response and response.message))
  return response.state
 end
 local function checkHelpAnswerGuard(item)
  local answer=panel:FindFirstChild('Answer3',true)
  assert(answer and answer.Selectable,item..' answer should start keyboard-selectable')
  local opener=gui:WaitForChild('AppraisalHelp')
  if not opener.Visible then opener=gui:WaitForChild('ClueStory') end
  assert(opener.Visible,item..' information opener unavailable')
  click(opener)
  local info=gui:WaitForChild('PriceHelpPanel')
  assert(info.Visible and not answer.Selectable,item..' help should remove answers from keyboard navigation')
  -- Exercise real GUI resizing while an answer cannot take keyboard selection.
  local guiService=game:GetService('GuiService')
  guiService.SelectedObject=answer
  local oldSize=panel.Size
  panel.Size=UDim2.new(oldSize.X.Scale,oldSize.X.Offset-112,oldSize.Y.Scale,oldSize.Y.Offset)
  task.wait(.2)
  assert(info.Visible and not answer.Selectable,item..' resized help must retain the answer navigation guard')
  panel.Size=oldSize
  task.wait(.2)
  assert(info.Visible and not answer.Selectable and not getState().discovered.repair,item..' returning width must retain the guard')
  guiService.SelectedObject=nil
  return info
 end
 local prompt=workspace.Customer.Body.InspectPrompt
 assert(not prompt.Enabled, 'interaction prompt visible during appraisal')
 action('MarkTool')
 do
  local model=gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model')
  for index=1,3 do assert(model['Mark'..index].Transparency==0,'music mark must be observable while choosing') end
 end
 if figmaExpected then
  assert(panel:WaitForChild('ClueAnswerPanel').Visible,'missing answer panel')
  local decor=gui.Parent.NativeShopDecorLayer.NativeShopDecor
  assert(not decor.DecorWindow.Visible or not overlaps(decor.DecorWindow,gui.ClueBoard),'window must stay outside board')
  assert(not decor.DecorShelf.Visible or not overlaps(decor.DecorShelf,panel.ClueAnswerPanel),'shelf must stay outside answers')
  local answer=panel:FindFirstChild('Answer2',true)
  assert(answer and answer.AbsoluteSize.X>=44 and answer.AbsoluteSize.Y>=44,'answer hit area too small')
  assert(panel:WaitForChild('FigmaPrice').Visible,'price is inaccessible while selecting a clue')
  assert(panel.FigmaPrice.CompactFace:FindFirstChild('NativeIcon'),'price icon missing')
  local price=panel.FigmaPrice
  local coin=price.CompactFace.NativeIcon
  assert(price.Text=='가격 정하기' and price.AbsoluteSize.X>=44 and price.AbsoluteSize.Y>=44,'price name or hit target missing')
  assert(coin:FindFirstChild('CoinRim') and coin:FindFirstChild('CoinFace') and coin.AbsoluteSize.X==26 and coin.AbsoluteSize.Y==26,'large round coin missing')
  assert(coin.AbsolutePosition.X>=price.AbsolutePosition.X and coin.AbsolutePosition.Y>=price.AbsolutePosition.Y and coin.AbsolutePosition.X+coin.AbsoluteSize.X<=price.AbsolutePosition.X+price.AbsoluteSize.X and coin.AbsolutePosition.Y+coin.AbsoluteSize.Y<=price.AbsolutePosition.Y+price.AbsoluteSize.Y,'coin exceeds its hit target')
 end
 action('Answer2')
 assert(getState().appraisalMistakes==1 and not getState().discovered.mark, 'wrong answer not recorded')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').Mark1.Transparency==0,'music mark must remain observable on retry')
 local notice=gui:WaitForChild('DiscoveryFeedback',10)
 assert(notice.Visible and notice.Text.Text=='다시 살펴보고 골라요!', 'retry feedback missing')
 action('Answer1'); assert(getState().discovered.mark, 'mark not found')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').Mark1.Transparency==0,'discovered music mark must remain visible')
 assert(notice.Visible and notice.Text.Text=='★ 표시 발견!', 'discovery feedback missing')
 assert(gui:FindFirstChild('FoundClues',true).Visible, 'discovery not shown')
 if figmaExpected then assert(gui.ClueBoard.MarkStatus.Text:find('찾음',1,true) and gui.ClueBoard.MarkFound.Visible and not gui.ClueBoard.MarkMissing.Visible,'confirmed clue not shown on board') end
 action('MarkTool'); assert(getState().disclosed.mark, 'mark not shared')
 action('RepairTool')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').RepairMark1.Transparency==0,'music repair must be observable while choosing')
 if figmaExpected then checkHelpAnswerGuard('music') end
 action('Answer3'); assert(getState().discovered.repair, 'repair not found')
 if figmaExpected then assert(not gui.PriceHelpPanel.Visible,'explicit pointer answer should dismiss help') end
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').RepairMark1.Transparency==0,'discovered music repair must remain visible')
 action('RepairTool'); assert(getState().disclosed.repair, 'repair not shared')
 action('Negotiate'); assert(getState().phase=='negotiate', 'negotiation did not open')
 action('Offer'); local offered=getState()
 assert(offered.phase=='counter' and offered.counter==333, 'counter offer incorrect: '..tostring(offered.phase)..' / '..tostring(offered.counter))
 action('CounterAccept'); assert(getState().money==667, 'purchase incorrect')
 action('Observe'); assert(getState().observed, 'observation missing')
 action('Store'); assert(getState().phase=='sell', 'storage missing')
 action('SellCollector'); assert(getState().money==1167 and getState().result=='collector', 'sale incorrect')
 action('Next')
 local nextState=getState()
 assert(nextState.phase=='waiting' and nextState.itemId=='pocketWatch', 'next customer did not retain the next item')
 click(open)
 if not panel.Visible then
  local arrivalDeadline=os.clock()+15
  repeat task.wait(.1) until (open.Active and open.Text=='물건 살펴보기') or os.clock()>=arrivalDeadline
  if open.Active and open.Text=='물건 살펴보기' then click(open) end
 end
 assert(panel.Visible and getState().itemId=='pocketWatch', 'watch appraisal did not open')
 task.wait(.6)
 checkSceneBounds('watch')
 rotatePreview('watch')
 if figmaExpected then assert(gui.AppraisalBalance.Text:find('1167',1,true),'next balance not bound to state') end
 action('MarkTool')
 for index=1,5 do assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model')['Star'..index].Transparency==0,'watch mark must be observable while choosing') end
 action('Answer2'); assert(not getState().discovered.mark, 'wrong watch mark was accepted')
 action('Answer1'); assert(getState().discovered.mark, 'watch mark not found')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').Star1.Transparency==0,'discovered watch mark must remain visible')
 action('RepairTool')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').RepairMark1.Transparency==0,'watch repair must be observable while choosing')
 if figmaExpected then checkHelpAnswerGuard('watch') end
 action('Answer1'); assert(not getState().discovered.repair, 'wrong watch repair was accepted')
 if figmaExpected then assert(not gui.PriceHelpPanel.Visible,'explicit pointer answer should dismiss help') end
 action('Answer3'); assert(getState().discovered.repair, 'watch repair not found')
 assert(gui:FindFirstChild('ItemPreview',true):FindFirstChildWhichIsA('Model').RepairMark1.Transparency==0,'discovered watch repair must remain visible')
 if figmaExpected then
  click(gui:WaitForChild('ClueStory'))
  local info=gui:WaitForChild('PriceHelpPanel')
  assert(info.Visible and info:FindFirstChild('Decline'), 'decline must be reachable in information pane')
  info.CanvasPosition=Vector2.zero
  click(info.Decline)
  assert(getState().phase=='closed','declining from the information pane failed')
 end
 click(gui:WaitForChild('CloseAppraisal'))
 assert(not panel.Visible and prompt.Enabled, 'could not return to shop or restore prompt')
end)
done:FireServer(ok and 'PLAYTEST_PASS' or ('FAIL '..tostring(err)))
]=]
client.Parent=game:GetService('StarterPlayer').StarterPlayerScripts
print('PLAYTEST_START')
local ok,result=pcall(function() return game:GetService('StudioTestService'):ExecutePlayModeAsync('curio') end)
print('PLAYTEST_RESULT',ok,result)
if ok and result == nil then
 task.wait(165)
end
