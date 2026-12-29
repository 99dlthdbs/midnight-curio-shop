#!/bin/sh
set -eu
if [ "$#" -ne 2 ]; then echo "Usage: $0 active|recovery OUTPUT.rbxlx" >&2; exit 2; fi
case "$1" in active) project=persistent.project.json ;; recovery) project=persistent-recovery.project.json ;; *) exit 2 ;; esac
case "$2" in *.rbxlx) ;; *) exit 2 ;; esac
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/curio-persistent.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
python3 "$root/tests/CurioPersistentProject.test.py"
python3 "$root/scripts/check-lighting-project.py" "$root/$project"
rojo build "$root/$project" -o "$tmp/place.rbxlx"
python3 "$root/tests/LightingXml.test.py" "$tmp/place.rbxlx"
cp "$tmp/place.rbxlx" "$2"
