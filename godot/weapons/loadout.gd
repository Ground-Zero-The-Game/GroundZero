extends Resource
# The guns someone carries, in number-key order. Each entry is a weapon .tres.
const WeaponStats := preload("res://weapons/weapon_stats.gd")
@export var guns: Array[WeaponStats] = []
@export var switch_time: float = 0.5        # seconds to lower one gun and raise the next
