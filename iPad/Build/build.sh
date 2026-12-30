#!/bin/bash
# Exports the Xcode project and zips it. With "simulator", also builds an app for the iPad simulator.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
OUT="$ROOT/iPad/Build/output"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
prepare
DIR="$OUT/SHADOWLINE-1.0.0-iPad-Xcode"
rm -rf "$DIR" "$DIR.zip"; mkdir -p "$DIR"
export_game "iPad" "$DIR/SHADOWLINE.ipa"
mv "$DIR/SHADOWLINE.ipa.log" "$OUT/export.log"
cp "$ROOT/iPad/Platform_Specific/READ_ME_FIRST.txt" "$ROOT/LICENSE" "$DIR/"
[ -d "$DIR/SHADOWLINE.xcodeproj" ] || { echo "No Xcode project was exported" >&2; exit 1; }
check_private "$DIR"
(cd "$OUT" && zip -qry -X "$(basename "$DIR").zip" "$(basename "$DIR")")
ls -lh "$DIR.zip"
if [ "${1:-}" = simulator ]; then
  xcodebuild -project "$DIR/SHADOWLINE.xcodeproj" -scheme SHADOWLINE -configuration Debug -sdk iphonesimulator \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$OUT/derived" ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build > "$OUT/simulator.log" 2>&1 \
    || { grep -E "error:" "$OUT/simulator.log" | head; exit 1; }
  find "$OUT/derived/Build/Products" -name "*.app" -maxdepth 2
fi
