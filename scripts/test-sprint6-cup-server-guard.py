#!/usr/bin/env python3
"""Verify and execute the exact serialized synthetic cup server."""
import argparse
import importlib.util
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
parser=argparse.ArgumentParser(); parser.add_argument('place',type=Path); parser.add_argument('--server',choices=('active','recovery'),default='active'); args=parser.parse_args()
spec=importlib.util.spec_from_file_location('price_guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
builder=importlib.util.module_from_spec(spec); spec.loader.exec_module(builder)
found={}; tree=ET.parse(args.place)
needed={'CurioServer','CupServerQA','PriceSession','PriceRulesFactory'}
for item in tree.iter('Item'):
    kind=item.get('class')
    if kind not in ('Script','LocalScript','ModuleScript'): continue
    props=item.find('Properties'); node=props.find("string[@name='Name']")
    name=node.text if node is not None else ''
    source=next((x.text or '' for x in props if x.get('name')=='Source'),'')
    if 'DataStore' in source or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(',source): raise ValueError('storage API remains')
    if kind in ('Script','LocalScript') and not source.startswith(builder.HEADER): raise ValueError('Studio guard missing')
    if name in needed:
        if name in found: raise ValueError('duplicate script '+name)
        found[name]=source
folders=[item for item in tree.iter('Item') if (item.find("Properties/string[@name='Name']") is not None and item.find("Properties/string[@name='Name']").text=='Sprint6Modules')]
if len(folders)!=1: raise ValueError('missing or duplicate candidate modules')
actual_modules={}
for item in folders[0].findall('Item'):
    props=item.find('Properties'); name=props.find("string[@name='Name']").text
    actual_modules[name]=next((x.text or '' for x in props if x.get('name')=='Source'),'')
expected_modules={p.stem:p.read_text() for p in (ROOT/'review/sprint6-cup-server/generated').glob('Curio*.luau')}
expected_modules['ReviewEnvelope']=(ROOT/'review/sprint6-cup-server/generated/ReviewEnvelope.luau').read_text()
if actual_modules!=expected_modules: raise ValueError('serialized candidate modules differ')
found.update(actual_modules)
for name in ('PriceSession','PriceRulesFactory','CurioRules','CurioInstanceEnvelope','CurioPendingEnvelope','CurioIssuedEnvelope'):
    if found.get(name)!=(ROOT/'review/sprint6-cup-server/generated'/(name+'.luau')).read_text(): raise ValueError('candidate module differs: '+name)
if found.get('CupServerQA')!=(ROOT/'review/sprint6-cup-server/Cup3D.client.luau').read_text(): raise ValueError('QA client differs')
source=(ROOT/'review/sprint6-cup-server/generated'/('VersionedActive.server.luau' if args.server=='active' else 'VersionedRecovery.server.luau')).read_text()
expected=builder.once(builder.server_source(source,350),'state.itemId="paperLantern"','state.itemId="teaCup"')
if found.get('CurioServer')!=expected: raise ValueError('serialized server differs')
with tempfile.TemporaryDirectory(prefix='cup-server-check-') as directory:
    path=Path(directory)/'server.luau'; path.write_text(expected)
    subprocess.run(['lune','run','tests/CurioSprint6CupServerGuard.test.luau',str(path),'350'],cwd=ROOT,check=True)
print('Cup guard sources and serialized server verified')
