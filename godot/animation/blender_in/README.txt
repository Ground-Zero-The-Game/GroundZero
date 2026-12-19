Drop the .glb you exported from Blender here (one or more files), then bake it into the game:

  godot --headless --path godot -s res://animation/import_blender.gd

It copies every animation in the file into animation/polygon_anims.res (same clip name replaces the old clip; new names are added).
See synty/blender-pack/README.md for the whole round trip.
