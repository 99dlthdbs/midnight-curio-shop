#!/usr/bin/env python3
"""Generate inactive candidate servers with real storage calls and a closed gate."""
import argparse
import difflib
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "src/server/sprint6/durable"
PREFIX = '''-- Private review candidate: the server-only policy rejects before storage.
local Policy = require(game:GetService("ServerStorage"):WaitForChild("Sprint6Candidate"):WaitForChild("ProductionPolicy"))
-- Independent fail-closed barrier until historical price validation is integrated.
local HISTORICAL_PRICE_CONTRACT_READY = false
if not HISTORICAL_PRICE_CONTRACT_READY then return end
if not Policy.allow() or not Policy.priceVersionReady() or not Policy.writerExclusionReady() then return end
'''
SELECTION = '''\t-- A future reviewed server policy may select the new item only at a
\t-- confirmed ordinary next-customer transition, never from client input.
\tif action == "next" and not currentCarry and session.trial.status == "active"
\t\tand session.state.phase == "closed" and session.state.itemId ~= nil
\t\tand nextState.phase == "waiting" then
\t\tlocal selectedOk, selected = pcall(Policy.nextItem, copy(session.state), copy(session.trial))
\t\tif not selectedOk or (selected ~= nil and selected ~= "paperLantern") then
\t\t\tsession.busy = false
\t\t\treturn {ok = false, state = copy(session.state), trial = publicTrial(session), message = "다음 물건을 확인하지 못했어요."}
\t\tend
\t\tif selected then nextState.itemId = selected end
\tend
'''


def once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("Unexpected source anchor: " + old[:80])
    return source.replace(old, new, 1)


def strip_bootstrap_gates(source):
    start = source.index("-- Separate product candidate remains closed")
    studio = source.index("-- Server-only review gate.", start)
    end = source.index("\nend\n", studio) + len("\nend\n")
    return source[:start] + source[end:]


def generate(destination):
    destination.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sprint6-durable-source-") as directory:
        tmp = Path(directory)
        subprocess.run(["lune", "run", "scripts/generate-sprint6-fixture.luau", str(tmp)], cwd=ROOT, check=True)
        for mode in ("Active", "Recovery"):
            source = strip_bootstrap_gates((tmp / ("CurioInstance" + mode + ".server.luau")).read_text())
            source = once(source, 'ReplicatedStorage:WaitForChild("CurioIssuedEnvelope")', 'ReplicatedStorage:WaitForChild("ReviewEnvelope")')
            for name in ("CurioPendingRules", "ReviewEnvelope", "CurioPendingActions", "CurioRecoveryProgress"):
                source = source.replace('ReplicatedStorage:WaitForChild("' + name + '")', 'ReplicatedStorage:WaitForChild("Sprint6Modules"):WaitForChild("' + name + '")')
            anchor = '\ttrial = copy(session.trial)\n' if mode == "Active" else '\ttrial = currentCarry and copy(session.trial) or RecoveryProgress.advance(session.trial, session.state, nextState, action)\n'
            source = once(source, anchor, SELECTION + anchor)
            (destination / ("Production" + mode + ".server.luau")).write_text(PREFIX + source)


parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
if args.check:
    with tempfile.TemporaryDirectory(prefix="sprint6-durable-check-") as directory:
        generated = Path(directory)
        generate(generated)
        expected = {p.name for p in generated.iterdir()}
        actual = {p.name for p in OUT.iterdir()} if OUT.exists() else set()
        if expected != actual:
            raise SystemExit("Durable candidate file list differs")
        for name in sorted(expected):
            before, after = (OUT / name).read_text(), (generated / name).read_text()
            if before != after:
                print("".join(difflib.unified_diff(before.splitlines(True), after.splitlines(True), fromfile=name, tofile="regenerated")))
                raise SystemExit("Durable candidate is stale")
        print("Inactive durable candidate matches existing server transitions")
else:
    generate(OUT)
