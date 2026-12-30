#!/usr/bin/env python3
"""Verify the default build selects the instance server, client and v13 codec."""
import copy
import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parent.parent
def project(name):
    return json.loads((root / name).read_text(encoding="utf-8"))

active = project("default.project.json")
instance = project("instances.project.json")
legacy = project("three-day.project.json")
recovery = project("instances-recovery.project.json")
assert active == instance, "default must exactly match the reviewed active instance project"
for key in ("Workspace", "Lighting"):
    assert active["tree"][key] == legacy["tree"][key], f"unexpected scene change: {key}"
server = active["tree"]["ServerScriptService"]
assert list(server) == ["CurioServer"] and server["CurioServer"]["$path"] == "src/server/CurioInstanceActive.server.luau"
assert active["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CurioClient"]["$path"] == "src/client/CurioInstanceClient.client.luau"
assert active["tree"]["ReplicatedStorage"]["CurioIssuedEnvelope"]["$path"] == "src/server/CurioIssuedEnvelope.luau"
assert legacy["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/CurioThreeDayServer.server.luau"
assert project("recovery.project.json")["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/CurioRecoveryServer.server.luau"
assert list(recovery["tree"]["ServerScriptService"]) == ["CurioServer"]
assert recovery["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/CurioInstanceRecovery.server.luau"
assert recovery["tree"]["StarterPlayer"]["StarterPlayerScripts"] == active["tree"]["StarterPlayer"]["StarterPlayerScripts"]
normal = copy.deepcopy(recovery)
normal["tree"]["ServerScriptService"]["CurioServer"] = copy.deepcopy(server["CurioServer"])
del normal["tree"]["ReplicatedStorage"]["CurioRecoveryProgress"]
assert normal == active, "instance recovery differs beyond its server and recovery module"

if len(sys.argv) > 1:
    xml = ET.parse(sys.argv[1])
    runnable = []
    modules = {}
    for item in xml.iter("Item"):
        kind = item.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        name = props.find("string[@name='Name']")
        source = next((p.text or "" for p in props if p.get("name") == "Source"), None)
        assert name is not None and source is not None
        if kind in ("Script", "LocalScript"):
            runnable.append((kind, name.text, source))
        elif name.text == "CurioIssuedEnvelope":
            modules[name.text] = source
    assert len(runnable) == 2, "unexpected runnable script in default build"
    by_kind = {(kind, name): source for kind, name, source in runnable}
    assert by_kind == {
        ("Script", "CurioServer"): (root / "src/server/CurioInstanceActive.server.luau").read_text(),
        ("LocalScript", "CurioClient"): (root / "src/client/CurioInstanceClient.client.luau").read_text(),
    }, "serialized runnable sources differ from the selected files"
    assert modules == {"CurioIssuedEnvelope": (root / "src/server/CurioIssuedEnvelope.luau").read_text()}
print("Default instance project, legacy alternatives and serialized sources verified")
