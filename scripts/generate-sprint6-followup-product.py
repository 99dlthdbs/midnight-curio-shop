#!/usr/bin/env python3
"""Create a closed product candidate without changing the fixed v18 QA copy."""
import argparse,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'review/sprint6-followup-product'
def once(s,a,b):
    if s.count(a)!=1: raise ValueError(f'anchor {a!r}: {s.count(a)}')
    return s.replace(a,b,1)
bootstrap=(ROOT/'review/sprint6-six-product/Bootstrap.luau').read_text()
bootstrap=once(bootstrap,'"ThreeDayLauncher", "Sprint6PriceView"}', '"ThreeDayLauncher", "Sprint6PriceView", "Sprint6Followup"}')
bootstrap=once(bootstrap,'"Cup", "Phone", "Compass"}', '"Cup", "Phone", "Compass", "Followup"}')
bootstrap=once(bootstrap,'    install(templates.Launcher, "ThreeDayLauncher", starterScripts)','    install(templates.Launcher, "ThreeDayLauncher", starterScripts)\n    install(templates.Followup, "Sprint6Followup", starterScripts)')
files={'Bootstrap.luau':bootstrap}
for source,target in [('six-product-review.project.json','followup-product-review.project.json'),('six-product-recovery-review.project.json','followup-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text()); node=data['tree']['ServerStorage']['Sprint6Candidate']
    for name,value in node['Modules'].items():
        if isinstance(value,dict) and '$path' in value: value['$path']='review/sprint6-followup-server/generated/'+name+'.luau'
    for name in ('PriceSession','PriceRulesFactory'): node[name]['$path']='review/sprint6-followup-server/generated/'+name+'.luau'
    for mode in ('Active','Recovery'): node['Production'+mode]['$path']='review/sprint6-followup-server/generated/Versioned'+mode+'.server.luau'
    node['ProductionBootstrap']['$path']='review/sprint6-followup-product/Bootstrap.luau'
    node['ProductAssets']['Followup']={'$path':'review/sprint6-followup-product/Followup.client.luau'}
    files['../../'+target]=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for name,data in files.items():
    path=OUT/name
    if args.check:
        if not path.exists() or path.read_text()!=data: raise SystemExit('stale: '+str(path))
    else: path.write_text(data)
if args.check: print('Followup product projects match v18 source candidate')
