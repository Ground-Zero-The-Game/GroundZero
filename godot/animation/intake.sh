#!/bin/bash
# One command: bake every FBX in animation/src_mixamo (and src_synty) into polygon_anims.res, then write animation/intake_report.md.
#   godot/animation/intake.sh        (from the repo root or anywhere)
# Put new Mixamo FBX files (Format FBX Binary, Skin "Without Skin", 30 fps) into godot/animation/src_mixamo/ first.
# A clip's role comes from its FILE NAME (see ROLE_RULES in clip_table.gd): "Pistol Idle.fbx" becomes "Pistol_Idle" and is the idle for pistols.
set -e
cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
"$G" --headless --import --path . >/dev/null 2>&1 || true
"$G" --headless --path . -s res://animation/bake_anims.gd 2>&1 | grep -E "baked|SCRIPT ERROR|Parse Error" || true
"$G" --headless --path . -s res://animation/intake_report.gd 2>&1 | grep -E "INTAKE|SCRIPT ERROR|Parse Error"
echo "report: godot/animation/intake_report.md"
