#!/bin/bash
# Runs the smoke test. "fast" = flat test level (seconds); default = the real city (about a minute).
cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
if [ "$1" = "fast" ]; then export GZ_NOCITY=1; fi
timeout 600 "$G" --headless --fixed-fps 60 --path . -s res://tests/smoke.gd 2>&1 | grep -E "SMOKE|SCRIPT ERROR|Parse Error"
