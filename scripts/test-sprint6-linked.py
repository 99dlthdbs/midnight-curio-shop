#!/usr/bin/env python3
import subprocess, sys, tempfile, xml.etree.ElementTree as ET
from pathlib import Path
p=Path(sys.argv[1]); tree=ET.parse(p)
sources=[]
for node in tree.iter("Item"):
 if node.get("class")!="Script": continue
 props=node.find("Properties")
 sources.append(next(x.text for x in props if x.get("name")=="Source"))
if len(sources)!=1: raise ValueError("expected one server")
with tempfile.TemporaryDirectory() as d:
 path=Path(d)/"server.luau";path.write_text(sources[0])
 subprocess.run(["lune","run","tests/CurioSprint6LinkedServer.test.luau",str(path)],check=True)
