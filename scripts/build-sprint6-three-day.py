#!/usr/bin/env python3
"""Build a separate Studio-only in-memory active or recovery fixture."""
import argparse
import copy
import importlib.util
import json
import os
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("guard", ROOT / "scripts/build-instance-studio-guard.py")
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)


def once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("unexpected fixture anchor: " + old[:80])
    return source.replace(old, new, 1)


def server_source(source):
    source = once(source, 'local DataStoreService = game:GetService("DataStoreService")\n', 'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    source = once(source, 'local RunService = game:GetService("RunService")\n\nlocal Rules', '\nlocal Rules')
    source = once(source, 'WaitForChild("CurioIssuedEnvelope")', 'WaitForChild("ReviewEnvelope")')
    source = once(source, 'local store\nif not RunService:IsStudio() then\n\tstore = DataStoreService:GetDataStore("CurioPrototypeV1")\nend\n', '')
    fixture = '''local memory = {}
local function memoryRead(key)
 if memory[key] == nil then
  local state = Rules.newState(true)
  state.itemId = "paperLantern"
  local trial = {status="active",day=1,customers=0,sales=0}
  memory[key] = assert(Envelope.encode(state,trial,Rules,nil,Envelope.freshLedger()))
 end
 return copy(memory[key])
end
local function memoryWrite(key, callback)
 local value = callback(copy(memory[key]))
 if value then memory[key] = copy(value) end
end
local function loadPlayer(player)'''
    source = once(source, 'local function loadPlayer(player)', fixture)
    source = once(source, 'if RunService:IsStudio() then\n\t\tsession.state = Rules.newState(true)\n        session.deleted = {}\n\telse', 'if true then')
    source = once(source, 'store:GetAsync("player_" .. player.UserId)', 'memoryRead("player_" .. player.UserId)')
    source = once(source, 'if not RunService:IsStudio() then\n\t\t-- Compare the exact encoded', 'if true then\n\t\t-- Compare the exact encoded')
    source = once(source, 'store:UpdateAsync("player_" .. player.UserId, function(old)', 'memoryWrite("player_" .. player.UserId, function(old)')
    source = once(source, 'storyPersisted = session.storyToken ~= nil and not RunService:IsStudio()', 'storyPersisted = session.storyToken ~= nil')
    if any(word in source for word in ("DataStoreService", "GetDataStore", "GetAsync", "UpdateAsync")):
        raise ValueError("store API remains")
    return source


def legacy_source(source):
    source = once(source, 'entry.item == "musicBox" or entry.item == "pocketWatch"', 'entry.item == "musicBox" or entry.item == "pocketWatch" or entry.item == "paperLantern"')
    source = once(source, '(entry.item == "pocketWatch" and "회중시계" or "오르골")', '(entry.item == "paperLantern" and "종이 등" or (entry.item == "pocketWatch" and "회중시계" or (entry.item == "musicBox" and "오르골" or "종류 확인 안 됨")))')
    old = '''            local item = (entry.item == "pocketWatch" and watchModel or musicModel):Clone()
            local repairTarget = item:FindFirstChild("RepairTarget")
            if repairTarget then repairTarget:Destroy() end
            item.Parent = view
            local camera = Instance.new("Camera")
            camera.FieldOfView, camera.Parent = 48, view
            local box = item:GetBoundingBox()
            camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 4.5, 7).Unit * 6.3, box.Position)
            view.CurrentCamera = camera'''
    new = '''            local original = entry.item == "pocketWatch" and watchModel or (entry.item == "musicBox" and musicModel or nil)
            local item = entry.item == "paperLantern" and require(ReplicatedStorage:WaitForChild("PaperLanternModel")).create() or (original and original:Clone())
            if item then
                local repairTarget = item:FindFirstChild("RepairTarget")
                if repairTarget then repairTarget:Destroy() end
                item.Parent = view
                local camera = Instance.new("Camera")
                camera.FieldOfView, camera.Parent = 48, view
                local box = item:GetBoundingBox()
                camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 4.5, 7).Unit * 6.3, box.Position)
                view.CurrentCamera = camera
            end'''
    source = once(source, old, new)
    source = once(source, '(entry.itemId == "pocketWatch" and "회중시계" or "오르골")', '(entry.itemId == "paperLantern" and "종이 등" or (entry.itemId == "pocketWatch" and "회중시계" or (entry.itemId == "musicBox" and "오르골" or "종류 확인 안 됨")))')
    source = once(source, 'proposal.item=="pocketWatch" and "회중시계" or "오르골"', 'proposal.item=="paperLantern" and "종이 등" or (proposal.item=="pocketWatch" and "회중시계" or (proposal.item=="musicBox" and "오르골" or "종류 확인 안 됨"))')
    source = once(source, '(record.item=="pocketWatch" and "회중시계 · " or "오르골 · ")', '(record.item=="paperLantern" and "종이 등 · " or (record.item=="pocketWatch" and "회중시계 · " or (record.item=="musicBox" and "오르골 · " or "종류 확인 안 됨 · ")))')
    return 'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n' + source


parser = argparse.ArgumentParser()
parser.add_argument("output", type=Path)
parser.add_argument("--server", choices=("active", "recovery"), default="active")
args = parser.parse_args()
output = args.output.resolve()
if output.exists() or output.suffix != ".rbxlx":
    parser.error("output must be a new .rbxlx")
with tempfile.TemporaryDirectory(prefix="curio-sprint6-linked-", dir=output.parent) as directory:
    tmp = Path(directory)
    subprocess.run(["lune", "run", "scripts/generate-sprint6-fixture.luau", str(tmp)], cwd=ROOT, check=True)
    server = tmp / "Server.server.luau"
    server.write_text(server_source((tmp / ("CurioInstanceActive.server.luau" if args.server == "active" else "CurioInstanceRecovery.server.luau")).read_text()))
    project = copy.deepcopy(json.loads((ROOT / ("instances.project.json" if args.server == "active" else "instances-recovery.project.json")).read_text()))
    guard.absolute_paths(project)
    project["tree"].pop("ServerStorage", None)  # Earlier isolated fixtures exclude dormant candidate.
    storage = project["tree"]["ReplicatedStorage"]
    for name in ("CurioRules", "CurioPersistentEnvelope", "CurioInstanceEnvelope", "CurioPendingEnvelope", "CurioPendingActions", "CurioStoryEnvelope", "CurioIssuedEnvelope"):
        storage[name]["$path"] = str(tmp / (name + ".luau"))
    storage["ReviewEnvelope"] = {"$path": str(ROOT / "review/sprint6/ReviewEnvelope.luau")}
    storage["PaperLanternModel"] = {"$path": str(ROOT / "review/sprint6/PaperLanternModel.luau")}
    project["tree"]["ServerScriptService"]["CurioServer"]["$path"] = str(server)
    scripts = project["tree"]["StarterPlayer"]["StarterPlayerScripts"]
    scripts.clear()
    legacy = tmp / "Legacy.client.luau"
    legacy.write_text(legacy_source((ROOT / "src/client/CurioInstanceClient.client.luau").read_text()))
    storage["Sprint6LegacyTemplate"] = {"$path": str(legacy)}
    storage["Sprint6LanternTemplate"] = {"$path": str(ROOT / "review/sprint6/ThreeDayLantern.client.luau")}
    scripts["ThreeDayLauncher"] = {"$path": str(ROOT / "review/sprint6/ThreeDayLauncher.client.luau")}
    scripts["Candidate"] = {"$path": str(ROOT / "review/sprint6/Candidate.luau")}
    scripts["PreviewDrag"] = {"$path": str(ROOT / "src/shared/CurioPreviewDrag.luau")}
    project_path = tmp / "linked.project.json"
    project_path.write_text(json.dumps(project, ensure_ascii=False))
    built = tmp / "linked.rbxlx"
    subprocess.run(["rojo", "build", str(project_path), "-o", str(built)], cwd=ROOT, check=True)
    runnable = []
    for item in ET.parse(built).iter("Item"):
        kind = item.get("class")
        if kind not in ("Script", "LocalScript", "ModuleScript"):
            continue
        props = item.find("Properties")
        source = next((x.text or "" for x in props if x.get("name") == "Source"), "")
        if any(word in source for word in ("DataStoreService", "GetDataStore", ":GetAsync(", ":UpdateAsync(")):
            raise ValueError("DataStore access found")
        if kind in ("Script", "LocalScript"):
            if not source.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'):
                raise ValueError("missing Studio guard")
            runnable.append(kind)
    if sorted(runnable) != ["LocalScript", "LocalScript", "LocalScript", "Script"]:
        raise ValueError("unexpected runnable scripts")
    os.link(built, output)
print("Studio-only three-day fixture:", output)
