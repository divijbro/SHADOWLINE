#!/bin/bash
# Checks the exported Windows zips without running them (there is no Windows machine in this setup).
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../Build/output" && pwd)"
for ARCH in x86_64 arm64; do
  Z="$OUT/SHADOWLINE-1.0.0-Windows-$ARCH.zip"; D="SHADOWLINE-1.0.0-Windows-$ARCH"
  unzip -tq "$Z" >/dev/null
  LIST="$(unzip -Z1 "$Z")"
  for F in SHADOWLINE.exe SHADOWLINE.pck "Safe Mode.bat" READ_ME_FIRST.txt LICENSE; do grep -qxF "$D/$F" <<<"$LIST" || { echo "missing $F in $ARCH"; exit 1; }; done
  WANT=$([ $ARCH = arm64 ] && echo Aarch64 || echo x86-64)
  # head and file stop reading early, which is not an error here.
  KIND="$(set +o pipefail; unzip -p "$Z" "$D/SHADOWLINE.exe" 2>/dev/null | head -c 65536 | file -)"
  [[ "$KIND" == *PE32+*"$WANT"* ]] || { echo "wrong architecture for $ARCH"; exit 1; }
  [ "$(set +o pipefail; unzip -p "$Z" "$D/SHADOWLINE.pck" 2>/dev/null | head -c 4)" = GDPC ] || { echo "damaged game data in $ARCH"; exit 1; }
  echo "pass  Windows $ARCH zip"
done
