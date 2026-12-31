#!/usr/bin/env python3
"""Build an isolated synthetic cap-plus-quota deadlock fixture."""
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

def prepare_server(source, phase, day, customers):
    source = guard.prepare_server(source)
    start = source.index("local function loadPlayer(player)")
    stop = source.index("Players.PlayerAdded:Connect(loadPlayer)", start)
    after_purchase = '''    assert(Rules.apply(state, "observe"))
    assert(Rules.apply(state, "store"))
''' if phase == "sell" else ""
    fixture = '''local function loadPlayer(player)
    local state = Rules.newState(false)
    state.itemId = player.UserId % 2 == 0 and "pocketWatch" or "musicBox"
    assert(Rules.apply(state, "negotiate"))
    assert(Rules.apply(state, "offer", 350))
''' + after_purchase + '''    local records = {}
    for i = 1, 40 do
        table.insert(records, {id = "fixture-" .. i, item = state.itemId})
    end
    sessions[player] = {busy = false, state = state, error = nil, tokens = 5,
        lastRequest = os.clock(), trial = {status = "active", day = 1, customers = 2, sales = 2},
        exhibitionLedger = {version = 1, historyUnknown = true, types = {}, instances = {version = 1, records = records}, pending = {version = 1, daySales = 0, records = {}, earlyCloseLog = {version = 1, cycle = 0, previousUnknown = false, entries = {}}}}}
end

'''
    additions = """    local pendingRecords = {}
    for i = 1, 40 do
        table.insert(pendingRecords, {id = "pending-fixture-" .. i, ready = true, origin = state, trade = state})
    end
"""
    fixture = guard.replace_once(fixture, "    sessions[player] =", additions + "    sessions[player] =")
    fixture = guard.replace_once(fixture, "pending = {version = 1, daySales = 0, records = {}, earlyCloseLog = {version = 1, cycle = 0, previousUnknown = false, entries = {}}}", "pending = {version = 1, daySales = 0, records = pendingRecords, earlyCloseLog = {version = 1, cycle = 0, previousUnknown = false, entries = {}}}")
    fixture = guard.replace_once(fixture, "day = 1, customers = 2, sales = 2", "day = " + str(day) + ", customers = " + str(customers) + ", sales = " + str(customers))
    fixture = guard.replace_once(fixture, "daySales = 0, records = pendingRecords", "daySales = " + str(2-customers) + ", records = pendingRecords")
    source = source[:start] + fixture + source[stop:]
    # Studio normally skips production snapshot validation together with storage.
    # Restore validation only, with a synthetic previous snapshot and no writes.
    anchor = "\n\tsession.trial = trial"
    validation = """
    if not Envelope.encode(nextState, trial, Rules, nil, ledger) then
        session.busy = false
        return {ok = false, state = copy(session.state), trial = copy(session.trial), message = "이 행동을 처리할 수 없어요."}
    end
"""
    return guard.replace_once(source, anchor, validation + anchor)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--server", choices=("active", "recovery"), default="active")
    parser.add_argument("--phase", choices=("night", "sell"), default="sell")
    parser.add_argument("--day", choices=("1", "3"), default="1")
    parser.add_argument("--customers", choices=("0", "1", "2"), default="2")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix != ".rbxlx" or output.exists():
        parser.error("Output must be a new .rbxlx file")
    with tempfile.TemporaryDirectory(prefix="curio-cap-guard-", dir=output.parent) as folder:
        tmp = Path(folder)
        server = tmp / "CurioServer.server.luau"
        client = tmp / "CurioClient.client.luau"
        server_name = "CurioInstanceActive.server.luau" if args.server == "active" else "CurioInstanceRecovery.server.luau"
        project_name = "instances.project.json" if args.server == "active" else "instances-recovery.project.json"
        server.write_text(prepare_server((ROOT / "src/server" / server_name).read_text(), args.phase, int(args.day), int(args.customers)))
        client.write_text('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'
                          + (ROOT / "src/client/CurioInstanceClient.client.luau").read_text())
        project = copy.deepcopy(json.loads((ROOT / project_name).read_text()))
        guard.absolute_paths(project)
        project["tree"].pop("ServerStorage", None)  # Earlier isolated fixtures exclude dormant candidate.
        project["tree"]["ServerScriptService"]["CurioServer"]["$path"] = str(server)
        project["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CurioClient"]["$path"] = str(client)
        project_path = tmp / "guard.project.json"
        project_path.write_text(json.dumps(project, ensure_ascii=False, indent=2))
        subprocess.run(["python3", str(ROOT / "scripts/check-lighting-project.py"), str(project_path)], check=True)
        subprocess.run(["lune", "run", str(ROOT / "tests/CurioInstanceCarryGuardSource.luau"), str(server), args.phase, args.day, args.customers], cwd=ROOT, check=True)
        built = tmp / "guard.rbxlx"
        subprocess.run(["rojo", "build", str(project_path), "-o", str(built)], check=True)
        subprocess.run(["python3", str(ROOT / "tests/LightingXml.test.py"), str(built)], check=True)
        guard.verify_place(built)
        os.link(built, output)
    print(f"Guarded synthetic carry fixture {args.server}/{args.phase}: {output}")

if __name__ == "__main__":
    main()
