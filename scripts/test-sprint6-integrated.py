#!/usr/bin/env python3
"""Check the serialized private candidate and run its real source with doubles."""
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

names = {"Active", "Recovery", "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "ThreeDayLauncher", "PaperLanternModel"}
sources = {}
for node in ET.parse(Path(sys.argv[1])).iter("Item"):
    if node.get("class") not in ("Script", "LocalScript", "ModuleScript"):
        continue
    props = node.find("Properties")
    name = props.find("string[@name='Name']").text
    if name in names:
        if name in sources:
            raise ValueError("Duplicate private candidate name: " + name)
        sources[name] = next(x.text for x in props if x.get("name") == "Source")
if set(sources) != names:
    raise ValueError("Missing private candidate sources")
with tempfile.TemporaryDirectory() as directory:
    paths = {}
    for name, source in sources.items():
        path = Path(directory) / (name + ".luau")
        path.write_text(source)
        paths[name] = str(path)
    for mode in ("Active", "Recovery"):
        args = [paths[name] for name in (mode, "Sprint6LanternTemplate", "Sprint6LegacyTemplate", "ThreeDayLauncher")]
        subprocess.run(["lune", "run", "tests/CurioSprint6ThreeDayServer.test.luau", *args], check=True)
        subprocess.run(["lune", "run", "tests/CurioSprint6ContextDisclosure.test.luau", *args[:2]], check=True)
    subprocess.run(["lune", "run", "tests/CurioSprint6ExhibitionUi.test.luau", paths["Sprint6LegacyTemplate"]], check=True)
    subprocess.run(["lune", "run", "tests/CurioSprint6PaperModel.test.luau", paths["PaperLanternModel"]], check=True)
