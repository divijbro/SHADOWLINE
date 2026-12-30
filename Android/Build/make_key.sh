#!/bin/bash
# Creates the APK signing key once, outside the repository. Every later update needs this same key.
set -euo pipefail
DIR="${SHADOWLINE_SIGNING:-$HOME/SHADOWLINE-signing}"
[ -e "$DIR/shadowline.keystore" ] && { echo "Key already exists in $DIR"; exit 0; }
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
umask 077
mkdir -p "$DIR"
openssl rand -hex 24 > "$DIR/password.txt"
"$JAVA_HOME/bin/keytool" -genkeypair -keystore "$DIR/shadowline.keystore" -storetype PKCS12 -alias shadowline \
  -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=SHADOWLINE" \
  -storepass:file "$DIR/password.txt" -keypass:file "$DIR/password.txt" 2>/dev/null
echo "Key created in $DIR. Back this folder up, and never upload it."
