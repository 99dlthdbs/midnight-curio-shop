-- Disabled product candidate: the server owns story identity, ordering and choices.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local GuiService=game:GetService("GuiService")
local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
local Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
local remote = Sync.client(script)
local gui=Instance.new("ScreenGui")
gui.Name="FollowupCandidate" gui.ResetOnSpawn=false gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets gui.SafeAreaCompatibility=Enum.SafeAreaCompatibility.None gui.DisplayOrder=200
gui.Parent=Players.LocalPlayer:WaitForChild("PlayerGui")
local root=Instance.new("Frame") root.Size=UDim2.fromScale(1,1) root.BackgroundColor3=Color3.fromRGB(43,34,36) root.Visible=false root.Active=true root.Parent=gui
root.SelectionGroup=true
root.SelectionBehaviorUp=Enum.SelectionBehavior.Stop root.SelectionBehaviorDown=Enum.SelectionBehavior.Stop
root.SelectionBehaviorLeft=Enum.SelectionBehavior.Stop root.SelectionBehaviorRight=Enum.SelectionBehavior.Stop
local close=Instance.new("TextButton") close.Name="FollowupClose" close.Text="물건으로 돌아가기" close.TextWrapped=true close.TextScaled=true close.Selectable=true close.SelectionOrder=1 close.Size=UDim2.fromOffset(144,38) close.Position=UDim2.new(1,-152,0,4) close.Parent=root
local previousFocus,returnFocus
local function usable(target)
 if not gui.Parent or not target or not target.Parent or not target:IsDescendantOf(gui.Parent) or not target.Active or not target.Selectable then return false end
 local p,z=target.AbsolutePosition,target.AbsoluteSize
 if z.X<=0 or z.Y<=0 then return false end
 local node=target
 while node and node~=gui.Parent do
  if node:IsA("GuiObject") and not node.Visible then return false end
  if node:IsA("LayerCollector") and not node.Enabled then return false end
  if node:IsA("ScreenGui") or (node:IsA("GuiObject") and (node.ClipsDescendants or node:IsA("ScrollingFrame"))) then
   local a,b=node.AbsolutePosition,node.AbsoluteSize
   if p.X+z.X<=a.X or p.Y+z.Y<=a.Y or p.X>=a.X+b.X or p.Y>=a.Y+b.Y then return false end
  end
  node=node.Parent
 end
 return node==gui.Parent
end
-- An entry selected by keyboard can be activated before its scroll layout updates.
-- Restoring this one selected entry triggers its SelectionGained scroll handler again.
local function scrollableEntry(target)
 if not gui.Parent or not target or target.Name~="FollowupEntry" or not target.Parent or not target:IsDescendantOf(gui.Parent) or not target.Active or not target.Selectable then return false end
 if target.AbsoluteSize.X<=0 or target.AbsoluteSize.Y<=0 then return false end
 local node,viewport=target,nil
 while node and node~=gui.Parent do
  if node:IsA("GuiObject") and not node.Visible then return false end
  if node:IsA("LayerCollector") and not node.Enabled then return false end
  if node:IsA("ScrollingFrame") and not viewport then viewport=node end
  if node~=viewport and (node:IsA("ScreenGui") or (node:IsA("GuiObject") and node.ClipsDescendants)) then
   local subject=viewport or target
   local p,z=subject.AbsolutePosition,subject.AbsoluteSize local a,b=node.AbsolutePosition,node.AbsoluteSize
   if z.X<=0 or z.Y<=0 or p.X+z.X<=a.X or p.Y+z.Y<=a.Y or p.X>=a.X+b.X or p.Y>=a.Y+b.Y then return false end
  end
  node=node.Parent
 end
 return node==gui.Parent and viewport~=nil
end
local function closePanel()
 if not root.Visible then return end
 local selected=GuiService.SelectedObject
 if selected and selected:IsDescendantOf(root) then
  local restore=usable(previousFocus) and previousFocus or (usable(returnFocus) and returnFocus or nil)
  if not restore and previousFocus==returnFocus and scrollableEntry(returnFocus) then restore=returnFocus end
  GuiService.SelectedObject=restore
 end
 Sync.setModal(false,script) root.Visible=false previousFocus=nil returnFocus=nil
