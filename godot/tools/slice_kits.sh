#!/bin/bash
# Slices every generated-region kit (world/kit_region.gd) into godot/Assets/<Pack>: Prison, Police Station (more as they are added).
# Usage: tools/slice_kits.sh [synty dir (default ../synty)] [Assets dir (default Assets)]. Skips kits whose source is missing or already sliced.
S="${1:-../synty}"; A="${2:-Assets}"
cd "$(dirname "$0")/.."
kit() { [ -e "$A/$2" ] || { [ -d "$S/$1" ] && ./tools/slice_kit.sh "$S/$1/$3" "$A/$2" "${@:4}"; } || true; }
kit prison-map-fbx PolygonPrison SourceFiles
kit police-station-fbx PolygonPolice POLYGON_Police_Station_SourceFiles_v4/SourceFiles Alts/PolygonPoliceStation_Texture_01_A.png Env/PolygonPoliceStation_Road_01.png Walls_Floors/PolygonPoliceStation_Wall_Brick_01.png Walls_Floors/PolygonPoliceStation_Wall_01.png Walls_Floors/PolygonPoliceStation_Roof_01.png Walls_Floors/PolygonPoliceStation_Concrete_01.png
kit alpine-mountain-fbx PolygonAlpine . --only PolygonNatureBiomesS2_Alpine_Texture_01.png Synty_Alpine_Ground_GrassPine_01_basecolor.png Synty_Alpine_Ground_DirtPine_01_basecolor.png Snow_01.png Rock_Texture_01.png
kit nature-fbx PolygonNature . --only PolygonNature_01.png Ground_Textures/Grass.png Ground_Textures/Mud.png Ground_Textures/Sand.png Ground_Textures/Rockwall.png
