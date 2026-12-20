extends Resource
# The guns someone carries, in number-key order. Each entry is a weapon .tres.
const WeaponStats := preload("res://weapons/weapon_stats.gd")
@export var guns: Array[WeaponStats] = []
@export var switch_time: float = 0.5        # seconds to lower one gun and raise the next
@export var launch_guns: Array[WeaponStats] = []      # the locked launch set (Steam page): number keys 1, 3, 4, 5 draw these; the rest is inventory or creative only
@export var launch_melee: Array[WeaponStats] = []     # the four locked melee weapons
