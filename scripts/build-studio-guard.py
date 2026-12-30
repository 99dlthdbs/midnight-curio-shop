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
SCENARIOS = ("cap-music", "cap-watch", "unknown-music", "unknown-watch", "result-music", "result-watch")


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("Expected exactly one source anchor; refusing to build")
    return source.replace(old, new, 1)


def prepare_server(source, scenario, displayed="zero"):
    source = replace_once(source, 'local DataStoreService = game:GetService("DataStoreService")\n',
                          'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    source = replace_once(source, 'local RunService = game:GetService("RunService")\n\nlocal Rules', '\nlocal Rules')
    source = replace_once(source, 'local store\nif not RunService:IsStudio() then\n\tstore = DataStoreService:GetDataStore("CurioPrototypeV1")\nend\n', '')
    start = source.index('local function loadPlayer(player)')
    stop = source.index('Players.PlayerAdded:Connect(loadPlayer)', start)
    item = 'pocketWatch' if scenario.endswith('watch') else 'musicBox'
    sales = '"unknown"' if scenario.startswith('unknown') else '2'
    display_values = {"zero": "0", "one": "1", "unknown": "nil", "max": "1000000000"}
    display = display_values[displayed]
    complete = scenario.startswith('result-')
    phase = 'closed' if complete else 'inspect'
    money = '0' if complete else '1000'
    progress = '{status = \"complete\", day = 3, customers = 3, sales = 2}' if complete else f'{{status = \"active\", day = 1, customers = 2, sales = {sales}}}'
    fixture = f'''local function loadPlayer(player)
    local state = Rules.newState(false)
    state.itemId = "{item}"
    state.displayed = {display}
    state.phase, state.money = "{phase}", {money}
    sessions[player] = {{busy = false, state = state, error = nil, tokens = 5,
        lastRequest = os.clock(), trial = {progress}}}
end

'''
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
    parser.add_argument("scenario", choices=SCENARIOS)
    parser.add_argument("--displayed", choices=("zero", "one", "unknown", "max"), default="zero")
    parser.add_argument("--server", choices=("active", "recovery"), default="active")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix != ".rbxlx" or output.exists():
        parser.error("Output must be a new .rbxlx file")
    with tempfile.TemporaryDirectory(prefix="curio-studio-guard-", dir=output.parent) as tmp:
        tmp = Path(tmp)
        server = tmp / "CurioServer.server.luau"
        client = tmp / "CurioClient.client.luau"
        server.write_text(prepare_server((ROOT / ("src/server/CurioThreeDayServer.server.luau" if args.server == "active" else "src/server/CurioRecoveryServer.server.luau")).read_text(), args.scenario, args.displayed))
        client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n' + (ROOT / "src/client/CurioClient.client.luau").read_text())
        project = copy.deepcopy(json.loads((ROOT / ("three-day.project.json" if args.server == "active" else "recovery.project.json")).read_text()))
        absolute_paths(project)
        project["tree"]["ServerScriptService"]["CurioServer"]["$path"] = str(server)
        project["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CurioClient"]["$path"] = str(client)
        project_path = tmp / "guard.project.json"
        project_path.write_text(json.dumps(project, ensure_ascii=False, indent=2))
        subprocess.run(["python3", str(ROOT / "scripts/check-lighting-project.py"), str(project_path)], check=True)
        subprocess.run(["lune", "run", str(ROOT / "tests/StudioGuardSource.luau"), str(server), str(client), args.scenario, args.displayed], cwd=ROOT, check=True)
        built = tmp / "guard.rbxlx"
        subprocess.run(["rojo", "build", str(project_path), "-o", str(built)], check=True)
        subprocess.run(["python3", str(ROOT / "tests/LightingXml.test.py"), str(built)], check=True)
        verify_place(built)
        # Never replace an existing output; link creation fails if a path already exists.
        os.link(built, output)
    print(f"Guarded Studio-only {args.scenario} place: {output}")


if __name__ == "__main__":
    main()
