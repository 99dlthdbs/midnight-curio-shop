#!/usr/bin/env python3
"""Derive the private compact-screen candidate without changing PR105."""
import argparse
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for source,target in [('cup-inventory-product-review.project.json','cup-compact-product-review.project.json'),
                      ('cup-inventory-product-recovery-review.project.json','cup-compact-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text())
    data['tree']['ServerStorage']['Sprint6Candidate']['ProductAssets']['Cup']['$path']='review/sprint6-cup-compact/Cup.client.luau'
    result=json.dumps(data,ensure_ascii=False,indent=2)+'\n';path=ROOT/target
    if args.check:
        if not path.exists() or path.read_text()!=result:raise SystemExit('cup compact project stale: '+target)
    else:path.write_text(result)
if args.check:print('Cup compact projects retain private, disabled inventory candidate')
