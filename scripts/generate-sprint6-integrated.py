#!/usr/bin/env python3
"""Regenerate the checked-in, private Studio candidate from pinned base sources."""
import argparse
import difflib
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "src/server/sprint6/generated"


def strip_bootstrap_gates(source):
    start = source.index("-- Separate product candidate remains closed")
    studio = source.index("-- Server-only review gate.", start)
    end = source.index("\nend\n", studio) + len("\nend\n")
    return source[:start] + source[end:]


def generate(destination):
    destination.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sprint6-source-") as directory:
        temporary = Path(directory)
        subprocess.run(["lune", "run", "scripts/generate-sprint6-fixture.luau", str(temporary)], cwd=ROOT, check=True)
        # Reuse the review builder's anchored transforms without invoking its CLI.
        builder = ROOT / "scripts/build-sprint6-three-day.py"
        namespace = {"__file__": str(builder), "__name__": "sprint6_builder_helpers"}
        exec(builder.read_text().split("parser = argparse.ArgumentParser()", 1)[0], namespace)
        source_names = (
            "CurioRules", "CurioProgressEnvelope", "CurioRecoveryProgress", "CurioPersistentEnvelope",
            "CurioInstanceEnvelope", "CurioPendingEnvelope", "CurioPendingActions", "CurioPendingRules",
            "CurioCarryEnvelope", "CurioEarlyCloseEnvelope", "CurioRetainedEnvelope", "CurioStoryEnvelope",
            "CurioLosslessEnvelope", "CurioDeletionEnvelope", "CurioIssuedEnvelope", "ReviewEnvelope",
        )
        for name in source_names:
            generated = temporary / (name + ".luau")
            original = ROOT / ("review/sprint6/ReviewEnvelope.luau" if name == "ReviewEnvelope" else "src/server/" + name + ".luau")
            source = generated.read_text() if generated.exists() else original.read_text()
            source = source.replace('game:GetService("ReplicatedStorage"):WaitForChild(', 'game:GetService("ReplicatedStorage"):WaitForChild("Sprint6Modules"):WaitForChild(')
            (destination / (name + ".luau")).write_text(source)
        for mode in ("Active", "Recovery"):
            source = strip_bootstrap_gates((temporary / ("CurioInstance" + mode + ".server.luau")).read_text())
            source = namespace["server_source"](source)
            for name in ("CurioPendingRules", "ReviewEnvelope", "CurioPendingActions", "CurioRecoveryProgress"):
                source = source.replace('ReplicatedStorage:WaitForChild("' + name + '")', 'ReplicatedStorage:WaitForChild("Sprint6Modules"):WaitForChild("' + name + '")')
            (destination / (mode + ".server.luau")).write_text(source)
        source = namespace["legacy_source"]((ROOT / "src/client/CurioInstanceClient.client.luau").read_text())
        (destination / "Legacy.client.luau").write_text(source)


parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
if args.check:
    with tempfile.TemporaryDirectory(prefix="sprint6-verify-") as directory:
        generated = Path(directory)
        generate(generated)
        expected = {p.name for p in generated.iterdir()}
        actual = {p.name for p in OUT.iterdir()} if OUT.exists() else set()
        if actual != expected:
            raise SystemExit("Generated candidate file list differs")
        for name in sorted(expected):
            before, after = (OUT / name).read_text(), (generated / name).read_text()
            if before != after:
                print("".join(difflib.unified_diff(before.splitlines(True), after.splitlines(True), fromfile=name, tofile="regenerated")))
                raise SystemExit("Generated candidate is stale")
        print("Private candidate sources match their review inputs")
else:
    generate(OUT)
