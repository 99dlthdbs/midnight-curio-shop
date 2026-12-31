#!/usr/bin/env python3
"""Verify serialized routing sources and run the guarded synthetic server."""
import argparse
import importlib.util
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser();p.add_argument('place',type=Path)
p.add_argument('--server',choices=('active','recovery'),default='active')
p.add_argument('--item',choices=('teaCup','paperLantern','musicBox','pocketWatch'),default='teaCup');args=p.parse_args()
spec=importlib.util.spec_from_file_location('guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
guard=importlib.util.module_from_spec(spec);spec.loader.exec_module(guard)
tree=ET.parse(args.place);needed={'CurioServer','Sprint6CupTemplate','Sprint6LanternTemplate','Sprint6LegacyTemplate','ThreeDayLauncher','PriceSession','PriceRulesFactory','Candidate','CupCandidate','CupLayout','PreviewDrag','CupModel','PaperLanternModel','Sprint6PriceView'};found={}
for item in tree.iter('Item'):
    kind=item.get('class')
    if kind not in ('Script','LocalScript','ModuleScript'):continue
    props=item.find('Properties');node=props.find("string[@name='Name']");name=node.text if node is not None else ''
    source=next((x.text or '' for x in props if x.get('name')=='Source'),'')
    if 'DataStore' in source or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(',source):raise ValueError('storage API remains')
    if kind in ('Script','LocalScript') and not source.startswith(guard.HEADER):raise ValueError('Studio guard missing')
    if name in needed:
        if name in found:raise ValueError('duplicate candidate '+name)
        found[name]=source
if set(found)!=needed:raise ValueError('missing candidate scripts')
for name in ('Cup','Lantern','Legacy'):
    if found['Sprint6'+name+'Template']!=guard.HEADER+(ROOT/('review/sprint6-cup-product/'+name+'.client.luau')).read_text():raise ValueError(name+' template differs')
if found['ThreeDayLauncher']!=guard.HEADER+(ROOT/'review/sprint6-cup-product/Launcher.client.luau').read_text():raise ValueError('launcher differs')
for name in ('PriceSession','PriceRulesFactory'):
    if found[name]!=(ROOT/'review/sprint6-cup-server/generated'/(name+'.luau')).read_text():raise ValueError(name+' differs')
assets={'Candidate':'review/sprint6/Candidate.luau','CupCandidate':'review/sprint6-cup-3d/Candidate.luau',
        'CupLayout':'review/sprint6-cup/CupLayout.luau','PreviewDrag':'src/shared/CurioPreviewDrag.luau',
        'CupModel':'review/sprint6-cup-product/CupModel.luau','PaperLanternModel':'review/sprint6/PaperLanternModel.luau',
        'Sprint6PriceView':'src/server/sprint6/versioned/PriceView.luau'}
for name,path in assets.items():
    if found[name]!=(ROOT/path).read_text():raise ValueError(name+' asset differs')
folders=[i for i in tree.iter('Item') if (i.find("Properties/string[@name='Name']") is not None and i.find("Properties/string[@name='Name']").text=='Sprint6Modules')]
if len(folders)!=1:raise ValueError('candidate module folder missing')
actual={}
for item in folders[0].findall('Item'):
    props=item.find('Properties');name=props.find("string[@name='Name']").text
    actual[name]=next((x.text or '' for x in props if x.get('name')=='Source'),'')
expected={p.stem:p.read_text() for p in (ROOT/'review/sprint6-cup-server/generated').glob('Curio*.luau')}
expected['ReviewEnvelope']=(ROOT/'review/sprint6-cup-server/generated/ReviewEnvelope.luau').read_text()
if actual!=expected:raise ValueError('serialized candidate modules differ')
source=(ROOT/'review/sprint6-cup-server/generated'/('VersionedActive.server.luau' if args.server=='active' else 'VersionedRecovery.server.luau')).read_text()
source=guard.server_source(source,350)
source=guard.once(source,'state.itemId="paperLantern"','state.itemId="'+args.item+'"')
source=guard.once(source,'nextItem=function() return nil end','nextItem=function(s) if s.itemId=="musicBox" then return "paperLantern" elseif s.itemId=="paperLantern" then return "teaCup" end return nil end')
if found['CurioServer']!=source:raise ValueError('serialized server differs')
with tempfile.TemporaryDirectory(prefix='cup-routing-test-') as directory:
    path=Path(directory)/'server.luau';path.write_text(source)
    subprocess.run(['lune','run','tests/CurioSprint6CupRoutingGuard.test.luau',str(path),'350',args.item],cwd=ROOT,check=True)
print('Serialized routing candidate and guard verified')
