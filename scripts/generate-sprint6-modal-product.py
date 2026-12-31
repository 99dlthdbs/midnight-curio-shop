#!/usr/bin/env python3
"""Derive a modal and inspection-layout candidate without changing fixed QA sources."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-modal-product'
def read(p): return (ROOT/p).read_text()
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
files={}
follow=read('review/sprint6-sync-product/Followup.client.luau')
follow=once(follow,'local ReplicatedStorage=game:GetService("ReplicatedStorage")','local ReplicatedStorage=game:GetService("ReplicatedStorage")\nlocal GuiService=game:GetService("GuiService")')
follow=once(follow,'gui.Name="FollowupCandidate" gui.ResetOnSpawn=false gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets','gui.Name="FollowupCandidate" gui.ResetOnSpawn=false gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets gui.SafeAreaCompatibility=Enum.SafeAreaCompatibility.None gui.DisplayOrder=200')
follow=once(follow,'local root=Instance.new("Frame") root.Size=UDim2.fromScale(1,1) root.BackgroundColor3=Color3.fromRGB(43,34,36) root.Visible=false root.Parent=gui','''local root=Instance.new("Frame") root.Size=UDim2.fromScale(1,1) root.BackgroundColor3=Color3.fromRGB(43,34,36) root.Visible=false root.Active=true root.Parent=gui
root.SelectionGroup=true
root.SelectionBehaviorUp=Enum.SelectionBehavior.Stop root.SelectionBehaviorDown=Enum.SelectionBehavior.Stop
root.SelectionBehaviorLeft=Enum.SelectionBehavior.Stop root.SelectionBehaviorRight=Enum.SelectionBehavior.Stop''')
follow=once(follow,'local function fixed(text)','''local close=Instance.new("TextButton") close.Name="FollowupClose" close.Text="물건으로 돌아가기" close.TextWrapped=true close.TextScaled=true close.Selectable=true close.SelectionOrder=1 close.Size=UDim2.fromOffset(144,38) close.Position=UDim2.new(1,-152,0,4) close.Parent=root
local previousFocus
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
local function closePanel()
 if not root.Visible then return end
 toggle.Visible=true
 local selected=GuiService.SelectedObject
 if selected and selected:IsDescendantOf(root) then GuiService.SelectedObject=usable(previousFocus) and previousFocus or (gui.Parent and toggle.Parent and toggle or nil) end
 Sync.setModal(false,script) root.Visible=false previousFocus=nil
end
close.Activated:Connect(closePanel)
script.Destroying:Connect(function() if root.Visible then closePanel() end end)
local function fixed(text)''')
follow=once(follow,' request.Position=UDim2.new(0,margin,0,0) request.Size=UDim2.new(0,width,0,72)\n panel.Position=UDim2.new(0,margin,0,76) panel.Size=UDim2.new(0,width,1,-148)\n result.Position=UDim2.new(0,margin,1,-68) result.Size=UDim2.new(0,width,0,68)', ' request.Position=UDim2.new(0,margin,0,44) request.Size=UDim2.new(0,width,0,52)\n panel.Position=UDim2.new(0,margin,0,100) panel.Size=UDim2.new(0,width,1,-160)\n result.Position=UDim2.new(0,margin,1,-56) result.Size=UDim2.new(0,width,0,56)')
follow=once(follow,'button("후속 부탁 닫기",function() root.Visible=false end)\ntoggle.Activated:Connect(function() root.Visible=not root.Visible if root.Visible then refresh() end end)', '''toggle.Activated:Connect(function()
 if root.Visible then closePanel() return end
 previousFocus=GuiService.SelectedObject
 root.Visible=true toggle.Visible=false Sync.setModal(true,script)
 GuiService.SelectedObject=close
 refresh()
end)''')
files['Followup.client.luau']=follow
broker=read('review/sprint6-sync-product/SyncBroker.luau')
broker=once(broker,'local watchers={} local waiting=false','local watchers={} local waiting=false\nlocal modalWatchers={} local modalOpen=false local modalOwner=nil')
broker=once(broker,'function Broker.request(owner,action,value,version)','''function Broker.watchModal(owner,fn)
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
 if modalOpen and owner~=modalOwner then return {ok=false,reason="throttled",message="후속 부탁을 닫고 다시 시도하세요."} end''')
files['SyncBroker.luau']=broker
cup=read('review/sprint6-sync-product/Cup.client.luau')
cup=once(cup,'gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets','gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets\ngui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None')
cup=once(cup,'local preview = Instance.new("ViewportFrame")\nlocal function resizePreview()', '''local inspection=Instance.new("Frame") inspection.Name="CupInspection" inspection.Size=UDim2.new(1,0,0,0) inspection.AutomaticSize=Enum.AutomaticSize.Y inspection.BackgroundTransparency=1
place(inspection)
local inspectionLayout=Instance.new("UIListLayout") inspectionLayout.SortOrder=Enum.SortOrder.LayoutOrder inspectionLayout.Padding=UDim.new(0,4) inspectionLayout.Parent=inspection
local rotationRow=Instance.new("Frame") rotationRow.Size=UDim2.new(1,0,0,44) rotationRow.LayoutOrder=1 rotationRow.BackgroundTransparency=1 rotationRow.Parent=inspection
local leftTurn=Instance.new("TextButton") leftTurn.Text="왼쪽으로 돌리기" leftTurn.Size=UDim2.new(0.5,-2,1,0) leftTurn.TextWrapped=true leftTurn.TextScaled=true leftTurn.Selectable=true leftTurn.Parent=rotationRow
local rightTurn=Instance.new("TextButton") rightTurn.Text="오른쪽으로 돌리기" rightTurn.Position=UDim2.new(0.5,2,0,0) rightTurn.Size=UDim2.new(0.5,-2,1,0) rightTurn.TextWrapped=true rightTurn.TextScaled=true rightTurn.Selectable=true rightTurn.Parent=rotationRow
local preview = Instance.new("ViewportFrame") preview.LayoutOrder=2
local function resizePreview()''')
cup=once(cup,'math.max(1, math.min(230, panel.AbsoluteSize.Y - 16))','math.max(1, math.min(230, panel.AbsoluteSize.Y - 64))')
cup=once(cup,'place(preview)\nlocal world', 'preview.Parent=inspection\nlocal world')
cup=once(cup,'preview.CurrentCamera = camera\nlocal prompt', '''preview.CurrentCamera = camera
local function rotateModel(dx,dy)
    local pivot=model:GetPivot()
    local rotation=CFrame.fromAxisAngle(camera.CFrame.UpVector,math.rad(dx))*CFrame.fromAxisAngle(camera.CFrame.RightVector,math.rad(dy))
    model:PivotTo(CFrame.new(pivot.Position)*rotation*(pivot-pivot.Position))
end
leftTurn.Activated:Connect(function() rotateModel(-20,0) end)
rightTurn.Activated:Connect(function() rotateModel(20,0) end)
local function revealInspection(origin)
    local revision=inputRevision
    task.defer(function()
        task.wait()
        if handedOff or Sync.isModalOpen() or not inspection.Parent or not panel.Parent or inputRevision~=revision then return end
        local focused=origin and GuiService.SelectedObject==origin
        local top=inspection.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
        local maximum=math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)
        panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(top,0,maximum))
        if focused then
            task.defer(function()
                task.wait()
                if handedOff or Sync.isModalOpen() or inputRevision~=revision or not leftTurn.Parent then return end
                if GuiService.SelectedObject==origin or GuiService.SelectedObject==nil then GuiService.SelectedObject=leftTurn end
            end)
        end
    end)
end
local prompt''')
cup=once(cup,'button("금 살펴보기", function() Candidate.open(state, "seam"); refresh() end)\nbutton("물 살펴보기", function() if not Candidate.open(state, "shade") then show(status, "먼저 물을 부어 주세요.") end; refresh() end)', '''local markButton,waterButton
markButton=button("금 살펴보기", function() Candidate.open(state, "seam"); refresh(); revealInspection(markButton) end)
waterButton=button("물 살펴보기", function() if not Candidate.open(state, "shade") then show(status, "먼저 물을 부어 주세요.") else revealInspection(waterButton) end; refresh() end)''')
cup=once(cup,'local function inside(p)','Sync.watchModal(script,function(open) if open then stopDrag() end end)\nlocal function inside(p)')
cup=once(cup,'    local inset = GuiService:GetGuiInset()\n    return Vector2.new(input.Position.X-inset.X, input.Position.Y-inset.Y)','    -- InputObject.Position and GUI AbsolutePosition share CoreUISafeInsets coordinates.\n    return Vector2.new(input.Position.X,input.Position.Y)')
cup=once(cup,'    if state.open or not inside(p) then return end','    if Sync.isModalOpen() or not inside(p) then return end')
cup=once(cup,'    if input.UserInputState == Enum.UserInputState.Cancel or state.open then stopDrag(); return end','    if input.UserInputState == Enum.UserInputState.Cancel or Sync.isModalOpen() then stopDrag(); return end')
cup=once(cup,'    local pivot = model:GetPivot()\n    local rotation = CFrame.fromAxisAngle(camera.CFrame.UpVector, math.rad(dx * 0.5)) * CFrame.fromAxisAngle(camera.CFrame.RightVector, math.rad(dy * 0.5))\n    model:PivotTo(CFrame.new(pivot.Position) * rotation * (pivot - pivot.Position))','    rotateModel(dx * 0.5,dy * 0.5)')
files['Cup.client.luau']=cup
bootstrap=read('review/sprint6-sync-product/Bootstrap.luau')
files['Bootstrap.luau']=bootstrap
for source,target in [('sync-product-review.project.json','modal-product-review.project.json'),('sync-product-recovery-review.project.json','modal-product-recovery-review.project.json')]:
    data=json.loads(read(source)); node=data['tree']['ServerStorage']['Sprint6Candidate']
    node['ProductionBootstrap']['$path']='review/sprint6-modal-product/Bootstrap.luau'
    for name in ('Cup','Followup'): node['ProductAssets'][name]={'$path':'review/sprint6-modal-product/'+name+'.client.luau'}
    node['ProductAssets']['SyncBroker']={'$path':'review/sprint6-modal-product/SyncBroker.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
OUT.mkdir(parents=True,exist_ok=True)
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Modal inspection candidate matches fixed synchronized source')
