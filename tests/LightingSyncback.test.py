"""Exercise real Rojo syncback only in a disposable copy of this project."""
import copy
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parent.parent
names = ("Technology", "LightingStyle", "PrioritizeLightingQuality")


def run(*args, **kwargs):
    return subprocess.run(args, text=True, capture_output=True, **kwargs)


with tempfile.TemporaryDirectory(prefix="curio-syncback-test-") as temp:
    project = Path(temp) / "project"
    shutil.copytree(root, project, ignore=shutil.ignore_patterns(".git", "__pycache__"))
    source = project / "default.project.json"
    check = project / "scripts/check-lighting-project.py"
    build = project / "scripts/build-place.sh"
    artifact = Path(temp) / "place.rbxlx"
    initial = json.loads(source.read_text())
    assert run("python3", str(check), str(source)).returncode == 0

    # Check every missing and incorrect field, including false versus numeric zero.
    for name in names:
        for replacement in (None, 0 if name == "PrioritizeLightingQuality" else "invalid"):
            changed = copy.deepcopy(initial)
            props = changed["tree"]["Lighting"]["$properties"]
            if replacement is None:
                del props[name]
            else:
                props[name] = replacement
            source.write_text(json.dumps(changed))
            result = run("python3", str(check), str(source))
            assert result.returncode != 0 and name in result.stderr, (name, replacement, result.stderr)
    source.write_text(json.dumps(initial))
    result = run("sh", str(build), str(artifact))
    assert result.returncode == 0, result.stderr

    # Reject an invalid builder output without replacing a previous artifact.
    tree = ET.parse(artifact)
    props = tree.find('.//Item[@class="Lighting"]/Properties')
    props.remove(next(item for item in props if item.get("name") == "Technology"))
    invalid = Path(temp) / "invalid.rbxlx"
    tree.write(invalid)
    fake_bin = Path(temp) / "fake-bin"
    fake_bin.mkdir()
    fake_rojo = fake_bin / "rojo"
    fake_rojo.write_text('#!/bin/sh\ncp "$GUARD_TEST_INVALID_RBXLX" "$4"\n')
    fake_rojo.chmod(0o755)
    sentinel = b"existing output must remain unchanged"
    artifact.write_bytes(sentinel)
    env = dict(os.environ, PATH=str(fake_bin) + os.pathsep + os.environ["PATH"], GUARD_TEST_INVALID_RBXLX=str(invalid))
    result = run("sh", str(build), str(artifact), env=env)
    assert result.returncode != 0 and artifact.read_bytes() == sentinel, result.stderr

    # Rebuild a valid input for the real syncback operation below.
    result = run("sh", str(build), str(artifact))
    assert result.returncode == 0, result.stderr
    result = run("rojo", "syncback", "--non-interactive", "--input", str(artifact), str(source), cwd=project)
    assert result.returncode == 0, result.stderr
    after = json.loads(source.read_text())["tree"]["Lighting"]["$properties"]
    expected = {"Technology": "Voxel", "LightingStyle": "Soft", "PrioritizeLightingQuality": False}
    unsafe = [name for name, value in expected.items() if name not in after or type(after[name]) is not type(value) or after[name] != value]
    result = run("python3", str(check), str(source))
    assert (result.returncode != 0) == bool(unsafe), (unsafe, result.stderr)
    if unsafe:
        # A failed guarded build must leave an existing output untouched.
        sentinel = b"existing output must remain unchanged"
        artifact.write_bytes(sentinel)
        result = run("sh", str(build), str(artifact))
        assert result.returncode != 0 and artifact.read_bytes() == sentinel, result.stderr
        raw = Path(temp) / "raw.rbxlx"
        result = run("rojo", "build", str(source), "-o", str(raw), cwd=project)
        assert result.returncode == 0, result.stderr
        result = run("python3", str(project / "tests/LightingXml.test.py"), str(raw))
        assert result.returncode != 0, "unsafe raw build passed XML check"
        print("Syncback dropped or changed fields; guard and XML check rejected them:", ", ".join(unsafe))
    else:
        result = run("sh", str(build), str(artifact))
        assert result.returncode == 0, result.stderr
        print("Syncback preserved all guarded fields")
