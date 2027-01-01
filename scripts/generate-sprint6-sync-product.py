#!/usr/bin/env python3
"""Produce a separate synchronized client candidate from fixed v19 sources."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-sync-product'
def read(p): return (ROOT/p).read_text()
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
def connect(s):
    for anchor in ('local remote = ReplicatedStorage:WaitForChild("CurioAction")','local remote=ReplicatedStorage:WaitForChild("CurioAction")'):
        if anchor in s:
            return once(s,anchor,'local Sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))\nlocal Presentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))\nlocal remote = Sync.client(script)')
    raise ValueError('remote anchor missing')
def result_call(s,anchor):
    return once(s,anchor,'local ok, result\n    if synchronized then ok, result = true, synchronized else '+anchor.removeprefix('local ')+' end')
files={}
for name in ('Cup','Lantern'):
    s=connect(read('review/sprint6-six-product/'+name+'.client.luau'))
    s=once(s,'local function invoke(action, value)','local function invoke(action, value, synchronized)')
    s=result_call(s,'local ok, result = pcall(function() return remote:InvokeServer(action, value, trade and trade.version or nil) end)')
    s=once(s,'local status, gui, refresh, refreshPending, requestExhibition' if name=='Cup' else 'local status, actionStatus, markDisclosure, shadeDisclosure',('local status, gui, refresh, refreshPending, requestExhibition, followupStatus' if name=='Cup' else 'local status, actionStatus, markDisclosure, shadeDisclosure, followupStatus'))
    s=once(s,'    trade, pendingRecords, locked = result.state, type(result.pending)=="table" and result.pending or {}, false' if name=='Cup' else '    trade = result.state',('    trade, pendingRecords, locked = result.state, type(result.pending)=="table" and result.pending or {}, false\n    if followupStatus then followupStatus.Text=Presentation.text(trade) end' if name=='Cup' else '    trade = result.state\n    if followupStatus then followupStatus.Text=Presentation.text(trade) end'))
    target='status = label("진행을 확인하고 있어요.", 58)' if name=='Cup' else 'status = label("종이 등에서 살펴볼 곳을 골라 주세요.", 56)'
    s=once(s,target,target+'\nfollowupStatus = label("후속 부탁: 시작 전", 58)')
    if name=='Cup':
        s=once(s,'label("잔을 돌리고 보이는 금과 물 표식을 선택해 보세요.", 44)', 'label("기본 감정: 잔을 돌려 금과 물 표식을 살펴보세요. 후속 부탁의 물 상태는 위에 따로 표시돼요.", 66)')
    anchor='refresh()\ninvoke("get")'
    watch='''Sync.watch(script,function(kind,snapshot)
    if handedOff then return end
    if kind=="unknown" then locked=true confirmedCurrent=nil confirmedPending={} status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." if refresh then refresh() end return end
    if snapshot and type(snapshot.state)=="table" and not pending and (locked or not trade or snapshot.state.version>trade.version) then invoke("get",nil,snapshot) end
end)
'''
    s=once(s,anchor,watch+anchor)
    files[name+'.client.luau']=s
for name in ('Phone','Compass'):
    s=connect(read('review/sprint6-six-product/'+name+'.client.luau'))
    s=once(s,'local function invoke(action,value,initial)','local function invoke(action,value,initial,synchronized)')
    s=result_call(s,'local ok,result=pcall(function() return remote:InvokeServer(action,value,trade and trade.version or nil) end)')
    s=once(s,'local choiceLabel=label("선택 전",92)','local choiceLabel=label("선택 전",92)\nlocal followupStatus=label("후속 부탁: 시작 전",58)')
    s=once(s,'    trade=result.state records=type(result.pending)=="table" and result.pending or {}','    trade=result.state records=type(result.pending)=="table" and result.pending or {}\n    followupStatus.Text=Presentation.text(trade)')
    if name=='Phone':
        s=once(s,'    if trade.phoneChoice=="record" then','    observation.Text="기본 관찰 · "..observation.Text\n    if trade.phoneChoice=="record" then')
    watch='''Sync.watch(script,function(kind,snapshot)
    if gone then return end
    if kind=="unknown" then locked=true prices=nil pendingPrices={} status.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." return end
    if snapshot and type(snapshot.state)=="table" and not busy and (locked or not trade or snapshot.state.version>trade.version) then invoke("get",nil,true,snapshot) end
end)
'''
    s=once(s,'invoke("get",nil,true)\n',watch+'invoke("get",nil,true)\n')
    files[name+'.client.luau']=s
s=read('review/sprint6-six-product/Legacy.client.luau')
s=once(s,'local remote = ReplicatedStorage:WaitForChild("CurioAction")','local remote')
s=once(s,'local figma = {layout = require(ReplicatedStorage:WaitForChild("CurioFigmaLayout")), mode = false}', '''local figma = {layout = require(ReplicatedStorage:WaitForChild("CurioFigmaLayout")), mode = false}
figma.sync = require(script.Parent:WaitForChild("Sprint6SyncBroker"))
figma.syncPresentation = require(script.Parent:WaitForChild("Sprint6SyncPresentation"))
remote = figma.sync.client(script)''')
s=once(s,'invoke = function(action, value)','invoke = function(action, value, synchronized)')
s=once(s,'\tif dismissHelp then dismissHelp() end\n\tif action == "get" or action == "decline" or action == "next" then customerStory = nil end', '\tif not synchronized and dismissHelp then dismissHelp() end\n\tif not synchronized and (action == "get" or action == "decline" or action == "next") then customerStory = nil end')
s=once(s,'\tif storySuffix then\n\t\tif string.sub(speech.Text, -#storySuffix) == storySuffix then','\tif storySuffix and not synchronized then\n\t\tif string.sub(speech.Text, -#storySuffix) == storySuffix then')
s=once(s,'\tif not feedbackIsReaction or action == "get" or action == "next" then clearFeedback() end','\tif not synchronized and (not feedbackIsReaction or action == "get" or action == "next") then clearFeedback() end')
s=once(s,'\t\tor type(previousVersion) ~= "number" or type(state.version) ~= "number" or state.version ~= previousVersion + 1) then', '\t\tor type(previousVersion) ~= "number" or type(state.version) ~= "number"\n        or (not synchronized and state.version ~= previousVersion + 1)\n        or (synchronized and (state.version < previousVersion or type(result.storyToken) ~= "string" or result.storyToken ~= customerStory.token))) then')
s=once(s,'\tlocal success, result = pcall(function() return remote:InvokeServer(action, value, state and state.version) end)','\tlocal success, result\n    if synchronized then success,result=true,synchronized else success,result=pcall(function() return remote:InvokeServer(action,value,state and state.version) end) end')
s=once(s,'\tif state then render() end\n\tif figma.updatePending then','\tif synchronized and state then statusMessage=figma.syncPresentation.text(state) end\n\tif state then render() end\n\tif figma.updatePending then')
s=once(s,'\tif stage.Visible then\n\t\tif initialRequest and initialScrollRevision', '\tif stage.Visible and not synchronized then\n\t\tif initialRequest and initialScrollRevision')
watch='''figma.sync.watch(script,function(kind,snapshot)
    if kind=="unknown" then
        startRecovery(scrollRevision,viewEpoch) recoveryDetail="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." setInteractive() return
    end
    if snapshot and type(snapshot.state)=="table" and not pending and not waitingExpired and (recovering or not state or snapshot.state.version>state.version) then invoke("get",nil,snapshot) end
end)
'''
s=once(s,'invoke("get")\n',watch+'invoke("get")\n')
files['Legacy.client.luau']=s
s=connect(read('review/sprint6-six-product/Launcher.client.luau'))
files['Launcher.client.luau']=s
s=connect(read('review/sprint6-followup-product/Followup.client.luau'))
s=once(s,'local function refresh()','local function refresh(synchronized)')
s=once(s,' local ok,r=pcall(function() return remote:InvokeServer("get") end) busy=false',' local ok,r\n if synchronized then ok,r=true,synchronized else ok,r=pcall(function() return remote:InvokeServer("get") end) end busy=false')
s=once(s,' elseif state.curioFollowup then result.Text=summary(state.curioFollowup)',' elseif state.curioFollowup then result.Text=Presentation.text(state)')
s=once(s,'button("현재 상태 다시 확인",refresh)','button("현재 상태 다시 확인",function() refresh() end)')
s=once(s,'button("닫기 · 원 화면에서 상태 확인",function() root.Visible=false end)','''Sync.watch(script,function(kind,snapshot)
 if kind=="unknown" then locked=true result.Text="결과를 확인하지 못했어요. 현재 상태를 다시 확인해 주세요." return end
 if snapshot and type(snapshot.state)=="table" and not busy and (locked or not state or snapshot.state.version>state.version) then refresh(snapshot) end
end)
button("후속 부탁 닫기",function() root.Visible=false end)''')
files['Followup.client.luau']=s
bootstrap=read('review/sprint6-followup-product/Bootstrap.luau')
bootstrap=once(bootstrap,'"Sprint6PriceView", "Sprint6Followup"}', '"Sprint6PriceView", "Sprint6Followup", "Sprint6SyncState", "Sprint6SyncBroker", "Sprint6SyncPresentation"}')
bootstrap=once(bootstrap,'"Phone", "Compass", "Followup"}', '"Phone", "Compass", "Followup", "SyncState", "SyncBroker", "SyncPresentation"}')
bootstrap=once(bootstrap,'    install(templates.Launcher, "ThreeDayLauncher", starterScripts)','    install(templates.SyncState, "Sprint6SyncState", starterScripts)\n    install(templates.SyncBroker, "Sprint6SyncBroker", starterScripts)\n    install(templates.SyncPresentation, "Sprint6SyncPresentation", starterScripts)\n    install(templates.Launcher, "ThreeDayLauncher", starterScripts)')
files['Bootstrap.luau']=bootstrap
for source,target in [('followup-product-review.project.json','sync-product-review.project.json'),('followup-product-recovery-review.project.json','sync-product-recovery-review.project.json')]:
    data=json.loads(read(source)); node=data['tree']['ServerStorage']['Sprint6Candidate']
    node['ProductionBootstrap']['$path']='review/sprint6-sync-product/Bootstrap.luau'
    for name in ('Cup','Lantern','Legacy','Launcher','Phone','Compass','Followup'): node['ProductAssets'][name]={'$path':'review/sprint6-sync-product/'+name+'.client.luau'}
    for name in ('SyncState','SyncBroker','SyncPresentation'): node['ProductAssets'][name]={'$path':'review/sprint6-sync-product/'+name+'.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Synchronized candidate matches fixed v19 sources')
