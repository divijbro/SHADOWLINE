#!/bin/bash
# Builds SHADOWLINE.app (universal, ad-hoc signed, not notarised) and zips it.
set -euo pipefail
source "$(dirname "$0")/common.sh"
OUT="$ROOT/Mac/Build/output"
prepare
rm -rf "$OUT/app"; mkdir -p "$OUT/app"
export_game "macOS" "$OUT/export.zip"
ditto -x -k "$OUT/export.zip" "$OUT/app"
cp "$ROOT/Mac/Platform_Specific/"*.command "$OUT/app/"
cp "$ROOT/Mac/Platform_Specific/READ_ME_FIRST.txt" "$ROOT/LICENSE" "$OUT/app/"
codesign --verify --deep --strict "$OUT/app/SHADOWLINE.app"
check_private "$OUT/app"
rm -f "$OUT/SHADOWLINE-1.0.0-macOS.zip"
ditto -c -k --norsrc "$OUT/app" "$OUT/SHADOWLINE-1.0.0-macOS.zip"
rm -f "$OUT/export.zip"
ls -lh "$OUT/SHADOWLINE-1.0.0-macOS.zip"
