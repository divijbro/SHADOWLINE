#!/bin/bash
# Previews the Windows interface on a Mac, using the shared game.
set -euo pipefail
source "$(dirname "$0")/../../Mac/Build/common.sh"
python3 "$GAME/tools/platforms.py" sync
exec "$GODOT" --path "$GAME" --resolution 1600x900 -- --windowed --platform=windows "$@"
