#!/usr/bin/env python3
"""Generate private per-price rules from the reviewed rules, never activate them."""
import argparse, difflib
from pathlib import Path
root = Path(__file__).resolve().parent.parent
src = (root/'src/server/sprint6/generated/CurioRules.luau').read_text()
def once(old,new):
 global src
 if src.count(old)!=1: raise SystemExit('missing unique rules anchor '+old)
 src=src.replace(old,new,1)
once('local Rules = {}', 'return function(config)\nlocal Rules = {}')
once('local base, mark, repair = 350, 20, -20', 'local base, mark, repair = config.base, config.mark, config.repair')
once('local prices = { general = 350, collector = 500 }', 'local prices = { general = config.general, collector = config.collector }')
once('return Rules\n', 'return Rules\nend\n')
out=root/'src/server/sprint6/versioned/PriceRulesFactory.luau'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
if args.check:
 old=out.read_text() if out.exists() else ''
 if old!=src:
  print(''.join(difflib.unified_diff(old.splitlines(True),src.splitlines(True))))
  raise SystemExit('price rules factory stale')
 print('Price rules factory matches reviewed rules')
else: out.write_text(src)
