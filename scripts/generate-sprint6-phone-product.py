#!/usr/bin/env python3
"""Private, disabled five-item product wiring from the fixed cup candidate."""
import argparse
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-phone-product'
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
def read(path): return (ROOT/path).read_text()
launcher=read('review/sprint6-cup-product/Launcher.client.luau')
launcher=once(launcher,'item == "teaCup" and "Cup" or', 'item == "teaCup" and "Cup" or item == "deskPhone" and "Phone" or')
launcher=once(launcher,'Cup="Sprint6CupTemplate",Legacy=', 'Cup="Sprint6CupTemplate",Phone="Sprint6PhoneTemplate",Legacy=')
legacy=read('review/sprint6-cup-product/Legacy.client.luau')
legacy=once(legacy,'result.state.itemId=="teaCup")', 'result.state.itemId=="teaCup" or result.state.itemId=="deskPhone")')
legacy=once(legacy,'entry.item == "teaCup") then table.insert(entries, entry)', 'entry.item == "teaCup" or entry.item == "deskPhone") then table.insert(entries, entry)')
legacy=once(legacy,'entry.item == "teaCup" and "찻잔" or entry.item == "paperLantern"', 'entry.item == "deskPhone" and "탁상전화" or entry.item == "teaCup" and "찻잔" or entry.item == "paperLantern"')
legacy=once(legacy,'entry.itemId == "teaCup" and "찻잔"', 'entry.itemId == "deskPhone" and "탁상전화" or entry.itemId == "teaCup" and "찻잔"')
legacy=once(legacy,'proposal.item=="teaCup" and "찻잔"', 'proposal.item=="deskPhone" and "탁상전화" or proposal.item=="teaCup" and "찻잔"')
legacy=once(legacy,'record.item=="teaCup" and "찻잔 · "', 'record.item=="deskPhone" and "탁상전화 · " or record.item=="teaCup" and "찻잔 · "')
# Carry the independently verified result notice into the five-item route.
cup=read('review/sprint6-cup-notice-focus/Cup.client.luau')
cup=once(cup,'paperLantern="종이 등",teaCup="찻잔"}', 'paperLantern="종이 등",teaCup="찻잔",deskPhone="탁상전화"}')
lantern=read('review/sprint6-cup-product/Lantern.client.luau')
lantern=once(lantern,'item=="teaCup" and "찻잔"', 'item=="deskPhone" and "탁상전화" or item=="teaCup" and "찻잔"')
bootstrap=read('review/sprint6-cup-inventory/Bootstrap.luau')
bootstrap=once(bootstrap,'"Sprint6CupTemplate", "Sprint6LanternTemplate"', '"Sprint6CupTemplate", "Sprint6PhoneTemplate", "Sprint6LanternTemplate"')
bootstrap=once(bootstrap,'"CupPendingSelection", "PreviewDrag", "ThreeDayLauncher"', '"CupPendingSelection", "PhoneLayout", "PreviewDrag", "ThreeDayLauncher"')
bootstrap=once(bootstrap,'"CupModel", "CupPendingSelection"}', '"CupModel", "CupPendingSelection", "PhoneLayout"}')
bootstrap=once(bootstrap,'"PriceView", "Cup"}', '"PriceView", "Cup", "Phone"}')
bootstrap=once(bootstrap,'    install(templates.Cup, "Sprint6CupTemplate", ReplicatedStorage)', '    install(templates.Cup, "Sprint6CupTemplate", ReplicatedStorage)\n    install(templates.Phone, "Sprint6PhoneTemplate", ReplicatedStorage)')
bootstrap=once(bootstrap,'    install(templates.CupLayout, "CupLayout", starterScripts)', '    install(templates.CupLayout, "CupLayout", starterScripts)\n    install(templates.PhoneLayout, "PhoneLayout", starterScripts)')
files={'Launcher.client.luau':launcher,'Legacy.client.luau':legacy,'Cup.client.luau':cup,'Lantern.client.luau':lantern,'Bootstrap.luau':bootstrap}
for source,target in [('cup-compact-product-review.project.json','phone-product-review.project.json'),('cup-compact-product-recovery-review.project.json','phone-product-recovery-review.project.json')]:
    data=json.loads(read(source));node=data['tree']['ServerStorage']['Sprint6Candidate']
    for name,value in node['Modules'].items():
        if isinstance(value,dict) and '$path' in value:
            value['$path']='review/sprint6-phone-server/generated/'+name+'.luau'
    for name in ('PriceSession','PriceRulesFactory'):
        node[name]['$path']='review/sprint6-phone-server/generated/'+name+'.luau'
    for mode in ('Active','Recovery'):
        node['Production'+mode]['$path']='review/sprint6-phone-server/generated/Versioned'+mode+'.server.luau'
    node['ProductionBootstrap']['$path']='review/sprint6-phone-product/Bootstrap.luau'
    node['Assets']['PhoneLayout']={'$path':'review/sprint6-phone/PhoneLayout.luau'}
    for name in ('Cup','Lantern','Legacy','Launcher','Phone'):
        node['ProductAssets'][name]={'$path':'review/sprint6-phone-product/'+name+'.client.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Phone product projects match the fixed candidate')
