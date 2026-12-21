"""Check the actual Rojo output, including fields readers may default if absent."""
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
lighting = root.findall('./Item[@class="Lighting"]')
assert len(lighting) == 1, f"expected one Lighting service, got {len(lighting)}"
props = lighting[0].find("Properties")
assert props is not None
expected = {
    "Technology": ("token", "1"),
    "LightingStyle": ("token", "1"),
    "PrioritizeLightingQuality": ("bool", "false"),
    "Brightness": ("float", "2"),
    "ClockTime": ("float", "18"),
}
for name, value in expected.items():
    matches = [p for p in props if p.get("name") == name]
    assert len(matches) == 1, f"{name} missing or duplicated"
    assert (matches[0].tag, matches[0].text) == value, (name, matches[0].tag, matches[0].text)
for name, rgb in {"Ambient": (0.45, 0.38, 0.32), "OutdoorAmbient": (0.3, 0.26, 0.24)}.items():
    matches = [p for p in props if p.get("name") == name]
    assert len(matches) == 1 and matches[0].tag == "Color3", name
    actual = tuple(float(matches[0].findtext(c)) for c in ("R", "G", "B"))
    assert all(abs(a - b) < 1e-6 for a, b in zip(actual, rgb)), (name, actual)
print("Lighting XML fields verified")
