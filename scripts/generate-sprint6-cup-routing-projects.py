#!/usr/bin/env python3
"""Isolated disabled routing review on top of the pinned cup server project."""
import argparse
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for source,target in [('cup-product-review.project.json','cup-routing-product-review.project.json'),
                      ('cup-product-recovery-review.project.json','cup-routing-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text())
    node=data['tree']['ServerStorage']['Sprint6Candidate']
    node['ProductionBootstrap']['$path']='review/sprint6-cup-product/Bootstrap.luau'
    for name,path in {'CupCandidate':'review/sprint6-cup-3d/Candidate.luau',
                      'CupLayout':'review/sprint6-cup/CupLayout.luau',
                      'CupModel':'review/sprint6-cup-product/CupModel.luau'}.items():
        node['Assets'][name]={'$path':path}
    for name in ('Cup','Lantern','Legacy','Launcher'):
        node['ProductAssets'][name]={'$path':'review/sprint6-cup-product/'+name+'.client.luau'}
    result=json.dumps(data,ensure_ascii=False,indent=2)+'\n'; path=ROOT/target
    if args.check:
        if not path.exists() or path.read_text()!=result: raise SystemExit('cup routing project stale: '+target)
    else:path.write_text(result)
if args.check: print('Cup routing projects match private disabled candidate')
