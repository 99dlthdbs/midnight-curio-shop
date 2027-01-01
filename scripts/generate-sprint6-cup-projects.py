#!/usr/bin/env python3
"""Private disabled server-only review projects; never publish these projects."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
parser=argparse.ArgumentParser(); parser.add_argument('--check',action='store_true'); args=parser.parse_args()
for source, target in [('price-product-review.project.json','cup-product-review.project.json'),
                       ('price-product-recovery-review.project.json','cup-product-recovery-review.project.json')]:
    data=json.loads((ROOT/source).read_text())
    candidate=data['tree']['ServerStorage']['Sprint6Candidate']
    for name in candidate['Modules']:
        if name != '$className': candidate['Modules'][name]['$path']='review/sprint6-cup-server/generated/'+name+'.luau'
    for name in ('PriceRulesFactory','PriceSession'):
        candidate[name]['$path']='review/sprint6-cup-server/generated/'+name+'.luau'
    for mode in ('Active','Recovery'):
        candidate['Production'+mode]['$path']='review/sprint6-cup-server/generated/Versioned'+mode+'.server.luau'
    # Keep ProductionPolicy, PriceRegistry, Bootstrap, and default gate intact.
    result=json.dumps(data,ensure_ascii=False,indent=2)+'\n'
    path=ROOT/target
    if args.check:
        if not path.exists() or path.read_text()!=result: raise SystemExit('cup server review project stale: '+target)
    else: path.write_text(result)
if args.check: print('Cup server review projects match disabled product sources')
