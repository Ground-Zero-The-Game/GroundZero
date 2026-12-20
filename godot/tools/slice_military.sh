#!/bin/bash
# Copies only what the Military people need (characters, their meshes, materials, textures) into godot/Assets, so builds stay small.
# Used by CI; locally godot/Assets/Synty/PolygonMilitary can simply be a link to the whole pack.
set -e
SRC="${1:-../synty/military-godot/Assets/Synty/PolygonMilitary}"
DST="${2:-Assets/Synty/PolygonMilitary}"
mkdir -p "$DST/Prefabs" "$DST/Models"
cp -r "$SRC/Prefabs/Characters" "$DST/Prefabs/Characters"
cp -r "$SRC/Prefabs/Weapons" "$DST/Prefabs/Weapons"      # the guns (weapons/ thread: gun.bolt and the gun.*.mil art keys)
copy_ref() {   # copy every file under res://Assets/Synty/PolygonMilitary/ that the given files name
  grep -rhoE 'res://Assets/Synty/PolygonMilitary/[^"]+' "$@" | sort -u | while read -r t; do
    rel="${t#res://Assets/Synty/PolygonMilitary/}"
    [ -f "$SRC/$rel" ] && { mkdir -p "$DST/$(dirname "$rel")"; [ -e "$DST/$rel" ] || cp "$SRC/$rel" "$DST/$rel"; }
  done
}
copy_ref "$DST/Prefabs/Characters" "$DST/Prefabs/Weapons"      # materials (and anything else) the characters name
copy_ref "$DST/Materials"               # textures those materials name
[ -d "$SRC/Models/CollisionCustom" ] && cp -r "$SRC/Models/CollisionCustom" "$DST/Models/CollisionCustom"
mkdir -p "$DST/Models/extracted"
cp "$SRC"/Models/extracted/SM_Chr_* "$SRC"/Models/extracted/SM_Char_* "$SRC"/Models/extracted/SM_Wep_* "$DST/Models/extracted/" 2>/dev/null || true      # SM_Char_Attach_* are the hats, packs and pouches
# The pack's materials name textures by UIDs from the pack's own project; here the textures get new ones, which raised ~10 "invalid UID" warnings.
# Dropping the uid on ext_resource lines makes Godot use the text path (no warning, same result).
find "$DST" \( -name '*.tres' -o -name '*.tscn' \) -exec sed -i 's#res://assets/Synty/#res://Assets/Synty/#g' {} +      # some prefabs name the folder in lower case: a case-sensitive file system (CI) cannot find it
find "$DST" \( -name '*.tres' -o -name '*.tscn' \) -exec sed -i -E 's/ uid="uid:\/\/[a-z0-9]+"( path=)/\1/' {} +
du -sh "$DST"
