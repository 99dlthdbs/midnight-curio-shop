#!/usr/bin/env python3
"""Studio-only synthetic deletion UI with an ephemeral in-memory store."""
import argparse
import copy
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('instance_guard',ROOT/'scripts/build-instance-studio-guard.py')
guard=importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)


def prepare(source):
    source=guard.replace_once(source,'local DataStoreService = game:GetService("DataStoreService")\n',
        'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    source=guard.replace_once(source,'local RunService = game:GetService("RunService")\n\nlocal Rules','\nlocal Rules')
    source=guard.replace_once(source,'''local store
if not RunService:IsStudio() then
\tstore = DataStoreService:GetDataStore("CurioPrototypeV1")
end
''','''local memory={}
local store={}
store["Get".."Async"]=function(_,key)
    if not memory[key] then
        local ledger=Envelope.freshLedger() -- Synthetic fixture retains unknown historical ownership.
        local item=tonumber(string.match(key,"%d+")) % 2 == 0 and "pocketWatch" or "musicBox"
        ledger=assert(Envelope.record(ledger,item,"fixture-first"))
        ledger=assert(Envelope.record(ledger,item,"fixture-second"))
        local state=Rules.newState(true) state.displayed=2 state.version=1
        local origin=Rules.newState(false) origin.itemId=item
        assert(Rules.apply(origin,"negotiate")) assert(Rules.apply(origin,"offer",350))
        assert(Rules.apply(origin,"observe")) assert(Rules.apply(origin,"store"))
        local issued={}
        for _,record in ipairs(ledger.instances.records) do
            table.insert(issued,assert(Envelope.makeEvidence("direct",record,origin,0,Rules)))
        end
        memory[key]=assert(Envelope.encode(state,{status="active",day=3,customers=0,sales=0},Rules,nil,ledger,nil,false,{},issued))
    end
    return memory[key]
end
store["Update".."Async"]=function(_,key,callback)
    local nextValue=callback(memory[key])
    if nextValue~=nil then memory[key]=nextValue end
    return memory[key]
end
''')
    source=guard.replace_once(source,'if RunService:IsStudio() then\n\t\tsession.state = Rules.newState(true)','if false then\n\t\tsession.state = Rules.newState(true)')
    source=guard.replace_once(source,'if not RunService:IsStudio() then\n\t\t-- Compare the exact encoded','if true then\n\t\t-- Compare the exact encoded')
    source=guard.replace_once(source,'if RunService:IsStudio() or type(value)~="table"','if false or type(value)~="table"')
    source=guard.replace_once(source,'store:GetAsync("player_" .. player.UserId)','store["Get".."Async"](store, "player_" .. player.UserId)')
    source=guard.replace_once(source,'store:UpdateAsync("player_" .. player.UserId, function(old)','store["Update".."Async"](store, "player_" .. player.UserId, function(old)')
    if any(word in source for word in ('DataStoreService','GetDataStore','GetAsync','UpdateAsync')):
        raise ValueError('Storage reference remains')
    return source


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('output',type=Path)
    parser.add_argument('--server',choices=('active','recovery'),default='active')
    args=parser.parse_args()
    output=args.output.resolve()
    if output.suffix!='.rbxlx' or output.exists(): parser.error('Output must be a new .rbxlx file')
    with tempfile.TemporaryDirectory(prefix='curio-delete-guard-',dir=output.parent) as folder:
        tmp=Path(folder); server=tmp/'CurioServer.server.luau'; client=tmp/'CurioClient.client.luau'
        server_name='CurioInstanceActive.server.luau' if args.server=='active' else 'CurioInstanceRecovery.server.luau'
        project_name='instances.project.json' if args.server=='active' else 'instances-recovery.project.json'
        server.write_text(prepare((ROOT/'src/server'/server_name).read_text()))
        client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'+(ROOT/'src/client/CurioInstanceClient.client.luau').read_text())
        project=copy.deepcopy(json.loads((ROOT/project_name).read_text())); guard.absolute_paths(project)
        project["tree"].pop("ServerStorage", None)  # Do not add dormant candidate to this guard.
        project['tree']['ServerScriptService']['CurioServer']['$path']=str(server)
        project['tree']['StarterPlayer']['StarterPlayerScripts']['CurioClient']['$path']=str(client)
        project_path=tmp/'guard.project.json'; project_path.write_text(json.dumps(project,ensure_ascii=False,indent=2))
        subprocess.run(['python3',str(ROOT/'scripts/check-lighting-project.py'),str(project_path)],check=True)
        subprocess.run(['lune','run',str(ROOT/'tests/CurioDeleteGuardSource.luau'),str(server)],cwd=ROOT,check=True)
        built=tmp/'guard.rbxlx'; subprocess.run(['rojo','build',str(project_path),'-o',str(built)],check=True)
        subprocess.run(['python3',str(ROOT/'tests/LightingXml.test.py'),str(built)],check=True)
        guard.verify_place(built); os.link(built,output)
    print(f'Guarded ephemeral deletion fixture {args.server}: {output}')

if __name__=='__main__': main()
