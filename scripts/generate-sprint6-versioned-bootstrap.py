#!/usr/bin/env python3
import argparse,difflib
from pathlib import Path
root=Path(__file__).resolve().parent.parent
s=(root/'src/server/sprint6/ProductionBootstrap.luau').read_text()
def once(a,b):
 global s
 if s.count(a)!=1: raise ValueError('bootstrap anchor '+a)
 s=s.replace(a,b,1)
once('"Candidate", "PreviewDrag", "ThreeDayLauncher"','"Candidate", "PreviewDrag", "ThreeDayLauncher", "Sprint6PriceView"')
once('{"Lantern", "Legacy", "Launcher"}', '{"Lantern", "Legacy", "Launcher", "PriceView"}')
once('    install(templates.Lantern, "Sprint6LanternTemplate", ReplicatedStorage)', '    install(templates.PriceView, "Sprint6PriceView", starterScripts)\n    install(templates.Lantern, "Sprint6LanternTemplate", ReplicatedStorage)')
path=root/'src/server/sprint6/versioned/VersionedBootstrap.luau'
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
if args.check:
 old=path.read_text() if path.exists() else ''
 if old!=s:
  print(''.join(difflib.unified_diff(old.splitlines(True),s.splitlines(True))))
  raise SystemExit('versioned bootstrap stale')
 print('Versioned bootstrap matches product bootstrap')
else:path.write_text(s)
