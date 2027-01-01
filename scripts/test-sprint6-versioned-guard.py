#!/usr/bin/env python3
"""Inspect the protected place and exercise its actual serialized server."""
import argparse
import importlib.util
import re
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
HEADER='local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'
parser=argparse.ArgumentParser()
parser.add_argument('place',type=Path)
parser.add_argument('--base',type=int,choices=(350,400),default=350)
parser.add_argument('--server',choices=('active','recovery'),default='active')
args=parser.parse_args()
needed={'CurioServer','Sprint6LanternTemplate','Sprint6LegacyTemplate','ThreeDayLauncher','Sprint6PriceView','PriceSession','PriceRulesFactory'}
sources={}
tree=ET.parse(args.place)
for item in tree.iter('Item'):
    kind=item.get('class')
    if kind not in ('Script','LocalScript','ModuleScript'):
        continue
    props=item.find('Properties')
    node=props.find("string[@name='Name']")
    name=node.text if node is not None else ''
    source=next((n.text or '' for n in props if n.get('name')=='Source'),'')
    if 'DataStore' in source or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(', source):
        raise ValueError('Storage API remains in fixture')
    if kind in ('Script','LocalScript') and not source.startswith(HEADER):
        raise ValueError('Missing Studio-only guard: '+name)
    if name in needed:
        if name in sources:
            raise ValueError('Duplicate fixture source: '+name)
        sources[name]=source
if set(sources)!=needed:
    raise ValueError('Missing versioned fixture sources: '+repr(needed-set(sources)))
expected={
 'Sprint6LanternTemplate':('src/server/sprint6/versioned/VersionedLantern.client.luau',HEADER),
 'Sprint6LegacyTemplate':('src/server/sprint6/versioned/VersionedLegacy.client.luau',HEADER),
 'Sprint6PriceView':('src/server/sprint6/versioned/PriceView.luau',''),
 'PriceSession':('src/server/sprint6/versioned/PriceSession.luau',''),
 'PriceRulesFactory':('src/server/sprint6/versioned/PriceRulesFactory.luau',''),
}
for name,(path,prefix) in expected.items():
    if sources[name] != prefix+(ROOT/path).read_text():
        raise ValueError('Fixture source differs from candidate: '+name)
modules=[]
for item in tree.iter('Item'):
    node=item.find("Properties/string[@name='Name']")
    if node is not None and node.text=='Sprint6Modules':
        modules.append(item)
if len(modules)!=1:
    raise ValueError('Expected one Sprint6Modules folder')
actual_modules={}
for item in modules[0].findall('Item'):
    props=item.find('Properties')
    name=props.find("string[@name='Name']").text
    source=next((n.text or '' for n in props if n.get('name')=='Source'),'')
    actual_modules[name]=source
expected_modules={p.stem:p.read_text() for p in (ROOT/'src/server/sprint6/generated').glob('Curio*.luau')}
expected_modules['ReviewEnvelope']=(ROOT/'src/server/sprint6/generated/ReviewEnvelope.luau').read_text()
if actual_modules!=expected_modules:
    raise ValueError('Serialized product modules differ from candidate')
server=sources['CurioServer']
spec=importlib.util.spec_from_file_location('versioned_guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
builder=importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
if sources['ThreeDayLauncher']!=builder.launcher_source((ROOT/'src/server/sprint6/product/Launcher.client.luau').read_text()):
    raise ValueError('Serialized launcher differs from guarded candidate')
source_path=ROOT/('src/server/sprint6/versioned/VersionedActive.server.luau' if args.server=='active' else 'src/server/sprint6/versioned/VersionedRecovery.server.luau')
if server!=builder.server_source(source_path.read_text(),args.base):
    raise ValueError('Serialized server differs from transformed candidate')
if server.count('remote.OnServerInvoke = function(')!=1 or 'local runConfirmedAction = remote.OnServerInvoke' in server:
    raise ValueError('Callback must be registered once without reading its property')
if f'fixture={{base={args.base},' not in server or 'local function runConfirmedAction(' not in server:
    raise ValueError('Synthetic price or local handler missing')
with tempfile.TemporaryDirectory(prefix='sprint6-versioned-check-') as directory:
    path=Path(directory)/'server.luau'
    path.write_text(server)
    subprocess.run(['lune','run','tests/CurioSprint6VersionedGuard.test.luau',str(path),str(args.base)],cwd=ROOT,check=True)
    subprocess.run(['lune','run','tests/CurioSprint6PriceDisplay.test.luau'],cwd=ROOT,check=True)
    subprocess.run(['lune','run','tests/CurioSprint6EntryControls.test.luau'],cwd=ROOT,check=True)
print('Studio-only price fixture source and serialized server validated')
