#!/bin/bash
# One-time setup in a fresh checkout or cloud session: Godot 4.6.2, the Synty link, first import.
set -e
cd "$(dirname "$0")"
[ -L Assets ] && rm Assets      # old layout: one link to the Apocalypse pack
mkdir -p Assets/Synty
[ -e Assets/Synty/PolygonApocalypse ] || ln -s ../../../synty/apocalypse-godot/Assets/Synty/PolygonApocalypse Assets/Synty/PolygonApocalypse
[ -e Assets/Synty/PolygonMilitary ] || { [ -d ../synty/military-godot ] && ./tools/slice_military.sh; } || true      # a slice (copy), not a link: importing through a link rewrites the pack's own mesh files
[ -e Assets/PolygonTown ] || { [ -d ../synty/town-godot ] && ./tools/slice_town.sh; } || true      # the Town map (a region), sliced like the Military pack
[ -e Assets/PolygonPrison ] || { [ -d ../synty/prison-map-fbx ] && ./tools/slice_kit.sh ../synty/prison-map-fbx/SourceFiles Assets/PolygonPrison; } || true      # the Prison kit (a generated region, world/kit_region.gd)
[ -e CityZombies ] || ln -s ../synty/city-zombies-fbx CityZombies
[ -e BossZombies ] || ln -s ../synty/boss-zombies-fbx BossZombies
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
if [ ! -x "$G" ]; then
  mkdir -p "$HOME/godot462"
  curl -sL -o "$HOME/godot462/g.zip" https://github.com/godotengine/godot/releases/download/4.6.2-stable/Godot_v4.6.2-stable_linux.x86_64.zip
  unzip -qo "$HOME/godot462/g.zip" -d "$HOME/godot462"
fi
"$G" --headless --import --path . >/dev/null 2>&1 || true
echo "Godot ready: $G"
