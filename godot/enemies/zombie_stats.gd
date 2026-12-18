extends "res://core/character_stats.gd"
# Zombie numbers on top of the shared character stats: where it can be hit and how much each place hurts.
# zone_mult: zone -> damage multiplier ("arm" and "leg" cover both sides).
@export var zone_mult: Dictionary = {"head": 4.0, "torso": 1.0, "arm": 0.5, "leg": 0.6}
# zone_parts: one capsule per row, [zone, bone, tip bone ("" = use reach), radius, reach].
# The capsule runs from the bone to the tip bone (or bone + reach, in the model's rest space) and follows the bone.
@export var zone_parts: Array = []
