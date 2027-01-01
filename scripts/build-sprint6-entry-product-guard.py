#!/usr/bin/env python3
"""Build a new Studio-only six-item fixture with a private in-memory server."""
import argparse, copy, importlib.util, json, os, re, subprocess, tempfile
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('price_guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
guard=importlib.util.module_from_spec(spec); spec.loader.exec_module(guard)
p=argparse.ArgumentParser();p.add_argument('output',type=Path);p.add_argument('--server',choices=('active','recovery'),default='active');p.add_argument('--item',choices=('musicBox','pocketWatch','paperLantern','teaCup','deskPhone','compass'),default='compass');args=p.parse_args()
out=args.output.resolve()
if out.exists() or out.suffix!='.rbxlx': raise SystemExit('output must be a new .rbxlx')
for name in ('CurioSprint6PhoneServer.test.luau','CurioSprint6PhoneBaseRegression.test.luau','CurioSprint6PhoneProductGate.test.luau','CurioSprint6PhoneClient.test.luau','CurioSprint6PhoneThrottle.test.luau','CurioSprint6PhoneProductUi.test.luau','CurioSprint6PhoneWording.test.luau','CurioSprint6Phone.test.luau','CurioSprint6PhoneUi.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6CompassServer.test.luau','CurioSprint6CompassClient.test.luau','CurioSprint6SixGate.test.luau','CurioSprint6SixRegression.test.luau','CurioSprint6SixUi.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6FollowupServer.test.luau','CurioSprint6FollowupRegression.test.luau','CurioSprint6FollowupUi.test.luau','CurioSprint6FollowupGate.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6SyncState.test.luau','CurioSprint6SyncBroker.test.luau','CurioSprint6SyncServer.test.luau','CurioSprint6SyncUi.test.luau','CurioSprint6SyncProjection.test.luau','CurioSprint6SyncGate.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6ModalUi.test.luau','CurioSprint6ModalInspection.test.luau','CurioSprint6ModalGate.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6SpecificPresentation.test.luau','CurioSprint6SpecificRecovery.test.luau','CurioSprint6SpecificSizing.test.luau','CurioSprint6SpecificGate.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name in ('CurioSprint6EntryLegacy.test.luau','CurioSprint6EntryPhase.test.luau','CurioSprint6ItemRequests.test.luau','CurioSprint6EntryScroll.test.luau','CurioSprint6EntryGate.test.luau'):
    subprocess.run(['lune','run','tests/'+name],cwd=ROOT,check=True)
for name,path in (('CurioSprint6CupNoticeFocusBehavior.test.luau','review/sprint6-modal-product/Cup.client.luau'),('CurioSprint6SyncProjection.test.luau','review/sprint6-modal-product/Cup.client.luau'),('CurioSprint6SyncUi.test.luau','review/sprint6-modal-product/Followup.client.luau'),('CurioSprint6SyncBroker.test.luau','review/sprint6-modal-product/SyncBroker.luau')):
    subprocess.run(['lune','run','tests/'+name,path],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6ModalUi.test.luau','review/sprint6-specific-product/Followup.client.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncUi.test.luau','review/sprint6-specific-product/Followup.client.luau','specific'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncProjection.test.luau','review/sprint6-specific-product/Cup.client.luau','specific','review/sprint6-specific-product/Lantern.client.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6CupNoticeFocusBehavior.test.luau','review/sprint6-specific-product/Cup.client.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncBroker.test.luau','review/sprint6-entry-product/SyncBroker.luau','entry'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6ModalUi.test.luau','review/sprint6-entry-product/Followup.client.luau','entry'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6ModalInspection.test.luau','review/sprint6-entry-product/Cup.client.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncUi.test.luau','review/sprint6-entry-product/Followup.client.luau','specific','review/sprint6-entry-product/Phone.client.luau'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncUi.test.luau','review/sprint6-entry-product/Followup.client.luau','specific','review/sprint6-entry-product/Compass.client.luau','compass'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6SyncProjection.test.luau','review/sprint6-entry-product/Cup.client.luau','specific','review/sprint6-entry-product/Lantern.client.luau','entry'],cwd=ROOT,check=True)
subprocess.run(['lune','run','tests/CurioSprint6CupNoticeFocusBehavior.test.luau','review/sprint6-entry-product/Cup.client.luau'],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='phone-product-',dir=out.parent) as folder:
    tmp=Path(folder)
    project=json.loads((ROOT/('entry-product-review.project.json' if args.server=='active' else 'entry-product-recovery-review.project.json')).read_text())
    guard.guard.absolute_paths(project)
    tree=project['tree'];candidate=tree['ServerStorage']['Sprint6Candidate']
    def product_source(name): return Path(candidate['ProductAssets'][name]['$path']).read_text()
    modules=copy.deepcopy(candidate['Modules'])
    tree['ServerStorage']['Sprint6Candidate']={'$className':'Folder','PriceSession':copy.deepcopy(candidate['PriceSession']),'PriceRulesFactory':copy.deepcopy(candidate['PriceRulesFactory'])}
    storage=tree['ReplicatedStorage'];storage['Sprint6Modules']=modules
    for name in ('PaperLanternModel','CupModel'): storage[name]=copy.deepcopy(candidate['Assets'][name])
    for name in ('Compass','Phone','Cup','Lantern','Legacy'):
        path=tmp/(name+'.client.luau');path.write_text(guard.HEADER+product_source(name))
        storage['Sprint6'+name+'Template']={'$path':str(path)}
    starter=tree['StarterPlayer']['StarterPlayerScripts']={}
    for name in ('Candidate','CupCandidate','CupLayout','CupPendingSelection','PhoneLayout','PreviewDrag'):
        starter[name]=copy.deepcopy(candidate['Assets'][name])
    starter['Sprint6PriceView']=copy.deepcopy(candidate['ProductAssets']['PriceView'])
    for name in ('SyncState','SyncBroker','SyncPresentation'):
        starter['Sprint6'+name]=copy.deepcopy(candidate['ProductAssets'][name])
    launcher=tmp/'Launcher.client.luau';launcher.write_text(guard.HEADER+product_source('Launcher'))
    starter['ThreeDayLauncher']={'$path':str(launcher)}
    followup=tmp/'Followup.client.luau';followup.write_text(guard.HEADER+product_source('Followup'))
    starter['Sprint6Followup']={'$path':str(followup)}
    source=(ROOT/'review/sprint6-followup-server/generated'/('VersionedActive.server.luau' if args.server=='active' else 'VersionedRecovery.server.luau')).read_text()
    source=guard.server_source(source,350)
    source=guard.once(source,'state.itemId="paperLantern"','state.itemId="'+args.item+'"')
    server=tmp/'CurioServer.server.luau';server.write_text(source)
    tree['ServerScriptService']['CurioServer']['$path']=str(server)
    projectPath=tmp/'guard.project.json';projectPath.write_text(json.dumps(project,ensure_ascii=False))
    built=tmp/'guard.rbxlx';subprocess.run(['rojo','build',str(projectPath),'-o',str(built)],cwd=ROOT,check=True)
    names=[];serialized={}
    for item in ET.parse(built).iter('Item'):
        kind=item.get('class')
        if kind not in ('Script','LocalScript','ModuleScript'): continue
        props=item.find('Properties');name=props.find("string[@name='Name']")
        text=next((x.text or '' for x in props if x.get('name')=='Source'),'')
        if 'DataStore' in text or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(',text): raise ValueError('storage API remains')
        if kind in ('Script','LocalScript'):
            if not text.startswith(guard.HEADER): raise ValueError('Studio guard missing')
            names.append(name.text if name is not None else '')
        if name is not None and name.text in ('CurioServer','Sprint6CompassTemplate','Sprint6PhoneTemplate','Sprint6CupTemplate','Sprint6LanternTemplate','Sprint6LegacyTemplate','ThreeDayLauncher','Sprint6Followup','Sprint6SyncState','Sprint6SyncBroker','Sprint6SyncPresentation','PriceSession','PriceRulesFactory'):
            if name.text in serialized: raise ValueError('duplicate candidate '+name.text)
            serialized[name.text]=text
    expected=['CurioServer','Sprint6CompassTemplate','Sprint6PhoneTemplate','Sprint6CupTemplate','Sprint6LanternTemplate','Sprint6LegacyTemplate','ThreeDayLauncher','Sprint6Followup']
    if sorted(names)!=sorted(expected): raise ValueError('unexpected runnable scripts '+repr(names))
    if serialized.get('CurioServer') != source: raise ValueError('serialized server mismatch')
    for name in ('Compass','Phone','Cup','Lantern','Legacy'):
        if serialized.get('Sprint6'+name+'Template') != guard.HEADER+product_source(name): raise ValueError('serialized template mismatch: '+name)
    if serialized.get('ThreeDayLauncher') != guard.HEADER+product_source('Launcher'): raise ValueError('serialized launcher mismatch')
    if serialized.get('Sprint6Followup') != guard.HEADER+product_source('Followup'): raise ValueError('serialized followup mismatch')
    for name in ('SyncState','SyncBroker','SyncPresentation'):
        if serialized.get('Sprint6'+name)!=product_source(name): raise ValueError('serialized sync module mismatch: '+name)
    for name in ('PriceSession','PriceRulesFactory'):
        if serialized.get(name)!=(ROOT/('review/sprint6-followup-server/generated/'+name+'.luau')).read_text(): raise ValueError('serialized price module mismatch: '+name)
    folders=[item for item in ET.parse(built).iter('Item') if item.find("Properties/string[@name='Name']") is not None and item.find("Properties/string[@name='Name']").text=='Sprint6Modules']
    if len(folders)!=1: raise ValueError('candidate module folder missing or duplicated')
    actual={}
    for item in folders[0].findall('Item'):
        props=item.find('Properties');name=props.find("string[@name='Name']").text
        if name in actual: raise ValueError('duplicate module '+name)
        actual[name]=next((x.text or '' for x in props if x.get('name')=='Source'),'')
    expectedModules={path.stem:path.read_text() for path in (ROOT/'review/sprint6-followup-server/generated').glob('Curio*.luau')}
    expectedModules['ReviewEnvelope']=(ROOT/'review/sprint6-followup-server/generated/ReviewEnvelope.luau').read_text()
    if actual!=expectedModules: raise ValueError('serialized candidate modules differ')
    serializedServer=tmp/'serialized-server.luau';serializedServer.write_text(serialized['CurioServer'])
    subprocess.run(['lune','run','tests/CurioSprint6FollowupGuard.test.luau',str(serializedServer),args.item],cwd=ROOT,check=True)
    os.link(built,out)
print('Studio-only item-entry fixture:',out)
