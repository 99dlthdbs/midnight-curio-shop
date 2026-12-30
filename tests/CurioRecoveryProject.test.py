#!/usr/bin/env python3
"""Recovery must differ from the active project only by its selected server and transition module."""
import copy
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
active = json.loads((root / "three-day.project.json").read_text(encoding="utf-8"))
recovery = json.loads((root / "recovery.project.json").read_text(encoding="utf-8"))
assert active["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/CurioThreeDayServer.server.luau"
assert recovery["tree"]["ServerScriptService"]["CurioServer"]["$path"] == "src/server/CurioRecoveryServer.server.luau"
assert recovery["tree"]["ReplicatedStorage"]["CurioRecoveryProgress"]["$path"] == "src/server/CurioRecoveryProgress.luau"
normal = copy.deepcopy(recovery)
normal["tree"]["ServerScriptService"]["CurioServer"] = copy.deepcopy(active["tree"]["ServerScriptService"]["CurioServer"])
del normal["tree"]["ReplicatedStorage"]["CurioRecoveryProgress"]
assert normal == active, "Recovery place has unrelated project changes"
print("Recovery project server and shared scene verified")
