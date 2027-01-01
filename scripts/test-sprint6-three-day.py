#!/usr/bin/env python3
import subprocess, sys, tempfile, xml.etree.ElementTree as ET
from pathlib import Path
nodes={}
for node in ET.parse(Path(sys.argv[1])).iter("Item"):
 if node.get("class") not in ("Script","LocalScript","ModuleScript"): continue
 props=node.find("Properties")
 name=props.find("string[@name='Name']").text
 if name in ("CurioServer","Sprint6LanternTemplate","Sprint6LegacyTemplate","ThreeDayLauncher","PaperLanternModel"):
  nodes[name]=next(x.text for x in props if x.get("name")=="Source")
expected={"CurioServer","Sprint6LanternTemplate","Sprint6LegacyTemplate","ThreeDayLauncher","PaperLanternModel"}
if set(nodes)!=expected: raise ValueError("unexpected scripts: "+repr(set(nodes)))
with tempfile.TemporaryDirectory() as d:
 paths=[]
 for name in ("CurioServer","Sprint6LanternTemplate","Sprint6LegacyTemplate","ThreeDayLauncher","PaperLanternModel"):
  path=Path(d)/(name+".luau");path.write_text(nodes[name]);paths.append(str(path))
 subprocess.run(["lune","run","tests/CurioSprint6ThreeDayServer.test.luau",*paths[:4]],check=True)
 subprocess.run(["lune","run","tests/CurioSprint6ExhibitionUi.test.luau",paths[2]],check=True)
 subprocess.run(["lune","run","tests/CurioSprint6PaperModel.test.luau",paths[4]],check=True)
 subprocess.run(["lune","run","tests/CurioSprint6ContextDisclosure.test.luau",*paths[:2]],check=True)
