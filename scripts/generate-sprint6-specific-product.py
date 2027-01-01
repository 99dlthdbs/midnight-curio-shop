#!/usr/bin/env python3
"""Derive a facts-specific summary candidate from the fixed modal product."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-specific-product'
def read(p): return (ROOT/p).read_text()
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
files={}
follow=read('review/sprint6-modal-product/Followup.client.luau')
follow=once(follow,'local request=fixed("후속 부탁 확인 전") local result=fixed("현재 거래를 확인해 주세요.")', '''local request=fixed("후속 부탁 확인 전")
local resultViewport=Instance.new("ScrollingFrame") resultViewport.Name="FollowupResultViewport" resultViewport.BackgroundColor3=Color3.fromRGB(43,34,36) resultViewport.AutomaticCanvasSize=Enum.AutomaticSize.Y resultViewport.CanvasSize=UDim2.new() resultViewport.ScrollBarThickness=6 resultViewport.Active=true resultViewport.Selectable=true resultViewport.Parent=root
local result=Instance.new("TextLabel") result.Name="FollowupResultText" result.Size=UDim2.new(1,-10,0,0) result.AutomaticSize=Enum.AutomaticSize.Y result.Text="현재 거래를 확인해 주세요." result.TextWrapped=true result.TextScaled=false result.TextSize=16 result.Font=Enum.Font.Gotham result.TextYAlignment=Enum.TextYAlignment.Top result.BackgroundTransparency=1 result.TextColor3=Color3.fromRGB(255,245,222) result.Parent=resultViewport''')
follow=once(follow,' result.Position=UDim2.new(0,margin,1,-56) result.Size=UDim2.new(0,width,0,56)',' resultViewport.Position=UDim2.new(0,margin,1,-56) resultViewport.Size=UDim2.new(0,width,0,56)')
follow=once(follow,' else result.Text="후속 부탁 시작을 선택해 주세요." end',' else result.Text="후속 기록을 확인할 수 없어요. 시작을 선택할 수 있어요." end')
files['Followup.client.luau']=follow
for name,source in [('Cup','review/sprint6-modal-product/Cup.client.luau'),('Lantern','review/sprint6-sync-product/Lantern.client.luau')]:
    s=read(source)
    s=once(s,'followupStatus = label("후속 부탁: 시작 전", 58)','followupStatus = label("후속 부탁: 기록 확인 전", 58)\nfollowupStatus.TextScaled=false followupStatus.TextSize=16 followupStatus.AutomaticSize=Enum.AutomaticSize.Y')
    files[name+'.client.luau']=s
for name in ('Phone','Compass'):
    s=read('review/sprint6-sync-product/'+name+'.client.luau')
    s=once(s,'local followupStatus=label("후속 부탁: 시작 전",58)','local followupStatus=label("후속 부탁: 기록 확인 전",58)')
    files[name+'.client.luau']=s
legacy=read('review/sprint6-sync-product/Legacy.client.luau')
legacy=once(legacy,'if synchronized and state then statusMessage=figma.syncPresentation.text(state) end','if state and (synchronized or (action=="get" and state.curioFollowup~=nil)) then statusMessage=figma.syncPresentation.text(state) end')
legacy=once(legacy,'scrollHint.ScrollBarThickness = 4','scrollHint.ScrollBarThickness = 4\nscrollHint.Active, scrollHint.Selectable = true, true')
files['Legacy.client.luau']=legacy
for source,target in [('modal-product-review.project.json','specific-product-review.project.json'),('modal-product-recovery-review.project.json','specific-product-recovery-review.project.json')]:
    data=json.loads(read(source));node=data['tree']['ServerStorage']['Sprint6Candidate']
    for name in ('Cup','Lantern','Phone','Compass','Legacy','Followup'): node['ProductAssets'][name]={'$path':'review/sprint6-specific-product/'+name+'.client.luau'}
    node['ProductAssets']['SyncPresentation']={'$path':'review/sprint6-specific-product/SyncPresentation.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Specific summary candidate matches fixed modal product')
