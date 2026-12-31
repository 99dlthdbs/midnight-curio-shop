#!/usr/bin/env python3
"""Build a new isolated Studio-only, memory-only review place."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parent.parent
if len(sys.argv) != 2:
    raise SystemExit("usage: build-sprint6-compass-review.py NEW_OUTPUT.rbxlx")
out = Path(sys.argv[1]).resolve()
if out.suffix != ".rbxlx" or out.exists():
    raise SystemExit("output must be a new .rbxlx file")
with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
    built = Path(tmp) / "candidate.rbxlx"
    subprocess.run(["lune", "run", "tests/CurioSprint6Compass.test.luau"], cwd=root, check=True)
    subprocess.run(["lune", "run", "tests/CurioSprint6CompassUi.test.luau"], cwd=root, check=True)
    subprocess.run(["rojo", "build", "review/sprint6-compass/review.project.json", "-o", str(built)], cwd=root, check=True)
    runnable = []
    for item in ET.parse(built).iter("Item"):
        kind = item.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        source = next((x.text or "" for x in props if x.get("name") == "Source"), "")
        if any(x in source for x in ("DataStoreService", "GetDataStore", "GetAsync", "UpdateAsync", "HttpService", "RemoteEvent", "RemoteFunction")):
            raise ValueError("network or persistence access found")
        if kind in ("Script", "LocalScript"):
            if not source.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'):
                raise ValueError("missing Studio guard")
            runnable.append(kind)
    if runnable != ["LocalScript"]:
        raise ValueError("unexpected runnable scripts")
    os.link(built, out)
print("Isolated Studio-only review:", out)
