extends Resource
# Zombie dogs and wolves (docs/design-dogs-brain.md), all data. Distances in metres, times in seconds; a regular zombie has 3 hp.
# `length` is the body length the model is scaled to (the Quaternius files are about 5 units long).
@export var kinds: Dictionary = {
	"zombie_dog": {"model": "res://enemies/dogs/Husky.gltf", "length": 1.2, "hp": 1.5, "walk": 1.4, "run": 5.5, "damage": 5.0, "sight": 25.0, "rot": Color(0.35, 0.45, 0.25, 0.45)},
	"wolf": {"model": "res://enemies/dogs/Wolf.gltf", "length": 1.55, "hp": 3.0, "walk": 1.6, "run": 6.5, "damage": 9.0, "sight": 36.0, "rot": Color(0, 0, 0, 0)},
}
@export var bite_range: float = 1.3
@export var bite_time: float = 0.8          # one bite; the damage lands half way through
@export var fov: float = 200.0
@export var feel_range: float = 5.0
@export var wander_radius: float = 8.0
@export var give_up: float = 6.0            # seconds without seeing its prey
