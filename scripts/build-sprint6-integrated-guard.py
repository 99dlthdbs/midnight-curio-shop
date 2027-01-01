#!/usr/bin/env python3
"""Build a new Studio-only default-project fixture with the private gate enabled."""
import copy
import importlib.util
import json
import os
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
import argparse

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("guard", ROOT / "scripts/build-instance-studio-guard.py")
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)

parser = argparse.ArgumentParser()
parser.add_argument("output", type=Path)
parser.add_argument("--server", choices=("active", "recovery"), default="active")
args = parser.parse_args()
output = args.output.resolve()
if output.exists() or output.suffix != ".rbxlx":
    parser.error("output must be a new .rbxlx")
with tempfile.TemporaryDirectory(prefix="sprint6-integrated-guard-", dir=output.parent) as directory:
    temporary = Path(directory)
    name = "CurioInstanceActive.server.luau" if args.server == "active" else "CurioInstanceRecovery.server.luau"
    server = guard.prepare_server((ROOT / "src/server" / name).read_text(), inspection=True, context_day=1)
    server = guard.replace_once(server, "local SPRINT6_STUDIO_PREVIEW = false", "local SPRINT6_STUDIO_PREVIEW = true")
    server_path = temporary / "Server.server.luau"
    server_path.write_text(server)
    client = temporary / "Client.client.luau"
    client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n' + (ROOT / "src/client/CurioInstanceClient.client.luau").read_text())
    project = copy.deepcopy(json.loads((ROOT / ("default.project.json" if args.server == "active" else "instances-recovery.project.json")).read_text()))
    guard.absolute_paths(project)
    # Durable review scripts contain real storage API calls and are never part
    # of a Studio-only, no-DataStore fixture, even though they are disabled.
    candidate = project["tree"]["ServerStorage"]["Sprint6Candidate"]
    candidate.pop("ProductionActive", None)
    candidate.pop("ProductionRecovery", None)
    candidate.pop("ProductAssets", None)
    project["tree"]["ServerScriptService"]["CurioServer"]["$path"] = str(server_path)
    project["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CurioClient"]["$path"] = str(client)
    project_path = temporary / "review.project.json"
    project_path.write_text(json.dumps(project, ensure_ascii=False))
    built = temporary / "review.rbxlx"
    subprocess.run(["rojo", "build", str(project_path), "-o", str(built)], cwd=ROOT, check=True)
    for item in ET.parse(built).iter("Item"):
        kind = item.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        source = next((x.text or "" for x in props if x.get("name") == "Source"), "")
        if any(word in source for word in ("DataStoreService", "GetDataStore", ":GetAsync(", ":UpdateAsync(")):
            raise ValueError("DataStore access in protected fixture")
        if kind in ("Script", "LocalScript") and not source.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'):
            raise ValueError("Missing Studio-only guard")
    os.link(built, output)
print("Studio-only integrated fixture:", output)
