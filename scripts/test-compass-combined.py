#!/usr/bin/env python3
"""Run isolated modules from fixed git objects, not a server integration test."""
from pathlib import Path
import shutil
import subprocess
import tempfile
root = Path(__file__).resolve().parent.parent
pinned = {
    "review/sprint6/Candidate.luau": "669bf55f880c0d6872332bf4867e7783d3fe9849",
    "review/sprint6-cup/Candidate.luau": "c55ae11cf918333a83ca13c78786e778c63ba6e4",
    "review/sprint6-phone/Candidate.luau": "d5c8ceadea8294f0495379a585a5cbf8e07c24fe",
    "src/shared/CurioRules.luau": "b1c8ed0e753ccd3eb48fc9506a8ef4d3278afde4",
}
with tempfile.TemporaryDirectory(prefix="compass-combined-") as tmp:
    target = Path(tmp)
    for path, commit in pinned.items():
        out = target / path
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(subprocess.check_output(["git", "show", f"{commit}:{path}"], cwd=root))
    for path in ("review/sprint6-compass/Candidate.luau", "tests/CurioCompassCombined.test.luau"):
        out = target / path
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / path, out)
    subprocess.run(["lune", "run", "tests/CurioCompassCombined.test.luau"], cwd=target, check=True)
