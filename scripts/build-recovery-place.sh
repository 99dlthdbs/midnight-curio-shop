#!/bin/sh
# Build to a temporary file so a failed check cannot replace the requested output.
set -eu
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 OUTPUT.rbxlx" >&2
    exit 2
fi
case "$1" in
    *.rbxlx) ;;
    *) echo "Output must have an .rbxlx extension" >&2; exit 2 ;;
esac
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/curio-build.XXXXXXXX")
trap 'rm -rf "$temp_dir"' EXIT HUP INT TERM
python3 "$project_dir/tests/CurioRecoveryProject.test.py"
python3 "$project_dir/scripts/check-lighting-project.py" "$project_dir/recovery.project.json"
rojo build "$project_dir/recovery.project.json" -o "$temp_dir/place.rbxlx"
python3 "$project_dir/tests/LightingXml.test.py" "$temp_dir/place.rbxlx"
cp "$temp_dir/place.rbxlx" "$1"
