#!/usr/bin/env python3
"""Build an isolated synthetic cup server; never use a published data store."""
import argparse
import copy
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('price_guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
price_guard=importlib.util.module_from_spec(spec); spec.loader.exec_module(price_guard)
HEADER=price_guard.HEADER
parser=argparse.ArgumentParser()
parser.add_argument('output',type=Path)
parser.add_argument('--server',choices=('active','recovery'),default='active')
args=parser.parse_args(); out=args.output.resolve()
if out.exists() or out.suffix!='.rbxlx': raise SystemExit('output must be a new .rbxlx')
subprocess.run(['lune','run','tests/CurioSprint6CupServer.test.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6CupClientAuthority.test.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6CupLinkedInput.test.luau'],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='cup-server-guard-',dir=out.parent) as directory:
    tmp=Path(directory)
    project=json.loads((ROOT/('cup-product-review.project.json' if args.server=='active' else 'cup-product-recovery-review.project.json')).read_text())
    price_guard.guard.absolute_paths(project)
    tree=project['tree']; candidate=tree['ServerStorage']['Sprint6Candidate']
    modules=copy.deepcopy(candidate['Modules'])
    price_session=copy.deepcopy(candidate['PriceSession']); factory=copy.deepcopy(candidate['PriceRulesFactory'])
    tree['ServerStorage']['Sprint6Candidate']={'$className':'Folder','PriceSession':price_session,'PriceRulesFactory':factory}
    tree['ReplicatedStorage']['Sprint6Modules']=modules
    source=(ROOT/'review/sprint6-cup-server/generated'/('VersionedActive.server.luau' if args.server=='active' else 'VersionedRecovery.server.luau')).read_text()
    source=price_guard.server_source(source,350)
    source=price_guard.once(source,'state.itemId="paperLantern"','state.itemId="teaCup"')
    server=tmp/'CurioServer.server.luau'; server.write_text(source)
    tree['ServerScriptService']['CurioServer']['$path']=str(server)
    tree['StarterPlayer']['StarterPlayerScripts']={
        'CupServerQA':{'$path':str(ROOT/'review/sprint6-cup-server/Cup3D.client.luau')},
        'Candidate':{'$path':str(ROOT/'review/sprint6-cup-3d/Candidate.luau')},
        'CupLayout':{'$path':str(ROOT/'review/sprint6-cup/CupLayout.luau')},
        'PreviewDrag':{'$path':str(ROOT/'src/shared/CurioPreviewDrag.luau')},
    }
    path=tmp/'guard.project.json'; path.write_text(json.dumps(project,ensure_ascii=False))
    built=tmp/'guard.rbxlx'; subprocess.run(['rojo','build',str(path),'-o',str(built)],cwd=ROOT,check=True)
    names=[]
    for item in ET.parse(built).iter('Item'):
        kind=item.get('class')
        if kind not in ('Script','LocalScript','ModuleScript'): continue
        props=item.find('Properties'); name=props.find("string[@name='Name']")
        text=next((x.text or '' for x in props if x.get('name')=='Source'),'')
        if 'DataStore' in text or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(',text):
            raise ValueError('Storage API remains')
        if kind in ('Script','LocalScript'):
            if not text.startswith(HEADER): raise ValueError('Studio guard missing')
            names.append(name.text if name is not None else '')
    if sorted(names)!=['CupServerQA','CurioServer']: raise ValueError('unexpected runnable scripts: '+repr(names))
    os.link(built,out)
print('Studio-only cup synthetic server fixture:',out)
