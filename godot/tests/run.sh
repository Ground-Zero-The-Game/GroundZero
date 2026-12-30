#!/bin/bash
# Runs the smoke test. "fast" = flat test level (seconds); default = the real city (about a minute).
# Exit code is 0 only when the run printed SMOKE OK and no script or parse error, so
# `tests/run.sh && git push` cannot push a broken build.
cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
if [ "$1" = "fast" ]; then export GZ_NOCITY=1; fi
# the smoke runs on an EMPTY launch map (editor/maps/live.json is content, not a test fixture); `tests/run.sh launch` loads the real one
if [ "$1" = "launch" ]; then if [ -f editor/maps/live.json ]; then export GZ_MAP_FILE="res://editor/maps/live.json"; else export GZ_MAP_FILE="res://editor/maps/launch_draft.json"; fi; fi      # (tests/smoke.gd itself defaults to an empty launch map, so CI and this script run the same command)
# fresh container: the pack slices (Town, Military) are copies made by setup.sh; make them here too so the region checks do not fail on a machine that never ran it
[ -e Assets/PolygonTown ] || { [ -d ../synty/town-godot ] && ./tools/slice_town.sh >/dev/null 2>&1; } || true
./tools/slice_kits.sh >/dev/null 2>&1
"$G" --headless --import --path . >/dev/null 2>&1     # picks up FBX/WAV files that arrived in a merge
if [ "$1" = "launch" ]; then timeout 400 "$G" --headless --fixed-fps 60 --path . -s res://tests/launch_perf.gd 2>&1 | grep -E "LAUNCH PERF|SCRIPT ERROR|Parse Error"; exit ${PIPESTATUS[0]}; fi
# CI parity: the workflow must call the smoke exactly like this script does
CI_CMD=$(grep -h "tests/smoke.gd" ../.github/workflows/*.yml | grep -o "godot --headless --fixed-fps 60 -s res://tests/smoke.gd" | head -1)
[ -n "$CI_CMD" ] || { echo "SMOKE FAIL: the CI workflow no longer runs 'godot --headless --fixed-fps 60 -s res://tests/smoke.gd' (tests/run.sh must match it)"; exit 1; }
OUT=$(timeout 600 "$G" --headless --fixed-fps 60 --path . -s res://tests/smoke.gd 2>&1)
echo "$OUT" | grep -E "SMOKE|SCRIPT ERROR|Parse Error"
if echo "$OUT" | grep -q "Failed to create underlying Jolt Physics body"; then echo "SMOKE FAIL: Jolt body cap hit (bodies silently missing); raise jolt_physics_3d/limits/max_bodies or merge colliders"; echo "SMOKE: NOT OK (do not push)"; exit 1; fi
if echo "$OUT" | grep -q "SMOKE OK" && ! echo "$OUT" | grep -qE "SCRIPT ERROR|Parse Error"; then exit 0; fi
echo "SMOKE: NOT OK (do not push)"
exit 1
