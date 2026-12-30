#!/bin/bash
# Previews the Android interface on a Mac, using the shared game.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
python3 "$GAME/tools/platforms.py" sync
exec "$GODOT" --path "$GAME" --resolution 1560x720 --rendering-method mobile -- --windowed --platform=android --touch --preset=mobile_high "$@"
