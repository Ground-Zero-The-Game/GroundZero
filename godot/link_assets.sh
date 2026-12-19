#!/bin/bash
# Builds godot/Assets from the private Synty packs in ../synty. Default: symlinks (local). --copy: real copies (CI).
# Also links CityZombies (zombie outfits). Layout: Assets/Synty/PolygonApocalypse (whole pack) and Assets/Synty/PolygonMilitary (only what the game uses: weapons).
set -e
cd "$(dirname "$0")"
S="$(cd .. && pwd)/synty"
if [ "$1" = "--copy" ]; then put() { mkdir -p "$(dirname "$2")"; cp -r "$1" "$2"; }; else put() { mkdir -p "$(dirname "$2")"; ln -sfn "$1" "$2"; }; fi
rm -rf Assets
mkdir -p Assets/Synty
put "$S/apocalypse-godot/Assets/Synty/PolygonApocalypse" Assets/Synty/PolygonApocalypse
if [ -d "$S/military-godot" ]; then
  M="$S/military-godot/Assets/Synty/PolygonMilitary"; D=Assets/Synty/PolygonMilitary
  put "$M/Materials/Weapons" $D/Materials/Weapons
  put "$M/Prefabs/Weapons" $D/Prefabs/Weapons
  put "$M/Textures/Weapons" $D/Textures/Weapons
  for f in "$M"/Models/extracted/SM_Wep_*.res; do put "$f" "$D/Models/extracted/$(basename "$f")"; done
fi
rm -rf CityZombies
[ -d "$S/city-zombies-fbx" ] && put "$S/city-zombies-fbx" CityZombies
true
