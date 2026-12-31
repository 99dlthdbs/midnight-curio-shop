#!/usr/bin/env python3
"""Build a local Studio-only synthetic place, with no DataStore acquisition path."""
import argparse
import copy
import json
import os
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("Expected exactly one source anchor; refusing to build")
    return source.replace(old, new, 1)


def prepare_server(source, inspection=False, context_day=None, known_history=False, prefound=False):
    source = replace_once(source, 'local DataStoreService = game:GetService("DataStoreService")\n',
                          'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    source = replace_once(source, 'local RunService = game:GetService("RunService")\n\nlocal Rules', '\nlocal Rules')
    source = replace_once(source, 'local store\nif not RunService:IsStudio() then\n\tstore = DataStoreService:GetDataStore("CurioPrototypeV1")\nend\n', '')
    start = source.index('local function loadPlayer(player)')
    stop = source.index('Players.PlayerAdded:Connect(loadPlayer)', start)
    fixture = f'''local function loadPlayer(player)
    local state = Rules.newState(false)
    state.itemId = player.UserId % 2 == 0 and "pocketWatch" or "musicBox"
    for _, step in {{{{"negotiate"}}, {{"offer", 350}}, {{"observe"}}, {{"store"}}, {{"display"}}}} do
        assert(Rules.apply(state, step[1], step[2]))
    end
    sessions[player] = {{busy = false, state = state, error = nil, tokens = 5, lastRequest = os.clock(), trial = {{status = "legacy"}}, exhibitionLedger = {{version = 1, historyUnknown = true, types = {{}}, instances = {{version = 1, records = {{{{id = "fixture-one", item = state.itemId}}, {{id = "fixture-two", item = state.itemId}}}}}}, pending = {{version = 1, daySales = 0, records = {{}}, earlyCloseLog = {{version = 1, cycle = 0, previousUnknown = true, entries = {{}}}}}}}}}}
end

'''
    if inspection:
        steps = '    for _, step in {{"negotiate"}, {"offer", 350}, {"observe"}, {"store"}, {"display"}} do\n        assert(Rules.apply(state, step[1], step[2]))\n    end\n'
        fixture = replace_once(fixture, steps, '    state.money, state.displayed = 650, 1\n')
    if known_history:
        fixture = replace_once(fixture, 'historyUnknown = true', 'historyUnknown = false')
    if context_day is not None:
        if not inspection or context_day not in (1, 2, 3):
            raise ValueError("context day requires inspection fixture and day 1, 2 or 3")
        fixture = replace_once(fixture, 'Rules.newState(false)', 'Rules.newState(true)')
        fixture = replace_once(fixture, 'trial = {status = "legacy"}',
            f'trial = {{status = "active", day = {context_day}, customers = 0, sales = 0}}')
    if prefound:
        if not inspection or context_day not in (2, 3):
            raise ValueError("prefound requires inspection and context day 2 or 3")
        clue = 'mark' if context_day == 2 else 'repair'
        fixture = replace_once(fixture, 'Rules.newState(true)', 'Rules.newState(false)')
        fixture = replace_once(fixture, '    sessions[player] = {busy = false',
            f'    state.discovered.{clue}=true\n    local token="fixture-"..tostring(player.UserId)\n    sessions[player] = {{storyToken=token,request={{clue="{clue}",done=false,token=token}},busy = false')
    source = source[:start] + fixture + source[stop:]
    start = source.index('\tif not RunService:IsStudio() then\n\t\t-- Compare the exact encoded')
    stop = source.index('\n\tsession.trial = trial', start)
    source = source[:start] + source[stop:]
    if any(word in source for word in ("DataStoreService", "GetDataStore", "GetAsync", "UpdateAsync")):
        raise ValueError("DataStore access remains in the test server")
    return source


def absolute_paths(value):
    if isinstance(value, dict):
        for key, item in value.items():
            if key == "$path":
                value[key] = str((ROOT / item).resolve())
            else:
                absolute_paths(item)
    elif isinstance(value, list):
        for item in value:
            absolute_paths(item)


def verify_place(path):
    xml = ET.parse(path)
    scripts = []
    for item in xml.iter("Item"):
        kind = item.attrib.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        name = props.find("string[@name='Name']")
        source = next((node for node in props if node.attrib.get("name") == "Source"), None)
        if source is None or source.text is None:
            raise ValueError("Cannot inspect serialized source")
        if any(word in source.text for word in ("DataStoreService", "GetDataStore", ":GetAsync(", ":UpdateAsync(")):
            raise ValueError("A serialized script contains DataStore access")
        if kind in ("Script", "LocalScript"):
            if not source.text.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'):
                raise ValueError("A runnable script has no Studio-only guard")
            scripts.append((kind, name.text if name is not None else None))
    if sorted(scripts) != [("LocalScript", "CurioClient"), ("Script", "CurioServer")]:
        raise ValueError(f"Unexpected runnable scripts: {scripts}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--inspection", action="store_true")
    parser.add_argument("--context-day", type=int, choices=(1, 2, 3))
    parser.add_argument("--known-history", action="store_true")
    parser.add_argument("--prefound", action="store_true")
    parser.add_argument("--server", choices=("active", "recovery"), default="active")
    args = parser.parse_args()
    if args.context_day is not None and not args.inspection:
        parser.error("--context-day requires --inspection")
    if args.prefound and (not args.inspection or args.context_day not in (2, 3)):
        parser.error("--prefound requires --inspection and --context-day 2 or 3")
    output = args.output.resolve()
    if output.suffix != ".rbxlx" or output.exists():
        parser.error("Output must be a new .rbxlx file")
    with tempfile.TemporaryDirectory(prefix="curio-studio-guard-", dir=output.parent) as tmp:
        tmp = Path(tmp)
        server = tmp / "CurioServer.server.luau"
        client = tmp / "CurioClient.client.luau"
        server.write_text(prepare_server((ROOT / ("src/server/CurioInstanceActive.server.luau" if args.server == "active" else "src/server/CurioInstanceRecovery.server.luau")).read_text(), args.inspection, args.context_day, args.known_history, args.prefound))
        client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n' + (ROOT / "src/client/CurioInstanceClient.client.luau").read_text())
        project = copy.deepcopy(json.loads((ROOT / ("instances.project.json" if args.server == "active" else "instances-recovery.project.json")).read_text()))
        absolute_paths(project)
        project["tree"].pop("ServerStorage", None)  # Earlier isolated fixtures exclude dormant candidate.
        project["tree"]["ServerScriptService"]["CurioServer"]["$path"] = str(server)
        project["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CurioClient"]["$path"] = str(client)
        project_path = tmp / "guard.project.json"
        project_path.write_text(json.dumps(project, ensure_ascii=False, indent=2))
        subprocess.run(["python3", str(ROOT / "scripts/check-lighting-project.py"), str(project_path)], check=True)
        guard_test = "CurioInstanceGuardSource.luau"
        subprocess.run(["lune", "run", str(ROOT / "tests" / guard_test), str(server), "prefound" if args.prefound else ("context" if args.context_day else ("inspection" if args.inspection else "display")), str(args.context_day or 0), "known" if args.known_history else "unknown"], cwd=ROOT, check=True)
        built = tmp / "guard.rbxlx"
        subprocess.run(["rojo", "build", str(project_path), "-o", str(built)], check=True)
        subprocess.run(["python3", str(ROOT / "tests/LightingXml.test.py"), str(built)], check=True)
        verify_place(built)
        # Never replace an existing output; link creation fails if a path already exists.
        os.link(built, output)
    print(f"Guarded Studio-only two-player place: {output}")


if __name__ == "__main__":
    main()
