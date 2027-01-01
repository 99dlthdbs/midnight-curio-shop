#!/usr/bin/env python3
"""Build an isolated six-item candidate from the closed phone product."""
import argparse, json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-six-product'
def read(p): return (ROOT/p).read_text()
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
launcher=read('review/sprint6-phone-product/Launcher.client.luau')
launcher=once(launcher,'item == "deskPhone" and "Phone" or', 'item == "deskPhone" and "Phone" or item == "compass" and "Compass" or')
launcher=once(launcher,'Phone="Sprint6PhoneTemplate",Legacy=', 'Phone="Sprint6PhoneTemplate",Compass="Sprint6CompassTemplate",Legacy=')
bootstrap=read('review/sprint6-phone-product/Bootstrap.luau')
bootstrap=once(bootstrap,'"Sprint6PhoneTemplate", "Sprint6LanternTemplate"', '"Sprint6PhoneTemplate", "Sprint6CompassTemplate", "Sprint6LanternTemplate"')
bootstrap=once(bootstrap,'"PriceView", "Cup", "Phone"}', '"PriceView", "Cup", "Phone", "Compass"}')
bootstrap=once(bootstrap,'    install(templates.Phone, "Sprint6PhoneTemplate", ReplicatedStorage)', '    install(templates.Phone, "Sprint6PhoneTemplate", ReplicatedStorage)\n    install(templates.Compass, "Sprint6CompassTemplate", ReplicatedStorage)')
legacy=read('review/sprint6-phone-product/Legacy.client.luau')
legacy=once(legacy,'result.state.itemId=="deskPhone")', 'result.state.itemId=="deskPhone" or result.state.itemId=="compass")')
legacy=once(legacy,'entry.item == "deskPhone") then table.insert(entries, entry)', 'entry.item == "deskPhone" or entry.item == "compass") then table.insert(entries, entry)')
legacy=once(legacy,'entry.item == "deskPhone" and "탁상전화"', 'entry.item == "compass" and "나침반" or entry.item == "deskPhone" and "탁상전화"')
legacy=once(legacy,'entry.itemId == "deskPhone" and "탁상전화"', 'entry.itemId == "compass" and "나침반" or entry.itemId == "deskPhone" and "탁상전화"')
legacy=once(legacy,'proposal.item=="deskPhone" and "탁상전화"', 'proposal.item=="compass" and "나침반" or proposal.item=="deskPhone" and "탁상전화"')
legacy=once(legacy,'record.item=="deskPhone" and "탁상전화 · "', 'record.item=="compass" and "나침반 · " or record.item=="deskPhone" and "탁상전화 · "')
lantern=once(read('review/sprint6-phone-product/Lantern.client.luau'),'item=="deskPhone" and "탁상전화"','item=="compass" and "나침반" or item=="deskPhone" and "탁상전화"')
cup=once(read('review/sprint6-phone-product/Cup.client.luau'),'deskPhone="탁상전화"}', 'deskPhone="탁상전화",compass="나침반"}')
cup=once(cup,'preview.Size = UDim2.new(1, 0, 0, 230)', '''local function resizePreview()
    preview.Size = UDim2.new(1, 0, 0, math.max(1, math.min(230, panel.AbsoluteSize.Y - 16)))
end
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizePreview)
resizePreview()''')
phone=once(read('review/sprint6-phone-product/Phone.client.luau'),'deskPhone="탁상전화"}', 'deskPhone="탁상전화",compass="나침반"}')
phone=once(phone,'    x.BackgroundTransparency=1 x.TextColor3=Color3.fromRGB(255,245,222)', '    x.TextScaled=false x.TextSize=18 x.AutomaticSize=Enum.AutomaticSize.Y\n    x.BackgroundTransparency=1 x.TextColor3=Color3.fromRGB(255,245,222)')
compass=phone
compass=once(compass,'gui.Name = "PhoneProductReview"','gui.Name = "CompassProductReview"')
compass=once(compass,'label("기획 미승인 검토 · 탁상전화",42)','label("기획 미승인 검토 · 나침반",42)')
compass=once(compass,'label("손님: 벨 그림 표시가 전원 없이도 켜지는지 궁금해요. 남겨진 말을 찾고 싶어요.",72)','label("손님: 동생과 산책할 길을 정하려는데 기억하는 방향이 달라요. 두 방향을 비교해 주세요.",72)')
compass=once(compass,'local observation=label("전원이 연결된 상태: 벨 그림 표시가 켜졌다 꺼져요.",64)','local observation=label("덮개와 바늘을 각각 살펴보세요.",64)')
compass=once(compass,'if trade.itemId~="deskPhone" then','if trade.itemId~="compass" then')
start='    observation.Text=trade.phoneDisconnected and '
end='    if refreshPending then refreshPending() end'
a=compass.index(start); b=compass.index(end,a)
compass=compass[:a]+'''    observation.Text=(trade.compassLid and "덮개: ↑ 위쪽" or "덮개 미확인").." · "..(trade.compassNeedle and "바늘: ← 왼쪽" or "바늘 미확인")
    choiceLabel.Text=trade.compassChoice=="tell" and "두 방향을 말했어요." or trade.compassChoice=="together" and "동생과 함께 다시 보자고 말했어요." or "선택 전"
'''+compass[b:]
a=compass.index('button("전원선을 뽑아 보기"'); b=compass.index('button("흥정 시작"',a)
compass=compass[:a]+'''button("덮개 열기",function() invoke("compassOpen") end)
button("덮개 방향 확인",function() invoke("compassInspect","lid") end)
button("바늘 방향 확인",function() invoke("compassInspect","needle") end)
button("두 방향이 달라요",function() invoke("answer",{clue="mark",answer="different"}) end)
button("두 방향이 같아요",function() invoke("answer",{clue="mark",answer="same"}) end)
button("두 방향을 말해요",function() if invoke("compassChoice","tell") then reveal(choiceLabel,choiceLabel.Text) end end)
button("함께 다시 보자고 해요",function() if invoke("compassChoice","together") then reveal(choiceLabel,choiceLabel.Text) end end)
button("비교 결과 공개 / 취소",function() invoke("disclose","mark") end)
'''+compass[b:]
files={'Launcher.client.luau':launcher,'Bootstrap.luau':bootstrap,'Legacy.client.luau':legacy,'Lantern.client.luau':lantern,'Cup.client.luau':cup,'Phone.client.luau':phone,'Compass.client.luau':compass}
for source,target in [('phone-product-review.project.json','six-product-review.project.json'),('phone-product-recovery-review.project.json','six-product-recovery-review.project.json')]:
    data=json.loads(read(source)); node=data['tree']['ServerStorage']['Sprint6Candidate']
    for name,value in node['Modules'].items():
        if isinstance(value,dict) and '$path' in value: value['$path']='review/sprint6-compass-server/generated/'+name+'.luau'
    for name in ('PriceSession','PriceRulesFactory'): node[name]['$path']='review/sprint6-compass-server/generated/'+name+'.luau'
    for mode in ('Active','Recovery'): node['Production'+mode]['$path']='review/sprint6-compass-server/generated/Versioned'+mode+'.server.luau'
    node['ProductionBootstrap']['$path']='review/sprint6-six-product/Bootstrap.luau'
    for name in ('Cup','Lantern','Legacy','Launcher','Phone','Compass'): node['ProductAssets'][name]={'$path':'review/sprint6-six-product/'+name+'.client.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser(); p.add_argument('--check',action='store_true'); args=p.parse_args()
OUT.mkdir(parents=True,exist_ok=True)
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Six-item product matches its closed source candidate')
