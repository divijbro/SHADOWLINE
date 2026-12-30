#!/bin/bash
# Builds and signs the APK. Needs JDK 17 and Android build-tools; run make_key.sh once first.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
OUT="$ROOT/Android/Build/output"
KEYS="${SHADOWLINE_SIGNING:-$HOME/SHADOWLINE-signing}"
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
export ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
[ -f "$KEYS/shadowline.keystore" ] || { echo "No signing key. Run make_key.sh." >&2; exit 1; }
prepare
# Godot reads SDK paths from its editor settings. Use a private home folder, so yours are left alone.
case "$(uname)" in
  Darwin) SUPPORT="Library/Application Support" ;;
  *) SUPPORT=".config" ;;
esac
PRIVATE_HOME="$OUT/home"
CONF="$PRIVATE_HOME/$SUPPORT"
TEMPLATES="${GODOT_TEMPLATES:-$HOME/Library/Application Support/Godot/export_templates}"
mkdir -p "$CONF/Godot"
ln -sfn "$TEMPLATES" "$CONF/Godot/export_templates"
cat > "$CONF/Godot/editor_settings-4.7.tres" <<CFG
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
CFG
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYS/shadowline.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="shadowline"
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$KEYS/password.txt")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
APK="$OUT/SHADOWLINE-1.0.0-Android.apk"
rm -f "$APK"
HOME="$PRIVATE_HOME" export_game "Android" "$APK"
SIGNER="$(ls "$ANDROID_HOME"/build-tools/*/apksigner | tail -1)"
"$SIGNER" verify --print-certs "$APK" | head -2
rm -rf "$OUT/unpacked"; mkdir -p "$OUT/unpacked"
unzip -q "$APK" -d "$OUT/unpacked"
check_private "$OUT/unpacked"
rm -rf "$OUT/unpacked"
ls -lh "$APK"
