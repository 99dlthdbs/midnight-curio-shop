#!/usr/bin/env python3
"""Create a new Studio-only local review; do not overwrite existing places."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parent.parent
pins={"Lantern":"6816763a16aa8e20c6cf9eda9dabf01f105b83a87ede0e081df457645cfb177a","Cup":"6d19e01b553fda335d87a253b6126fd5e7d850105ad224f305ceddf961c92e42","Phone":"1deecc023e5e61330520f6014dcb1b998e66c1d002a47e7ffd58f47083604f72","Compass":"75e4ba4193b62d19618a716baf33a1bbf5bd566b8e53231003f3faab91ec11da"}
for name,digest in pins.items():
    if hashlib.sha256((root/"review/next-four"/(name+".luau")).read_bytes()).hexdigest()!=digest: raise ValueError("pinned candidate changed: "+name)
if len(sys.argv)!=2: raise SystemExit("usage: build-next-four-review.py NEW_OUTPUT.rbxlx")
out=Path(sys.argv[1]).resolve()
if out.suffix!=".rbxlx" or out.exists(): raise SystemExit("output must be a new .rbxlx file")
with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
    built=Path(tmp)/"review.rbxlx"
    for test in ("CurioNextFour.test.luau","CurioNextFourUi.test.luau"):
        subprocess.run(["lune","run","tests/"+test],cwd=root,check=True)
    subprocess.run(["rojo","build","review/next-four/review.project.json","-o",str(built)],cwd=root,check=True)
    runnable=[]
    for item in ET.parse(built).iter("Item"):
        kind=item.get("class")
        if kind not in ("Script","LocalScript","ModuleScript"): continue
        source=next((x.text or "" for x in item.find("Properties") if x.get("name")=="Source"),"")
        if any(x in source for x in ("DataStoreService","GetDataStore","GetAsync","UpdateAsync","HttpService","RemoteEvent","RemoteFunction")): raise ValueError("network or persistence found")
        if kind in ("Script","LocalScript"):
            if not source.startswith('local RunService = game:GetService("RunService")\nif not RunService:IsStudio() then return end\n'): raise ValueError("missing Studio guard")
            runnable.append(kind)
    if runnable != ["LocalScript"]: raise ValueError("unexpected runnable scripts")
    os.link(built,out)
print("Studio-only local review:",out)
