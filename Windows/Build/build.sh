#!/bin/bash
# Builds the Windows zips (x86_64 and arm64) from a Mac or Linux machine.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
OUT="$ROOT/Windows/Build/output"
prepare
for ARCH in ${1:-x86_64 arm64}; do
  DIR="$OUT/SHADOWLINE-1.0.0-Windows-$ARCH"
  rm -rf "$DIR" "$DIR.zip"; mkdir -p "$DIR"
  export_game "Windows $ARCH" "$DIR/SHADOWLINE.exe"
  mv "$DIR/SHADOWLINE.exe.log" "$OUT/$ARCH.log"
  cp "$ROOT/Windows/Platform_Specific/"*.bat "$ROOT/Windows/Platform_Specific/READ_ME_FIRST.txt" "$ROOT/LICENSE" "$DIR/"
  file "$DIR/SHADOWLINE.exe"
  check_private "$DIR"
  (cd "$OUT" && zip -qr -X "$(basename "$DIR").zip" "$(basename "$DIR")")
  ls -lh "$DIR.zip"
done
