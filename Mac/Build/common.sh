# Shared by every platform's build script. Source it; do not run it.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GAME="$ROOT/Mac/Project"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
[ -x "$GODOT" ] || { echo "Godot 4.7.2 not found. Set GODOT to its executable." >&2; exit 1; }
case "$("$GODOT" --version)" in 4.7.2.stable*) ;; *) echo "Godot 4.7.2 stable is required." >&2; exit 1;; esac

prepare() {
  python3 "$GAME/tools/platforms.py" check
  python3 "$GAME/tools/platforms.py" presets
  [ -d "$GAME/.godot/imported" ] || "$GODOT" --headless --path "$GAME" --import
}

# export_game PRESET OUTPUT: exports a release build and fails if Godot reported an error.
export_game() {
  mkdir -p "$(dirname "$2")"
  local log="$2.log"
  "$GODOT" --headless --path "$GAME" --export-release "$1" "$2" >"$log" 2>&1 || { tail -30 "$log"; exit 1; }
  if grep -E "^ERROR: .*(xport|resource file|parse)" "$log"; then echo "Export reported errors: $log" >&2; exit 1; fi
}

# Refuses a build that contains this computer's user name, a real private key or an access token.
# The engine itself contains bare "BEGIN PRIVATE KEY" markers and its own build server's paths; those are fine.
check_private() {
  if grep -rlaiF "$(id -un)" "$1" || LC_ALL=C grep -rlaE "PRIVATE KEY-----[[:space:]]*MI[A-Za-z0-9+/]{20}|github_pat_[A-Za-z0-9]{10}|gh[pousr]_[A-Za-z0-9]{30}" "$1"; then
    echo "Private data found in the files above" >&2; exit 1
  fi
  if find "$1" -name "*.keystore" -o -name "*.jks" -o -name "*.p12" -o -name "*.mobileprovision" -o -name "export_credentials.cfg" | grep .; then
    echo "Signing material found in the build" >&2; exit 1
  fi
}
