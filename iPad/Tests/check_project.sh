#!/bin/bash
# Compiles the exported Xcode project for iPad hardware without signing, then checks the app.
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
OUT="$(cd "$(dirname "$0")/../Build/output" && pwd)"
xcodebuild -project "$OUT/SHADOWLINE-2.0.0-iPad-Xcode/SHADOWLINE.xcodeproj" -scheme SHADOWLINE -configuration Release -sdk iphoneos \
  -destination "generic/platform=iOS" -derivedDataPath "$OUT/derived_device" CODE_SIGNING_ALLOWED=NO build > "$OUT/device.log" 2>&1 \
  || { grep "error:" "$OUT/device.log" | head; exit 1; }
APP="$OUT/derived_device/Build/Products/Release-iphoneos/SHADOWLINE.app"
file "$APP/SHADOWLINE" | grep -q arm64
[ "$(/usr/libexec/PlistBuddy -c "Print :UIDeviceFamily:0" "$APP/Info.plist")" = 2 ]
[ "$(head -c 4 "$APP/SHADOWLINE.pck")" = GDPC ]
echo "pass  iPad project compiles for hardware (unsigned)"
