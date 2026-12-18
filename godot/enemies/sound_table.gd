extends Resource
# Noise table (data): how far each kind of noise carries, in metres. Anyone calls
# Horde.of(main).noise("door", pos) (the player, NPCs, props, later the colony brain). This is what zombies HEAR;
# the sounds zombies MAKE are in zombie_sounds.tres.
# rows: id -> {"loudness": metres, "kind": what it is}
@export var rows: Dictionary = {}

func loudness(id: String) -> float:
	var r: Variant = rows.get(id)
	return (r as Dictionary)["loudness"] as float if r != null else 0.0
