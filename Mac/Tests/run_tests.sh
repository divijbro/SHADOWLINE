#!/bin/bash
# Runs every automated test. By default against the project; set APP to test a built app instead.
set -uo pipefail
source "$(dirname "$0")/../Build/common.sh"
LOGS="$ROOT/Mac/Build/output/tests"; mkdir -p "$LOGS"
if [ -n "${APP:-}" ]; then RUN=("$APP"); else RUN=("$GODOT" --path "$GAME"); fi
PIDS=(); NAMES=()
start() { local n="$1"; shift; "$@" > "$LOGS/$n.log" 2>&1 & PIDS+=($!); NAMES+=("$n"); }
FAILED=0
finish() {
  for I in "${!PIDS[@]}"; do
    if wait "${PIDS[$I]}"; then echo "pass  ${NAMES[$I]}"; else echo "FAIL  ${NAMES[$I]}  ($LOGS/${NAMES[$I]}.log)"; FAILED=1; fi
  done
  PIDS=(); NAMES=()
}
start profiles python3 "$GAME/tools/platforms.py" check
start unit "${RUN[@]}" --headless --fixed-fps 60 -- --tool=unit
for N in 1 2 3 4; do start "mission_$N" "${RUN[@]}" --headless --fixed-fps 60 -- --tool=playthrough --only=$N; done
start match_hall "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --seconds=90
start match_town "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --map=arena_town --seconds=90
start match_yard "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --map=arena_yard --mode=solo --seconds=90
start match_port "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --map=arena_port --seconds=90
start match_gun_game "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --mode=guns --seconds=90
start match_zones "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --map=arena_lake --mode=zones --seconds=90
start match_showdown "${RUN[@]}" --headless --fixed-fps 60 -- --tool=arena --map=arena_town --mode=rounds --seconds=150
start menus "${RUN[@]}" --headless -- --tool=menus
start online_host "${RUN[@]}" --headless -- --tool=arena --host --seconds=45 --end=36
start online_guest "${RUN[@]}" --headless -- --tool=arena --join=127.0.0.1 --seconds=60
finish
# The same over a poor connection: 60 to 90 ms each way, and 3% of messages lost.
start bad_line python3 "$GAME/tools/bad_line.py" --seconds 62
start poor_host "${RUN[@]}" --headless -- --tool=arena --host --seconds=45 --least=100
start poor_guest "${RUN[@]}" --headless -- --tool=arena --join=127.0.0.1:47900 --seconds=30 --least=100
finish
# The host leaves in the middle of a match, and one of the two others takes over.
start leaving_host "${RUN[@]}" --headless -- --tool=arena --host --leaves --seconds=28
start next_host "${RUN[@]}" --headless -- --tool=arena --join=127.0.0.1 --name=Ana --heir=Ana --wait=3
start last_guest "${RUN[@]}" --headless -- --tool=arena --join=127.0.0.1 --name=Ben --heir=Ana --wait=7 --seconds=16
finish
start render_forward_plus "${RUN[@]}" --disable-vsync --resolution 1600x900 -- --tool=render_check --expect=forward_plus --preset=desktop_high --windowed --fps=0
start render_mobile "${RUN[@]}" --disable-vsync --rendering-method mobile --resolution 1194x834 -- --tool=render_check --expect=mobile --preset=mobile_high --platform=ipad --touch --windowed --fps=0
start render_compatibility_no_audio "${RUN[@]}" --disable-vsync --rendering-method gl_compatibility --audio-driver Dummy --resolution 803x417 -- --tool=render_check --expect=gl_compatibility --safe-mode --windowed --fps=0
finish
start render_angle_portrait "${RUN[@]}" --disable-vsync --rendering-method gl_compatibility --rendering-driver opengl3_angle --resolution 640x960 -- --tool=render_check --safe-mode --windowed --fps=0
finish
[ $FAILED = 0 ] && echo "ALL TESTS PASS" || echo "SOME TESTS FAILED"
exit $FAILED
