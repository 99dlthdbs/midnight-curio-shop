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
for hidden in ("Sprint6Modules", "PaperLanternModel", "Sprint6LanternTemplate", "Sprint6LegacyTemplate"):
    assert hidden not in active["tree"]["ReplicatedStorage"], f"candidate exposed to clients: {hidden}"
assert "Sprint6Candidate" in active["tree"]["ServerStorage"]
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
    private = []
    def walk(item, path=()):
        props = item.find("Properties")
        name = props.find("string[@name='Name']") if props is not None else None
        this_path = path + ((name.text or ""),) if name is not None else path
        yield item, this_path
        for child in item.findall("Item"):
            yield from walk(child, this_path)
    items = (pair for top in xml.getroot().findall("Item") for pair in walk(top))
    for item, path in items:
        kind = item.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        name = props.find("string[@name='Name']")
        source = next((p.text or "" for p in props if p.get("name") == "Source"), None)
        assert name is not None and source is not None
        if "ServerStorage" in path and "Sprint6Candidate" in path:
            if kind == "ModuleScript" and name.text in ("ProductionPolicy", "ProductionBootstrap"):
                assert source == (root / "src/server/sprint6" / (name.text + ".luau")).read_text()
            if kind in ("Script", "LocalScript"):
                if "ProductAssets" in path:
                    assert kind == "LocalScript" and name.text in ("Lantern", "Legacy", "Launcher")
                    assert source == (root / "src/server/sprint6/product" / (name.text + ".client.luau")).read_text()
                elif name.text in ("ProductionActive", "ProductionRecovery"):
                    assert source.startswith("-- Private review candidate: the server-only policy rejects before storage.\n")
                    assert source.index("if not Policy.allow() or not Policy.priceVersionReady() or not Policy.writerExclusionReady() then return end") < source.index('game:GetService("DataStoreService")')
                    assert source == (root / "src/server/sprint6/durable" / (name.text + ".server.luau")).read_text()
                else:
                    assert source.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
                if kind == "Script":
                    assert props.find("bool[@name='Disabled']").text == "true"
                private.append((kind, name.text))
            continue
        if kind in ("Script", "LocalScript"):
            runnable.append((kind, name.text, source))
        elif name.text == "CurioIssuedEnvelope":
            modules[name.text] = source
    assert len(runnable) == 2, "unexpected runnable script in default build"
    assert sorted(private) == sorted([
        ("Script", "Active"), ("Script", "Recovery"),
        ("Script", "ProductionActive"), ("Script", "ProductionRecovery"),
        ("LocalScript", "Lantern"), ("LocalScript", "Legacy"), ("LocalScript", "Launcher"),
        ("LocalScript", "ThreeDayLauncher"), ("LocalScript", "Sprint6LanternTemplate"),
        ("LocalScript", "Sprint6LegacyTemplate"),
    ]), "unexpected private candidate scripts"
    by_kind = {(kind, name): source for kind, name, source in runnable}
    assert by_kind == {
        ("Script", "CurioServer"): (root / "src/server/CurioInstanceActive.server.luau").read_text(),
        ("LocalScript", "CurioClient"): (root / "src/client/CurioInstanceClient.client.luau").read_text(),
    }, "serialized runnable sources differ from the selected files"
    assert modules == {"CurioIssuedEnvelope": (root / "src/server/CurioIssuedEnvelope.luau").read_text()}
print("Default instance project, legacy alternatives and serialized sources verified")