end
close.Activated:Connect(closePanel)
script.Destroying:Connect(function() if root.Visible then closePanel() end end)
local function fixed(text)
 local x=Instance.new("TextLabel") x.Text=text x.TextWrapped=true x.TextScaled=true
 x.TextColor3=Color3.fromRGB(255,245,222) x.BackgroundColor3=Color3.fromRGB(43,34,36) x.Parent=root return x
end
local request=fixed("후속 부탁 확인 전")
local resultViewport=Instance.new("ScrollingFrame") resultViewport.Name="FollowupResultViewport" resultViewport.BackgroundColor3=Color3.fromRGB(43,34,36) resultViewport.AutomaticCanvasSize=Enum.AutomaticSize.Y resultViewport.CanvasSize=UDim2.new() resultViewport.ScrollBarThickness=6 resultViewport.Active=true resultViewport.Selectable=true resultViewport.Parent=root
local result=Instance.new("TextLabel") result.Name="FollowupResultText" result.Size=UDim2.new(1,-10,0,0) result.AutomaticSize=Enum.AutomaticSize.Y result.Text="현재 거래를 확인해 주세요." result.TextWrapped=true result.TextScaled=false result.TextSize=16 result.Font=Enum.Font.Gotham result.TextYAlignment=Enum.TextYAlignment.Top result.BackgroundTransparency=1 result.TextColor3=Color3.fromRGB(255,245,222) result.Parent=resultViewport
local panel=Instance.new("ScrollingFrame") panel.BackgroundColor3=Color3.fromRGB(43,34,36) panel.AutomaticCanvasSize=Enum.AutomaticSize.Y panel.CanvasSize=UDim2.new() panel.ScrollBarThickness=8 panel.Parent=root
local function layout()
 local w,h=root.AbsoluteSize.X,root.AbsoluteSize.Y local margin=h<=400 and (w>=500 and 144 or math.floor(w*.225)) or math.floor(w*.05)
 local width=math.max(1,w-2*margin)
 request.Position=UDim2.new(0,margin,0,44) request.Size=UDim2.new(0,width,0,52)
 panel.Position=UDim2.new(0,margin,0,100) panel.Size=UDim2.new(0,width,1,-160)
 resultViewport.Position=UDim2.new(0,margin,1,-56) resultViewport.Size=UDim2.new(0,width,0,56)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) layout()
local list=Instance.new("UIListLayout") list.SortOrder=Enum.SortOrder.LayoutOrder list.Padding=UDim.new(0,6) list.Parent=panel
local descriptions={
 musicBox="손님: 수리 기록을 위해 오르골 수선 자국의 줄 수를 확인해 주세요.",
 pocketWatch="손님: 닮은 두 시계를 구별할 표시와 필요하면 수선도 확인해 주세요.",
 paperLantern="손님: 검토 카드에 이음새와 필요하면 불빛을 표시해 주세요.",
 teaCup="손님: 잔을 전달하기 전 누수를 확인하고 비울지 정해 주세요.",
 deskPhone="손님: 옮기기 전 분리 후 표시와 검토 화면의 연결 상태를 확인해 주세요.",
 compass="손님: 두 방향을 비교하고 돌린 문자 도식의 바늘을 확인해 주세요."
}
local specs={
 musicBox={{"수선 살펴보기","viewRepair"},{"수선 1줄","repair1"},{"수선 2줄","repair2"},{"수선 3줄","repair3"},{"수선 공개","share"},{"공개 보류","hold"}},
 pocketWatch={{"표시 살펴보기","viewMark"},{"표시 원","markCircle"},{"표시 별","markStar"},{"수선 살펴보기","viewRepair"},{"수선 1줄","repair1"},{"수선 2줄","repair2"},{"수선 3줄","repair3"},{"표시만 공개","markOnly"},{"둘 다 공개","both"}},
 paperLantern={{"이음새 살펴보기","seam"},{"이음새 떨어짐","seamWrong"},{"이음새 겹침","seamRight"},{"불빛 살펴보기","shade"},{"한쪽 어두움","shadeWrong"},{"불빛 고름","shadeRight"},{"이음새만 카드에","seamOnly"},{"둘 다 카드에","both"}},
 teaCup={{"물을 부어 보기","pour"},{"물이 새요","wrong"},{"물이 새지 않아요","right"},{"물을 담아 두기","keep"},{"잔 비우기","empty"}},
 deskPhone={{"전원 분리 비교","unplug"},{"표시가 켜지지 않아요","wrong"},{"표시가 다시 켜져요","right"},{"분리 상태 유지","disconnected"},{"검토 화면 연결 상태로","connected"}},
 compass={{"덮개 열기","open"},{"덮개 화살표","lid"},{"바늘","needle"},{"같은 방향","wrong"},{"다른 방향","right"},{"도식 오른쪽으로 돌리기","turn"},{"돌린 바늘 왼쪽","turnWrong"},{"돌린 바늘 위쪽","turnRight"},{"돌린 도식 유지","keep"},{"도식 복원","reset"}}
}
local order=0 local groups={} local state,token=nil,nil local busy,locked=false,false
local function button(text,callback)
 local x=Instance.new("TextButton") order+=1 x.LayoutOrder=order x.Size=UDim2.new(1,-8,0,48) x.Text=text x.TextWrapped=true x.TextScaled=true x.Selectable=true x.Parent=panel x.Activated:Connect(callback) return x
