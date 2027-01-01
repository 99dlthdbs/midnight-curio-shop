#!/usr/bin/env python3
"""Move followup entry into item UI without changing the fixed QA candidate."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-entry-product'
def read(p): return (ROOT/p).read_text()
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
files={}
broker=read('review/sprint6-modal-product/SyncBroker.luau')
broker=once(broker,'local modalWatchers={} local modalOpen=false local modalOwner=nil','local modalWatchers={} local modalOpen=false local modalOwner=nil\nlocal followupOwner,followupOpener')
broker=once(broker,'function Broker.watchModal(owner,fn)', '''function Broker.registerFollowup(owner,fn)
 if followupOwner and followupOwner~=owner then return false end
 followupOwner,followupOpener=owner,fn
 owner.Destroying:Connect(function() if followupOwner==owner then followupOwner,followupOpener=nil,nil end end)
 return true
end
function Broker.openFollowup(origin)
 if modalOpen or not followupOpener then return false end
 return followupOpener(origin)~=false
end
function Broker.watchModal(owner,fn)''')
files['SyncBroker.luau']=broker
follow=read('review/sprint6-specific-product/Followup.client.luau')
follow=once(follow,'local toggle=Instance.new("TextButton") toggle.Text="후속 부탁 검토" toggle.Size=UDim2.fromOffset(130,40) toggle.Position=UDim2.new(1,-138,0,32) toggle.Parent=gui\n','')
follow=once(follow,'local previousFocus\nlocal function usable(target)','local previousFocus,returnFocus\nlocal function usable(target)')
follow=once(follow,'local function closePanel()', '''-- An entry selected by keyboard can be activated before its scroll layout updates.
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
local function closePanel()''')
follow=once(follow,' toggle.Visible=true\n local selected=GuiService.SelectedObject\n if selected and selected:IsDescendantOf(root) then GuiService.SelectedObject=usable(previousFocus) and previousFocus or (gui.Parent and toggle.Parent and toggle or nil) end\n Sync.setModal(false,script) root.Visible=false previousFocus=nil', ''' local selected=GuiService.SelectedObject
 if selected and selected:IsDescendantOf(root) then
  local restore=usable(previousFocus) and previousFocus or (usable(returnFocus) and returnFocus or nil)
  if not restore and previousFocus==returnFocus and scrollableEntry(returnFocus) then restore=returnFocus end
  GuiService.SelectedObject=restore
 end
 Sync.setModal(false,script) root.Visible=false previousFocus=nil returnFocus=nil''')
follow=once(follow,'''toggle.Activated:Connect(function()
 if root.Visible then closePanel() return end
 previousFocus=GuiService.SelectedObject
 root.Visible=true toggle.Visible=false Sync.setModal(true,script)
 GuiService.SelectedObject=close
 refresh()
end)''','''Sync.registerFollowup(script,function(origin)
 if root.Visible then return false end
 previousFocus=GuiService.SelectedObject returnFocus=origin
 root.Visible=true Sync.setModal(true,script)
 GuiService.SelectedObject=close
 refresh()
 return true
end)''')
files['Followup.client.luau']=follow
entry_navigation='''
followupEntry.SelectionGained:Connect(function()
    if not followupEntry.Visible then return end
    local top=followupEntry.AbsolutePosition.Y-panel.AbsolutePosition.Y+panel.CanvasPosition.Y
    local bottom=top+followupEntry.AbsoluteSize.Y local y=panel.CanvasPosition.Y
    if top<y then y=top elseif bottom>y+panel.AbsoluteSize.Y then y=bottom-panel.AbsoluteSize.Y end
    panel.CanvasPosition=Vector2.new(panel.CanvasPosition.X,math.clamp(y,0,math.max(0,panel.AbsoluteCanvasSize.Y-panel.AbsoluteSize.Y)))
end)'''
for name in ('Cup','Lantern'):
    s=read('review/sprint6-specific-product/'+name+'.client.luau')
    old='local status, gui, refresh, refreshPending, requestExhibition, followupStatus' if name=='Cup' else 'local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus'
    s=once(s,old,old+', followupEntry')
    anchor='    if followupStatus then followupStatus.Text=Presentation.text(trade) end' if name=='Cup' else '    locked = false'
    s=once(s,anchor,anchor+'''
    if followupEntry then
        local ready=trade.phase=="inspect" and not locked and not pending
        followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready
    end''')
    s=once(s,'        locked = true\n        status.Text' if name=='Lantern' else '        locked, confirmedCurrent, confirmedPending = true, nil, {}\n        if status then',
        '        locked = true\n        if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end\n        status.Text' if name=='Lantern' else '        locked, confirmedCurrent, confirmedPending = true, nil, {}\n        if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end\n        if status then')
    anchor='followupStatus.TextScaled=false followupStatus.TextSize=16 followupStatus.AutomaticSize=Enum.AutomaticSize.Y'
    s=once(s,anchor,anchor+'''
followupEntry=button("후속 부탁 보기",function()
    if not pending and not locked and trade and trade.phase=="inspect" and not Sync.openFollowup(followupEntry) then status.Text="후속 부탁을 준비하고 있어요." end
end)
followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false''')
    s=once(s,'followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false', 'followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false'+entry_navigation)
    s=once(s,'if kind=="unknown" then locked=true confirmedCurrent=nil confirmedPending={} status.Text=', 'if kind=="unknown" then locked=true confirmedCurrent=nil confirmedPending={} if followupEntry then followupEntry.Active=false followupEntry.Selectable=false end status.Text=')
    if name=='Lantern':
        s=once(s,'local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus, followupEntry', 'local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus, followupEntry, requestInfo, requestLabel, requestButton')
        s=once(s,'    trade = result.state\n', '    trade = result.state\n    requestInfo=result.trial and result.trial.request or nil\n')
        s=once(s,'        locked = true\n        if followupEntry then', '        locked = true\n        if requestButton then requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false end\n        if followupEntry then')
        s=once(s,'if kind=="unknown" then locked=true confirmedCurrent=nil confirmedPending={}', 'if kind=="unknown" then locked=true if requestButton then requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false end confirmedCurrent=nil confirmedPending={}')
        s=once(s,'    if actionStatus then actionStatus.Text = status.Text end\n    if refresh then refresh() end', '''    if actionStatus then actionStatus.Text = status.Text end
    if requestLabel and requestButton then
        local clue=type(requestInfo)=="table" and requestInfo.clue
        local valid=(clue=="mark" or clue=="repair") and type(requestInfo.token)=="string"
        requestLabel.Text=valid and ((clue=="mark" and "손님 부탁: 이음새" or "손님 부탁: 불빛")..(requestInfo.done and " · 확인됨" or " · 확인 전")) or "손님 부탁: 확인 안 됨"
        local ready=valid and requestInfo.done==false and trade.phase=="inspect" and trade.discovered[clue] and not locked
        requestButton.Visible=ready and true or false requestButton.Active=requestButton.Visible requestButton.Selectable=requestButton.Visible
    end
    if refresh then refresh() end''')
        s=once(s,'label("손님: 빛이 고르게 나오는지 살펴봐 줄래요?", 32)', '''label("손님: 종이 등을 함께 살펴봐 주세요.", 32)
requestLabel=label("손님 부탁: 확인 전", 44)
requestButton=button("부탁 재확인",function()
    if requestInfo and requestInfo.done==false then invoke("reconfirmRequest",{clue=requestInfo.clue,token=requestInfo.token}) end
end)
requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false''')
        s=once(s,'answer=clue == "seam" and "dot-diamond-dot" or "3"','answer=clue == "seam" and "overlap" or "even"')
        s=once(s,'answer=clue == "seam" and "dot-dot-diamond" or "1"','answer=clue == "seam" and "apart" or "uneven"')
    files[name+'.client.luau']=s
for name in ('Phone','Compass'):
    s=read('review/sprint6-specific-product/'+name+'.client.luau')
    anchor='local followupStatus=label("후속 부탁: 기록 확인 전",58)'
    s=once(s,anchor,anchor+'''
local followupEntry
followupEntry=button("후속 부탁 보기",function()
    if not busy and not locked and trade and trade.phase=="inspect" and not Sync.openFollowup(followupEntry) then status.Text="후속 부탁을 준비하고 있어요." end
end)
followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false''')
    s=once(s,'followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false', 'followupEntry.Name="FollowupEntry" followupEntry.Visible=false followupEntry.Active=false followupEntry.Selectable=false'+entry_navigation)
    s=once(s,'    locked=false prices,pendingPrices=PriceView.read(result)', '''    locked=false prices,pendingPrices=PriceView.read(result)
    local ready=trade.phase=="inspect" and not locked and not busy
    followupEntry.Visible,followupEntry.Active,followupEntry.Selectable=ready,ready,ready''')
    s=once(s,'        locked=true prices=nil pendingPrices={}', '        locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false')
    s=once(s,'if kind=="unknown" then locked=true prices=nil pendingPrices={} status.Text=', 'if kind=="unknown" then locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false status.Text=')
    s=once(s,'local refreshPending\nlocal function invoke', 'local refreshPending, refreshRequest, requestInfo, requestLabel, requestButton\nlocal function invoke')
    s=once(s,'    trade=result.state records=type(result.pending)=="table" and result.pending or {}', '    trade=result.state records=type(result.pending)=="table" and result.pending or {}\n    requestInfo=result.trial and result.trial.request or nil')
    s=once(s,'    if refreshPending then refreshPending() end', '    if refreshPending then refreshPending() end\n    if refreshRequest then refreshRequest() end')
    item='compass' if name=='Compass' else 'deskPhone'
    clue='mark' if name=='Compass' else 'repair'
    description='두 방향 비교' if name=='Compass' else '분리 후 벨 표시'
    s=once(s,'        locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false', '        locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false\n        if refreshRequest then refreshRequest() end')
    s=once(s,'if kind=="unknown" then locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false status.Text=', 'if kind=="unknown" then locked=true prices=nil pendingPrices={} followupEntry.Active=false followupEntry.Selectable=false if refreshRequest then refreshRequest() end status.Text=')
    s=once(s,'button("현재 상태 확인",function() invoke("get") end)', f'''requestLabel=label("손님 부탁: 확인 전",48)
requestButton=button("부탁 재확인",function()
    if requestInfo and requestInfo.done==false then invoke("reconfirmRequest",{{clue=requestInfo.clue,token=requestInfo.token}}) end
end)
requestButton.Visible=false requestButton.Active=false requestButton.Selectable=false
refreshRequest=function()
    local valid=type(requestInfo)=="table" and requestInfo.clue=="{clue}" and type(requestInfo.token)=="string"
    requestLabel.Text=valid and ("손님 부탁: {description}"..(requestInfo.done and " · 확인됨" or " · 확인 전")) or (requestInfo and "기존 부탁: 관찰 대상 확인 안 됨" or "손님 부탁: 확인 안 됨")
    local ready=valid and requestInfo.done==false and trade and trade.itemId=="{item}" and trade.phase=="inspect" and trade.discovered["{clue}"] and not locked
    requestButton.Visible=ready and true or false requestButton.Active=requestButton.Visible requestButton.Selectable=requestButton.Visible
end
button("현재 상태 확인",function() invoke("get") end)''')
    files[name+'.client.luau']=s
legacy=read('review/sprint6-specific-product/Legacy.client.luau')
legacy=once(legacy,'helpPanelText.ZIndex = 13\nlocal function resizeHelpPanel()', '''helpPanelText.ZIndex = 13
figma.followupEntry = makeButton(helpPanel,"FollowupEntry","후속 부탁 보기",function()
    if state and state.phase=="inspect" and not pending and not recovering and not figma.sync.openFollowup(figma.followupEntry) then statusMessage="후속 부탁을 준비하고 있어요." if updateHeaderNotice then updateHeaderNotice() end end
end)
figma.followupEntry.Visible=false
figma.followupEntry.SelectionGained:Connect(function()
    local target=figma.followupEntry
    local top=target.AbsolutePosition.Y-helpPanel.AbsolutePosition.Y+helpPanel.CanvasPosition.Y
    local bottom=top+target.AbsoluteSize.Y local y=helpPanel.CanvasPosition.Y
    if top<y then y=top elseif bottom>y+helpPanel.AbsoluteSize.Y then y=bottom-helpPanel.AbsoluteSize.Y end
    helpPanel.CanvasPosition=Vector2.new(helpPanel.CanvasPosition.X,math.clamp(y,0,math.max(0,helpPanel.CanvasSize.Y.Offset-helpPanel.AbsoluteSize.Y)))
end)
local function resizeHelpPanel()''')
legacy=once(legacy,'\thelpPanel.CanvasSize = UDim2.fromOffset(0, bottom)', '''    local entry=figma.followupEntry
    local ready=helpReading and state and state.phase=="inspect" and not pending and not recovering
    entry.Visible=ready and true or false entry.Active=entry.Visible entry.Selectable=entry.Visible
    if entry.Visible then
        local rowHeight=math.max(44,math.ceil(TextService:GetTextSize(entry.Text,entry.TextSize,entry.Font,Vector2.new(math.max(1,width-24),10000)).Y)+12)
        entry.AnchorPoint=Vector2.zero entry.Position=UDim2.fromOffset(6,bottom) entry.Size=UDim2.fromOffset(math.max(1,width-12),rowHeight) entry.ZIndex=13
        bottom+=rowHeight+8
    end
\thelpPanel.CanvasSize = UDim2.fromOffset(0, bottom)''')
legacy=once(legacy,'\thelpPanelText.Text = helpText','\tif state.phase=="inspect" then helpText ..= "\\n\\n후속 부탁은 아래에서 열어요." end\n\thelpPanelText.Text = helpText')
legacy=once(legacy,'\tpreview.Active = enabled', '''    if figma.followupEntry then
        local entry=figma.followupEntry
        local ready=enabled and helpReading and state and state.phase=="inspect" and true or false
        local changed=entry.Visible~=ready
        entry.Visible,entry.Active,entry.Selectable=ready,ready,ready
        if changed then resizeHelpPanel() end
    end
\tpreview.Active = enabled''')
assert legacy.count('가격과 손님 이야기')==3
legacy=legacy.replace('가격과 손님 이야기','가격·사연·후속 부탁')
legacy=once(legacy,'"사연과 가격 안내 보기"','"사연·가격·후속 부탁 보기"')
files['Legacy.client.luau']=legacy
for source,target in [('specific-product-review.project.json','entry-product-review.project.json'),('specific-product-recovery-review.project.json','entry-product-recovery-review.project.json')]:
    data=json.loads(read(source));node=data['tree']['ServerStorage']['Sprint6Candidate']
    for name in ('Cup','Lantern','Phone','Compass','Legacy','Followup'): node['ProductAssets'][name]={'$path':'review/sprint6-entry-product/'+name+'.client.luau'}
    node['ProductAssets']['SyncBroker']={'$path':'review/sprint6-entry-product/SyncBroker.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
OUT.mkdir(parents=True,exist_ok=True)
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Item-owned followup entry matches fixed summary candidate')
