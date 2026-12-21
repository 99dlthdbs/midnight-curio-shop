#!/usr/bin/env python3
"""Reject missing or changed Lighting fields before building or after syncback."""
import json
import sys
from pathlib import Path

project = Path(sys.argv[1]) if len(sys.argv) == 2 else Path(__file__).resolve().parent.parent / "default.project.json"
try:
    data = json.loads(project.read_text(encoding="utf-8"))
    props = data["tree"]["Lighting"]["$properties"]
    expected = {"Technology": "Voxel", "LightingStyle": "Soft", "PrioritizeLightingQuality": False}
    for name, value in expected.items():
        if name not in props or type(props[name]) is not type(value) or props[name] != value:
            raise ValueError(f"Lighting.{name} must be explicitly set to {value!r}")
except (OSError, ValueError, KeyError, TypeError) as error:
    print(f"Lighting project check failed: {error}", file=sys.stderr)
    sys.exit(1)
print("Lighting project fields verified")
