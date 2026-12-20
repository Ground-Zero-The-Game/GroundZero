#!/bin/bash
# Copies only what the Town map (Scenes/Demo.tscn) needs, following res://Assets/PolygonTown/ references from file to file, into godot/Assets/PolygonTown.
# Never published: godot/Assets is git-ignored (Synty licence). Run by setup.sh; CI copies the slice the same way.
set -e
SRC="${1:-../synty/town-godot/Assets/PolygonTown}"
DST="${2:-Assets/PolygonTown}"
mkdir -p "$DST/Scenes"
cp "$SRC/Scenes/Demo.tscn" "$DST/Scenes/Demo.tscn"
for d in Models Materials Textures Prefabs; do [ -d "$SRC/$d" ] && mkdir -p "$DST/$d" && cp -r "$SRC/$d/." "$DST/$d/"; done      # binary .res meshes name their own materials: copy the whole folders (about 45 MB) rather than follow references
find "$DST" \( -name '*.tscn' -o -name '*.tres' \) -exec sed -i 's#res://assets/PolygonTown/#res://Assets/PolygonTown/#g' {} +      # some prefabs name the folder in lower case: a case-sensitive file system cannot find it
find "$DST" -name '*.tres' -exec sed -i -E 's/ uid="uid:\/\/[a-z0-9]+"( path=)/\1/' {} +      # the textures get new UIDs here: use the text path
du -sh "$DST"
