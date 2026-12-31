#!/usr/bin/env python3
"""Generate alternate disabled product projects, preserving default projects."""
import argparse,json,difflib
from pathlib import Path
root=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for source,target in [('default.project.json','price-product-review.project.json'),('instances-recovery.project.json','price-product-recovery-review.project.json')]:
 data=json.loads((root/source).read_text());candidate=data['tree']['ServerStorage']['Sprint6Candidate']
 for mode in ('Active','Recovery'): candidate['Production'+mode]['$path']='src/server/sprint6/versioned/Versioned'+mode+'.server.luau'
 for name in ('PriceSession','PriceRulesFactory','PriceRegistry'):candidate[name]={'$path':'src/server/sprint6/versioned/'+name+'.luau'}
 candidate['ProductionBootstrap']['$path']='src/server/sprint6/versioned/VersionedBootstrap.luau'
 for name in ('Lantern','Legacy'):candidate['ProductAssets'][name]['$path']='src/server/sprint6/versioned/Versioned'+name+'.client.luau'
 candidate['ProductAssets']['PriceView']={'$path':'src/server/sprint6/versioned/PriceView.luau'}
 result=json.dumps(data,ensure_ascii=False,indent=2)+'\n';path=root/target
 if args.check:
  previous=path.read_text() if path.exists() else ''
  if previous!=result:
   print(''.join(difflib.unified_diff(previous.splitlines(True),result.splitlines(True))))
   raise SystemExit('versioned project stale')
 else:path.write_text(result)
if args.check: print('Versioned review projects match base projects')
