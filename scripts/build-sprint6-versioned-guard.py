#!/usr/bin/env python3
"""Build a Studio-only price candidate with per-process synthetic storage."""
import argparse
import copy
import importlib.util
import json
import os
import re
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('guard', ROOT / 'scripts/build-instance-studio-guard.py')
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)
HEADER = 'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'


def once(source, old, new):
    if source.count(old) != 1:
        raise ValueError('Unexpected versioned fixture anchor: ' + old[:90])
    return source.replace(old, new, 1)


def server_source(source, base):
    general, collector = (350,500) if base == 350 else (420,600)
    source = once(source, 'local Policy = require(game:GetService("ServerStorage"):WaitForChild("Sprint6Candidate"):WaitForChild("ProductionPolicy"))',
                  'local Policy = {allow=function() return true end,priceVersionReady=function() return true end,writerExclusionReady=function() return true end,nextItem=function() return nil end}')
    source = once(source, 'local HISTORICAL_PRICE_CONTRACT_READY = false', 'local HISTORICAL_PRICE_CONTRACT_READY = true')
    source = once(source, 'local PriceRegistry = require(priceRoot:WaitForChild("PriceRegistry"))',
                  f'''-- Synthetic values only; the production registry remains empty.
local PriceRegistry = {{
 versions=function() return {{fixture={{base={base},mark=20,repair=-20,general={general},collector={collector}}}}} end,
 issue=function() return "fixture" end,
 trustedStoreProvenance=function() return true end,
}}''')
    source = once(source, 'local DataStoreService = game:GetService("DataStoreService")\n', '')
    source = once(source, 'local RunService = game:GetService("RunService")\n\nlocal Rules', '\nlocal Rules')
    source = once(source, 'local store\nif not RunService:IsStudio() then\n\tstore = DataStoreService:GetDataStore("CurioPrototypeV1")\nend\n', '')
    fixture = '''local memory = {}
local function memoryRead(key)
 if memory[key] == nil then
  local state=Rules.newState(true)
  state.itemId="paperLantern"
  local trial={status="active",day=1,customers=0,sales=0}
  local raw=assert(Envelope.encode(state,trial,Rules,nil,Envelope.freshLedger()))
  local book=assert(PriceSession.open(nil,PriceRegistry.versions(),Rules,PriceFactory,true))
  memory[key]=assert(book.wrap(raw))
 end
 return copy(memory[key])
end
local function memoryWrite(key, callback)
 local value=callback(copy(memory[key]))
 if value then memory[key]=copy(value) end
end
local function loadPlayer(player)'''
    source = once(source, 'local function loadPlayer(player)', fixture)
    source = once(source, 'if RunService:IsStudio() then\n\t\tsession.state = Rules.newState(true)\n        session.deleted = {}\n\telse', 'if false then\n\t\tsession.state = Rules.newState(true)\n        session.deleted = {}\n\telse')
    source = once(source, 'store:GetAsync("player_" .. player.UserId)', 'memoryRead("player_" .. player.UserId)')
    source = once(source, 'if not RunService:IsStudio() then\n\t\t-- Compare the exact encoded', 'if true then\n\t\t-- Compare the exact encoded')
    source = once(source, 'store:UpdateAsync("player_" .. player.UserId, function(old)', 'memoryWrite("player_" .. player.UserId, function(old)')
    source = once(source, 'storyPersisted = session.storyToken ~= nil and not RunService:IsStudio()', 'storyPersisted = session.storyToken ~= nil')
    result = HEADER + source
    if 'DataStore' in result or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(', result):
        raise ValueError('Storage API remains in the fixture server')
    return result


def launcher_source(source):
    return HEADER + once(source, 'Studio 검토 전용 · 모든 금액은 합성 시험값', 'Studio 검토 전용 · 합성 금액 · 임시 메모리')


def build(output, mode, base):
    if output.exists() or output.suffix != '.rbxlx':
        raise ValueError('Output must be a new .rbxlx')
    with tempfile.TemporaryDirectory(prefix='sprint6-versioned-guard-', dir=output.parent) as directory:
        tmp = Path(directory)
        project = copy.deepcopy(json.loads((ROOT / ('price-product-review.project.json' if mode == 'active' else 'price-product-recovery-review.project.json')).read_text()))
        guard.absolute_paths(project)
        tree = project['tree']
        candidate = tree['ServerStorage']['Sprint6Candidate']
        modules = copy.deepcopy(candidate['Modules'])
        price_session = copy.deepcopy(candidate['PriceSession'])
        price_factory = copy.deepcopy(candidate['PriceRulesFactory'])
        tree['ServerStorage']['Sprint6Candidate'] = {'$className':'Folder', 'PriceSession':price_session, 'PriceRulesFactory':price_factory}
        storage = tree['ReplicatedStorage']
        storage['Sprint6Modules'] = modules
        storage['PaperLanternModel'] = copy.deepcopy(candidate['Assets']['PaperLanternModel'])
        for name, filename in [('Sprint6LanternTemplate','VersionedLantern.client.luau'), ('Sprint6LegacyTemplate','VersionedLegacy.client.luau')]:
            path = tmp / (name + '.client.luau')
            path.write_text(HEADER + (ROOT / 'src/server/sprint6/versioned' / filename).read_text())
            storage[name] = {'$path':str(path)}
        server = tmp / 'CurioServer.server.luau'
        server.write_text(server_source((ROOT / 'src/server/sprint6/versioned' / ('VersionedActive.server.luau' if mode == 'active' else 'VersionedRecovery.server.luau')).read_text(), base))
        tree['ServerScriptService']['CurioServer']['$path'] = str(server)
        launcher = tmp / 'ThreeDayLauncher.client.luau'
        launcher.write_text(launcher_source((ROOT / 'src/server/sprint6/product/Launcher.client.luau').read_text()))
        tree['StarterPlayer']['StarterPlayerScripts'] = {
            'ThreeDayLauncher':{'$path':str(launcher)},
            'Candidate':copy.deepcopy(candidate['Assets']['Candidate']),
            'PreviewDrag':copy.deepcopy(candidate['Assets']['PreviewDrag']),
            'Sprint6PriceView':{'$path':str(ROOT / 'src/server/sprint6/versioned/PriceView.luau')},
        }
        project_path=tmp/'guard.project.json'
        project_path.write_text(json.dumps(project, ensure_ascii=False))
        built=tmp/'guard.rbxlx'
        subprocess.run(['rojo','build',str(project_path),'-o',str(built)],cwd=ROOT,check=True)
        names=[]
        for item in ET.parse(built).iter('Item'):
            kind=item.get('class')
            if kind not in ('Script','LocalScript','ModuleScript'):
                continue
            props=item.find('Properties')
            source=next((n.text or '' for n in props if n.get('name')=='Source'),'')
            name=props.find("string[@name='Name']")
            if 'DataStore' in source or re.search(r'[:.]\s*(?:GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|ListKeysAsync)\s*\(', source):
                raise ValueError('Storage API found in serialized fixture')
            if kind in ('Script','LocalScript'):
                if not source.startswith(HEADER):
                    raise ValueError('Missing Studio-only guard')
                names.append(name.text if name is not None else '')
        if sorted(names) != sorted(['CurioServer','ThreeDayLauncher','Sprint6LanternTemplate','Sprint6LegacyTemplate']):
            raise ValueError('Unexpected runnable scripts: '+repr(names))
        os.link(built,output)


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('output',type=Path)
    parser.add_argument('--server',choices=('active','recovery'),default='active')
    parser.add_argument('--base',type=int,choices=(350,400),default=350)
    args=parser.parse_args()
    build(args.output.resolve(),args.server,args.base)
    print('Studio-only versioned price fixture:',args.output.resolve())
