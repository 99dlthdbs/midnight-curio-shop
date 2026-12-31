#!/usr/bin/env python3
"""Generate private product-path client templates from the Studio candidate."""
import argparse
import difflib
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "src/server/sprint6/product"
STUDIO_GUARD = 'local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'
INPUTS = {
    "Lantern.client.luau": "review/sprint6/ThreeDayLantern.client.luau",
    "Launcher.client.luau": "review/sprint6/ThreeDayLauncher.client.luau",
    "Legacy.client.luau": "src/server/sprint6/generated/Legacy.client.luau",
}


def generate(directory):
    directory.mkdir(parents=True, exist_ok=True)
    for output, source_path in INPUTS.items():
        source = (ROOT / source_path).read_text()
        if not source.startswith(STUDIO_GUARD):
            raise ValueError("Expected Studio guard in " + source_path)
        (directory / output).write_text(source[len(STUDIO_GUARD):])


parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
if args.check:
    with tempfile.TemporaryDirectory(prefix="sprint6-product-check-") as directory:
        expected = Path(directory)
        generate(expected)
        if not OUT.exists() or {x.name for x in OUT.iterdir()} != {x.name for x in expected.iterdir()}:
            raise SystemExit("Product template file list differs")
        for file in sorted(expected.iterdir()):
            before, after = (OUT / file.name).read_text(), file.read_text()
            if before != after:
                print("".join(difflib.unified_diff(before.splitlines(True), after.splitlines(True), fromfile=file.name, tofile="regenerated")))
                raise SystemExit("Product template is stale")
        print("Private product templates match the review clients")
else:
    generate(OUT)
