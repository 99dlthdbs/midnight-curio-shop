#!/usr/bin/env python3
"""Derive private, fail-closed inventory review projects without changing PR104."""
import argparse
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for source,target in [('cup-routing-product-review.project.json','cup-inventory-product-review.project.json'),
                      ('cup-routing-product-recovery-review.project.json','cup-inventory-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text());node=data['tree']['ServerStorage']['Sprint6Candidate']
    node['ProductionBootstrap']['$path']='review/sprint6-cup-inventory/Bootstrap.luau'
    node['Assets']['CupPendingSelection']={'$path':'review/sprint6-cup-inventory/PendingSelection.luau'}
    node['ProductAssets']['Cup']['$path']='review/sprint6-cup-inventory/Cup.client.luau'
    result=json.dumps(data,ensure_ascii=False,indent=2)+'\n';path=ROOT/target
    if args.check:
        if not path.exists() or path.read_text()!=result:raise SystemExit('cup inventory project stale: '+target)
    else:path.write_text(result)
if args.check:print('Cup inventory projects retain the disabled routing candidate')
