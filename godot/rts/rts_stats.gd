extends Resource
# RTS tuning numbers (rts/rts.tres). Code reads these; nothing here is hard-wired in the scripts.
@export var spacing: float = 1.8              # metres between units in a formation
@export var attack_range: float = 22.0        # an attack order closes to this distance
@export var ambush_range: float = 20.0        # an ambush opens fire when an enemy comes this close
@export var chase_range: float = 30.0         # aggressive stance pursues targets up to this far
@export var post_slack: float = 2.5           # how far a unit may drift from its post before it walks back
@export var double_click_ms: int = 350
# Per-stance multipliers (data, so stealth and later stances need no new code paths). `fire` false = never shoots unless ordered.
# Only `fire` is used today; speed, noise and visibility are read by the stealth work (backlog R4).
@export var stances: Dictionary = {
	&"aggressive": {"fire": true, "speed": 1.0, "noise": 1.0, "visibility": 1.0},
	&"defensive": {"fire": true, "speed": 1.0, "noise": 1.0, "visibility": 1.0},
	&"hold_fire": {"fire": false, "speed": 1.0, "noise": 1.0, "visibility": 1.0},
	&"stealth": {"fire": false, "speed": 0.5, "noise": 0.3, "visibility": 0.4},
}
@export var avoid_radius: float = 1.1         # squad mates closer than this push each other apart
@export var avoid_speed: float = 2.2          # m/s at full overlap
@export var sight_radius: float = 32.0        # fog of war: how far a unit sees (metres)
@export var sight_feather: float = 6.0        # the soft edge of what it sees
@export var fog_cell: float = 2.0             # metres per texel of the reveal mask
@export var clear_pause: float = 0.8          # seconds a unit stops in a room to "call clear"
@export var loot_time: float = 3.0            # seconds spent searching a room
@export var hammer_time: float = 2.5          # seconds spent boarding up a room
@export var radial_hold: float = 0.35         # hold right-click this long on a building for the radial menu
# What a room gives when searched, by room tag (world/interiors.gd TAGS): [item id (ui/items.gd), min, max]. Rolled 1-3 times.
@export var loot_tables: Dictionary = {
	"kitchen": [["beans", 1, 3], ["water", 1, 2]], "dining": [["beans", 1, 2], ["water", 1, 2]],
	"bathroom": [["bandage", 1, 2], ["painkillers", 1, 1]], "medical": [["bandage", 1, 3], ["painkillers", 1, 2]],
	"bedroom": [["bandage", 1, 1], ["scrap", 1, 1]], "workshop": [["scrap", 1, 4], ["ammo_762", 1, 1]],
	"storage": [["scrap", 1, 3], ["beans", 1, 2]], "shop": [["water", 1, 2], ["beans", 1, 2], ["scrap", 1, 1]],
	"default": [["scrap", 1, 2], ["beans", 1, 1]],
}
@export var show_cover_markers: bool = false   # the blue/yellow shield icons on every cover spot while right-click is held: off (too cluttered); a debug switch
@export var starting_squad: int = 4           # squad members at the start (0 for survival mode: you begin alone and recruit; backlog S1)
@export var outpost_max: int = 10             # outpost upgrade levels
@export var roof_faded_alpha: float = 0.15    # how visible roofs and upper floors stay while your people are inside (I5)
@export var roof_fade_time: float = 0.3       # seconds a roof takes to fade in or out
@export var follow_dist: float = 8.0         # a following unit (a recruit) left this far behind the player in third person walks after them
@export var follow_close: float = 3.0        # and stops this near
@export var sound_db: float = -12.0           # volume of the RTS interface blips (select, order, cancel, build)
@export var select_pop: float = 1.45          # a freshly selected unit's ring starts this much bigger and shrinks back in 0.18 s
