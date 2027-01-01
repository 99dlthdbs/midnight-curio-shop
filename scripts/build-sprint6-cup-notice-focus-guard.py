#!/usr/bin/env python3
"""Build a Studio-only result-notice fixture with synthetic memory."""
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
spec=importlib.util.spec_from_file_location('cup_inventory_guard_support',ROOT/'scripts/cup_inventory_guard_support.py')
support=importlib.util.module_from_spec(spec); spec.loader.exec_module(support)
guard=support.guard
parser=argparse.ArgumentParser();parser.add_argument('output',type=Path)
parser.add_argument('--server',choices=('active','recovery'),default='active')
args=parser.parse_args();out=args.output.resolve()
if out.exists() or out.suffix!='.rbxlx': raise SystemExit('output must be a new .rbxlx')
for test in ('CurioSprint6CupServer.test.luau','CurioSprint6CupMultipleServer.test.luau','CurioSprint6CupCompactFourServer.test.luau','CurioSprint6CupCompactFourItems.test.luau','CurioSprint6CupNoticeFocusLayout.test.luau','CurioSprint6CupNoticeFocusBehavior.test.luau','CurioSprint6CupNoticeFocusPending.test.luau','CurioSprint6CupNoticeFocusExhibition.test.luau','CurioSprint6CupNoticeFocusSizing.test.luau','CurioSprint6CupNoticeFocusClient.test.luau','CurioSprint6CupNoticeFocusServer.test.luau','CurioSprint6CupNoticeFocusIntegration.test.luau','CurioSprint6CupInventoryGate.test.luau'):
    subprocess.run(['lune','run','tests/'+test],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='cup-routing-',dir=out.parent) as directory:
    tmp=Path(directory)
    project=json.loads((ROOT/('cup-notice-focus-product-review.project.json' if args.server=='active' else 'cup-notice-focus-product-recovery-review.project.json')).read_text())
    guard.guard.absolute_paths(project)
    tree=project['tree']; candidate=tree['ServerStorage']['Sprint6Candidate']
    modules=copy.deepcopy(candidate['Modules'])
    tree['ServerStorage']['Sprint6Candidate']={'$className':'Folder','PriceSession':copy.deepcopy(candidate['PriceSession']), 'PriceRulesFactory':copy.deepcopy(candidate['PriceRulesFactory'])}
    storage=tree['ReplicatedStorage'];storage['Sprint6Modules']=modules
    for name in ('PaperLanternModel','CupModel'): storage[name]=copy.deepcopy(candidate['Assets'][name])
    for name in ('Cup','Lantern','Legacy'):
        path=tmp/(name+'.client.luau')
        candidatePath='review/sprint6-cup-notice-focus/Cup.client.luau' if name=='Cup' else 'review/sprint6-cup-product/'+name+'.client.luau'
        path.write_text(guard.HEADER+(ROOT/candidatePath).read_text())
        storage['Sprint6'+name+'Template']={'$path':str(path)}
    starter=tree['StarterPlayer']['StarterPlayerScripts']={}
    for name in ('Candidate','CupCandidate','CupLayout','CupPendingSelection','PreviewDrag'): starter[name]=copy.deepcopy(candidate['Assets'][name])
    starter['Sprint6PriceView']=copy.deepcopy(candidate['ProductAssets']['PriceView'])
    launcher=tmp/'Launcher.client.luau';launcher.write_text(guard.HEADER+(ROOT/'review/sprint6-cup-product/Launcher.client.luau').read_text())
    starter['ThreeDayLauncher']={'$path':str(launcher)}
    path=ROOT/'review/sprint6-cup-server/generated'/('VersionedActive.server.luau' if args.server=='active' else 'VersionedRecovery.server.luau')
    fixture=tmp/'fixture.json'
    subprocess.run(['lune','run','scripts/generate-sprint6-cup-inventory-fixture.luau',str(fixture)],cwd=ROOT,check=True)
    source=support.server_source(path.read_text(),fixture.read_text())
    server=tmp/'CurioServer.server.luau';server.write_text(source)
    tree['ServerScriptService']['CurioServer']['$path']=str(server)
    projectPath=tmp/'guard.project.json';projectPath.write_text(json.dumps(project,ensure_ascii=False))
    built=tmp/'guard.rbxlx';subprocess.run(['rojo','build',str(projectPath),'-o',str(built)],cwd=ROOT,check=True)
    names=[]
    for item in ET.parse(built).iter('Item'):
        kind=item.get('class')
        if kind not in ('Script','LocalScript','ModuleScript'):continue
        props=item.find('Properties');name=props.find("string[@name='Name']")
        text=next((x.text or '' for x in props if x.get('name')=='Source'),'')
        if 'DataStore' in text or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(',text): raise ValueError('storage API remains')
        if kind in ('Script','LocalScript'):
            if not text.startswith(guard.HEADER):raise ValueError('Studio guard missing')
            names.append(name.text if name is not None else '')
    expected=['CurioServer','Sprint6CupTemplate','Sprint6LanternTemplate','Sprint6LegacyTemplate','ThreeDayLauncher']
    if sorted(names)!=sorted(expected):raise ValueError('unexpected scripts '+repr(names))
    os.link(built,out)
print('Studio-only result-notice fixture:',out)
