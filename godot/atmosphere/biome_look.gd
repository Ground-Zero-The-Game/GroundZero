class_name BiomeLook
extends Resource
# One biome's atmosphere profile (docs/design-biome-brush.md, "One biome per map"). World loads a profile for the map's biome and calls
# Atmosphere.set_biome(look). Everything here is data; a new biome is a new .tres in atmosphere/biomes/, no code.
# Values with a sentinel (< 0 or empty) leave the global atmosphere.tres value alone.
@export var id: String = "temperate"
@export var default_time: float = -1.0                 # hour the map starts at (golden hour for temperate coastal woodland)
@export var weather_weights: Dictionary = {}           # weather name -> weight; empty = keep the global table
@export var sat_mult: float = 1.0                      # colour grade, multiplied onto every time of day
@export var contrast_mult: float = 1.0
@export var exposure_mult: float = 1.0
@export var fog_tint: Color = Color(1, 1, 1, 0)        # alpha = how far the fog colour is pulled toward this (0 = not at all)
@export var fog_visibility_m: PackedFloat32Array = PackedFloat32Array()   # eye-level fog end per preset (Low, Medium, High); empty = global
@export var fog_clear_m: float = -1.0                  # fully clear around the player; < 0 = global
@export var moods: PackedStringArray = PackedStringArray()                # mood names offered for this biome; empty = all
