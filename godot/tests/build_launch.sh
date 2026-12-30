#!/bin/bash
# Rebuilds the launch draft: layout first, then the defences (the layout step drops them, so never run the first alone).
# Usage: tests/build_launch.sh   (writes editor/maps/launch_draft.json)

cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
$G --headless --path . -s res://tests/build_launch_map.gd 2>&1 | grep -E "^LAUNCH (saved|generated)"      # Godot aborts at exit on leaked RIDs (harmless), so no set -e
GZ_YARD=1 $G --headless --path . -s res://tests/build_launch_defences.gd 2>&1 | grep -E "^DEFENCES"
