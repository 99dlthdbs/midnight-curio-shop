#!/usr/bin/env python3
"""Exercise the disposable builder's fail-closed checks without starting Studio."""
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parent.parent
path = root / "scripts/build-studio-guard.py"
spec = importlib.util.spec_from_file_location("curio_studio_guard", path)
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)
source = (root / "src/server/CurioThreeDayServer.server.luau").read_text()
recovery_source = (root / "src/server/CurioRecoveryServer.server.luau").read_text()
for scenario in guard.SCENARIOS:
    recovery = guard.prepare_server(recovery_source, scenario)
    assert recovery.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    assert all(token not in recovery for token in ("DataStoreService", "GetDataStore", "GetAsync", "UpdateAsync"))
    protected = guard.prepare_server(source, scenario)
    assert protected.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n')
    assert all(token not in protected for token in ("DataStoreService", "GetDataStore", "GetAsync", "UpdateAsync"))
try:
    guard.prepare_server(source.replace('local DataStoreService = game:GetService("DataStoreService")', "-- removed anchor"), "cap-music")
    raise AssertionError("Missing guard anchor was accepted")
except ValueError:
    pass
with tempfile.TemporaryDirectory(prefix="curio-guard-test-") as temp:
    output = Path(temp) / "guard.rbxlx"
    subprocess.run([sys.executable, str(path), str(output), "cap-music"], cwd=root, check=True, capture_output=True)
    before = hashlib.sha256(output.read_bytes()).digest()
    repeated = subprocess.run([sys.executable, str(path), str(output), "unknown-watch"], cwd=root, capture_output=True)
    assert repeated.returncode != 0 and hashlib.sha256(output.read_bytes()).digest() == before
print("CurioStudioGuardBuild: source anchors, Studio gate and no-overwrite passed")
