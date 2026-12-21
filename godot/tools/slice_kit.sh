#!/bin/bash
# Copies a Synty "SourceFiles" kit (FBX pieces + their tileable textures) into godot/Assets/<name>, for the generated kit regions (world/kit_region.gd).
# Usage: tools/slice_kit.sh <src SourceFiles dir> <dst> [more textures from sub-folders, relative to Textures/, copied flat]   e.g. ../synty/prison-map-fbx/SourceFiles Assets/PolygonPrison
# Never published: godot/Assets is git-ignored (Synty licence).
set -e
SRC="$1"; DST="$2"; shift 2
[ -d "$SRC/FBX" ] || { echo "no $SRC/FBX"; exit 0; }
mkdir -p "$DST/FBX" "$DST/Textures"
cp -r "$SRC/FBX/." "$DST/FBX/"
if [ "$1" = "--only" ]; then shift; else      # --only: copy just the listed textures (packs with hundreds of MB of textures)
  for f in "$SRC"/Textures/*.png "$SRC"/Textures/*.tga; do [ -f "$f" ] && cp "$f" "$DST/Textures/"; done
fi
for t in "$@"; do [ -f "$SRC/Textures/$t" ] && cp "$SRC/Textures/$t" "$DST/Textures/"; done
du -sh "$DST"
