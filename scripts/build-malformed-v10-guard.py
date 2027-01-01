#!/usr/bin/env python3
"""Isolated Studio-only malformed-load demonstration; no real storage path."""
import argparse
import copy
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("instance_guard", ROOT / "scripts/build-instance-studio-guard.py")
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)


def prepare(source):
    source = guard.prepare_server(source)
    start = source.index('local function loadPlayer(player)')
    stop = source.index('Players.PlayerAdded:Connect(loadPlayer)', start)
    fixture = '''local function loadPlayer(player)
    local session={busy=true, state=nil, error=nil, tokens=5, lastRequest=os.clock(),
        trial=Envelope.fresh(), exhibitionLedger=Envelope.freshLedger()}
    sessions[player]=session
    if player.UserId % 2 == 0 then
        local synthetic={format="curio-progress-envelope-v10",source={format="curio-progress-envelope-v9",exhibition=1},refs={}}
        local ok, decoded=pcall(Envelope.decode,synthetic,Rules)
        if not ok or not decoded then session.error="저장 데이터 형식을 확인하지 못했어요. 데이터를 변경하지 않았어요. 다시 접속해 주세요." end
    else
        session.state=Rules.newState(true)
    end
    session.busy=false
end

'''
    return source[:start]+fixture+source[stop:]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('output',type=Path)
    parser.add_argument('--server',choices=('active','recovery'),default='active')
    args=parser.parse_args()
    output=args.output.resolve()
    if output.suffix!='.rbxlx' or output.exists(): parser.error('Output must be a new .rbxlx file')
    with tempfile.TemporaryDirectory(prefix='curio-malformed-guard-',dir=output.parent) as folder:
        tmp=Path(folder)
        server=tmp/'CurioServer.server.luau'
        client=tmp/'CurioClient.client.luau'
        server_name='CurioInstanceActive.server.luau' if args.server=='active' else 'CurioInstanceRecovery.server.luau'
        project_name='instances.project.json' if args.server=='active' else 'instances-recovery.project.json'
        server.write_text(prepare((ROOT/'src/server'/server_name).read_text()))
        client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'+(ROOT/'src/client/CurioInstanceClient.client.luau').read_text())
        project=copy.deepcopy(json.loads((ROOT/project_name).read_text()))
        guard.absolute_paths(project)
        project["tree"].pop("ServerStorage", None)  # Earlier isolated fixtures exclude dormant candidate.
        project['tree']['ServerScriptService']['CurioServer']['$path']=str(server)
        project['tree']['StarterPlayer']['StarterPlayerScripts']['CurioClient']['$path']=str(client)
        project_path=tmp/'guard.project.json'
        project_path.write_text(json.dumps(project,ensure_ascii=False,indent=2))
        subprocess.run(['python3',str(ROOT/'scripts/check-lighting-project.py'),str(project_path)],check=True)
        subprocess.run(['lune','run',str(ROOT/'tests/CurioMalformedGuardSource.luau'),str(server)],cwd=ROOT,check=True)
        built=tmp/'guard.rbxlx'
        subprocess.run(['rojo','build',str(project_path),'-o',str(built)],check=True)
        subprocess.run(['python3',str(ROOT/'tests/LightingXml.test.py'),str(built)],check=True)
        guard.verify_place(built)
        os.link(built,output)
    print(f'Guarded synthetic malformed-load fixture {args.server}: {output}')

if __name__=='__main__': main()
