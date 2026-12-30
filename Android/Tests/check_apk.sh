#!/bin/bash
# Checks the APK's signature, contents and permissions. With "install", also runs it on a connected device.
set -euo pipefail
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
SDK="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
APK="$(cd "$(dirname "$0")/../Build/output" && pwd)/SHADOWLINE-1.0.1-Android.apk"
TOOLS="$(ls -d "$SDK"/build-tools/* | tail -1)"
"$TOOLS/apksigner" verify --verbose "$APK" | grep -E "^Verified using v[23] scheme.*true"
INFO="$("$TOOLS/aapt2" dump badging "$APK")"
grep -E "^package|^minSdk|^sdkVersion|^targetSdk|^native-code" <<<"$INFO"
grep -q "arm64-v8a" <<<"$INFO"
! grep -q "application-debuggable" <<<"$INFO"
echo "permissions:"; grep "uses-permission" <<<"$INFO" || echo "  none"
"$TOOLS/zipalign" -c -P 16 4 "$APK" && echo "pass  aligned for 16 KB pages"
if [ "${1:-}" = install ]; then
  "$SDK/platform-tools/adb" install -r "$APK"
  "$SDK/platform-tools/adb" shell monkey -p com.shadowline.game -c android.intent.category.LAUNCHER 1
fi
echo "pass  Android APK"
