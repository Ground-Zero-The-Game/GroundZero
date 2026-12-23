extends Node
# Infection (docs/design-zombie-looks.md section 4): a zombie's hit infects a person; after infection_min_s..infection_max_s they turn
# (still alive: they collapse first; already dead: the body rises) and rise as a zombie in their own outfit with the zombify layer.
# Only people near the player are tracked on a 1 s timer; nothing per frame. The player is immune for now (the user has not decided).
# entries: target instance id -> {"t": seconds left, "node": the person}
var entries := {}
var _acc := 0.0
var _rise: Array = []                          # [seconds left, position, art key, outfit level] of victims lying down about to rise

static func of(host: Node) -> Node:
	var h := host.get_tree().get_first_node_in_group("infection")
	if h == null:
		h = (load("res://enemies/infection.gd") as GDScript).new(); host.add_child(h)
	return h

func _init() -> void: add_to_group("infection")

func infected(t: Node) -> bool: return entries.has(t.get_instance_id())

func infect(t: Node, secs: float = -1.0) -> void:
	if t == null or not is_instance_valid(t) or entries.has(t.get_instance_id()) or t == get_parent().get("player"): return
	var st := load("res://enemies/zombie.tres") as Resource
	if secs < 0.0: secs = randf_range(st.get("infection_min_s") as float, st.get("infection_max_s") as float)
	entries[t.get_instance_id()] = {"t": secs, "node": t}
	t.set_meta("infected", true)

func _process(dt: float) -> void:
	_acc += dt
	if _acc < 1.0 and _rise.is_empty(): return
	var step := _acc; _acc = 0.0
	for k: int in entries.keys():
		var e := entries[k] as Dictionary
		if not is_instance_valid(e["node"]): entries.erase(k); continue        # (checked before the cast: casting a freed object is an error)
		var n := e["node"] as Node3D
		e["t"] = (e["t"] as float) - step
		if (e["t"] as float) <= 0.0: entries.erase(k); _turn(n)
	for r: Array in _rise.duplicate():
		r[0] = (r[0] as float) - step
		if (r[0] as float) <= 0.0:
			_rise.erase(r)
			var z := get_parent().call("spawn_zombie_at", r[1] as Vector3, r[2] as String) as Node3D
			if z != null: z.call("zombify", r[3] as int, randf_range(0.4, 1.0))

func _turn(n: Node3D) -> void:
	var st := load("res://enemies/zombie.tres") as Resource
	if not (n.get("dead") as bool): n.call("damage", (n.get("hp") as float) + 1.0)    # collapses
	n.visible = false; n.collision_layer = 0                                  # the body is replaced by the zombie that rises where it lay
	var key := n.get_meta("art_key", "") as String
	_rise.append([st.get("rise_delay") as float, n.global_position, key, 0])

# A person died of `cause` (see rise_chance): maybe they rise later. A zombie kill (bite) goes through the infection timer instead (they are infected already).
func died(n: Node3D, cause: String) -> void:
	if n == null or not is_instance_valid(n) or n.has_meta("rise_rolled"): return
	n.set_meta("rise_rolled", true)
	var st := load("res://enemies/zombie.tres") as Resource
	if infected(n): return                                                    # the infection timer decides
	if randf() >= float((st.get("rise_chance") as Dictionary).get(cause, 0.0)): return
	var d := st.get("rise_delay_range") as Vector2
	entries[n.get_instance_id()] = {"t": randf_range(d.x, d.y), "node": n}