end
local function setGroup(item)
 request.Text=descriptions[item] or "이 거래에서 후속 부탁을 확인할 수 없어요."
 for name,items in groups do for _,x in items do x.Visible=name==item end end
end
local function summary(f)
 local choices={share="수선을 공개했어요.",hold="수선 공개를 보류했어요.",markOnly="별 표시만 공개했어요.",both=f.item=="paperLantern" and "이음새와 불빛을 카드에 표시했어요." or "표시와 수선을 공개했어요.",seamOnly="이음새만 카드에 표시했어요.",empty="검토 화면에서 잔을 비웠어요.",keep=f.item=="teaCup" and "검토 화면에서 물을 유지해요." or "돌린 문자 도식을 유지해요.",connected="검토 화면을 연결 상태로 되돌려 재관찰이 필요해요.",disconnected="검토 화면에서 분리 상태를 유지해요.",reset="문자 도식을 원래대로 돌렸어요."}
 return f.choice and choices[f.choice] or "후속 부탁을 이어서 확인해요."
end
local function refresh(synchronized)
 if busy then return end busy=true
 local ok,r
 if synchronized then ok,r=true,synchronized else ok,r=pcall(function() return remote:InvokeServer("get") end) end busy=false
 if not ok or type(r)~="table" or not r.ok or type(r.state)~="table" then locked=true result.Text="상태를 확인하지 못했어요. 다시 확인해 주세요." return end
 state=r.state token=r.storyToken
 local selected=type(state.itemId)=="string" and type(r.story)=="table" and r.story.id==state.itemId..":followup" and r.story.item==state.itemId and r.story.token==token
 locked=state.phase~="inspect" or type(token)~="string" or token~=state.curioPriceRef or not descriptions[state.itemId] or not selected
 setGroup(not locked and state.itemId or nil)
 if locked then result.Text="발급된 후속 사연을 확인할 수 없어요."
 elseif state.curioFollowup then result.Text=Presentation.text(state)
 else result.Text="후속 기록을 확인할 수 없어요. 시작을 선택할 수 있어요." end
end
local function act(step)
 if busy or locked or not state or not token then return end busy=true
 local ok,r=pcall(function() return remote:InvokeServer("followup",{token=token,step=step},state.version) end) busy=false
 if not ok or type(r)~="table" or type(r.state)~="table" then locked=true result.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." return end
 if r.state.curioPriceRef~=token or r.state.itemId~=state.itemId then locked=true result.Text="거래가 바뀌었어요. 현재 상태를 다시 확인해 주세요." return end
 state=r.state result.Text=r.message or "상태를 확인했어요."
end
button("현재 상태 다시 확인",function() refresh() end)
button("후속 부탁 시작",function() act("start") end)
for item,entries in specs do
 groups[item]={}
 for _,entry in entries do local x=button(entry[1],function() act(entry[2]) end) x.Visible=false table.insert(groups[item],x) end
end
Sync.watch(script,function(kind,snapshot)
 if kind=="unknown" then locked=true result.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." return end
 if snapshot and type(snapshot.state)=="table" and not busy and (locked or not state or snapshot.state.version>state.version) then refresh(snapshot) end
end)
Sync.registerFollowup(script,function(origin)
 if root.Visible then return false end
 previousFocus=GuiService.SelectedObject returnFocus=origin
 root.Visible=true Sync.setModal(true,script)
 GuiService.SelectedObject=close
 refresh()
 return true
end)
