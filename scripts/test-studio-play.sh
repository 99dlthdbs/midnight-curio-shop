#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
studio="/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT

rojo build "$project_dir/default.project.json" -o "$test_dir/prototype.rbxlx"
"$studio" --background --task RunScript \
  --localPlaceFile "$test_dir/prototype.rbxlx" \
  --runScriptFile "$project_dir/tests/StudioPlaytest.luau" \
  --outputFile "$test_dir/result.log" --quitAfterExecution > "$test_dir/studio.log" 2>&1
if ! grep -qx 'PLAYTEST_RESULT true PLAYTEST_PASS' "$test_dir/result.log" &&
   ! grep -q 'CreatorOutput.*CURIO_PLAYTEST_STATUS PLAYTEST_PASS' "$test_dir/studio.log"; then
  cat "$test_dir/result.log"
  exit 1
fi
echo "Studio playtest passed."
