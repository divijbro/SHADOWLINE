#!/bin/bash
# Measures the built app: frame time, load time, video memory and peak process memory for each preset.
# One preset at a time, so runs do not disturb each other. Usage: benchmark.sh [preset:renderer ...]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP="${APP:-$ROOT/Mac/Build/output/app/SHADOWLINE.app/Contents/MacOS/SHADOWLINE}"
OUT="$ROOT/Mac/Build/output/bench"; mkdir -p "$OUT"
[ $# -gt 0 ] || set -- mobile_low:gl_compatibility mobile_low:mobile mobile_high:mobile desktop_low:forward_plus \
  desktop_medium:forward_plus desktop_high:forward_plus desktop_ultra:forward_plus
pmset -g batt | head -1
for RUN in "$@"; do
  P="${RUN%%:*}"; M="${RUN##*:}"
  /usr/bin/time -l "$APP" --windowed --disable-vsync --resolution "${SIZE:-1920x1080}" --rendering-method "$M" \
    -- --tool=bench --windowed --no-vsync --fps=0 --preset="$P" --out="$OUT/${P}_$M.json" > "$OUT/${P}_$M.log" 2>&1 || true
  PEAK=$(awk '/peak memory footprint/ {printf "%d", $1/1048576}' "$OUT/${P}_$M.log")
  echo "$(grep '^BENCH' "$OUT/${P}_$M.log" || echo "BENCH $P $M did not finish")  peak memory ${PEAK} MB"
done
