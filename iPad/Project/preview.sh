#!/bin/bash
# Previews the iPad interface on a Mac, using the shared game.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
python3 "$GAME/tools/platforms.py" sync
exec "$GODOT" --path "$GAME" --resolution 1180x820 --rendering-method mobile -- --windowed --platform=ipad --touch --preset=mobile_high "$@"
