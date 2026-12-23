extends Node
# Recruiting prototype (backlog S1): walk up to a survivor and HOLD the interact key. Rules are data (rts/recruit.tres): you earn
# trust by talking (a long hold, then a cooldown) and by handing over what they need; at enough trust they join the squad
# (rts_ctl.recruit). The hint shows through the HUD prompt line. Survivors are placed rarely (survival mode), away from the start.
const Survivor := preload("res://rts/survivor.gd")
const NAMES := ["Mara", "Dev", "Ines", "Tobias", "Quill", "Nadia", "Pike", "Rosa"]
const KEYS := ["chr.squad.1", "chr.squad.2", "chr.squad.3", "chr.squad.0"]

var ctl: Node
var main: Node
var rules: Resource = preload("res://rts/recruit_rules.tres")
var survivors: Array[Node3D] = []
var _held: float = 0.0
var _near: Node3D = null
var _t: float = 0.0
var _hint_set: bool = false

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m

# Places `n` survivors on open street in a ring round the player (the Zombies/World threads can later replace this with their
# lone-NPC spawn spots: only spawn_survivor() is needed).
func spawn_rare(n: int) -> void:
	var player := main.get("player") as Node3D
	var spots: Array[Vector3] = main.get("level").call("spawn_spots", player.global_position, n, rules.get("spawn_min_dist") as float, rules.get("spawn_max_dist") as float, 1.0, 20.0)
	for i in mini(n, spots.size()): spawn_survivor(spots[i], i)

func spawn_survivor(pos: Vector3, i: int = 0, spec: Dictionary = {}) -> Node3D:
	var s := Survivor.new(); main.add_child(s); s.global_position = pos + Vector3(0, 0.2, 0)
	var wary: float = spec.get("wariness", randf_range(rules.get("wariness_min") as float, rules.get("wariness_max") as float))
	s.rules = rules
	s.setup_survivor(main, spec.get("art_key", KEYS[i % KEYS.size()]) as String, spec.get("name", NAMES[(i + randi()) % NAMES.size()]) as String, wary)
	if spec.has("trust"): s.set("trust", float(spec.trust)); s.set("gifted", bool(spec.get("gifted", false)))
	survivors.append(s)
	return s

# Save/load: who is still waiting out there, how far along they are (rts/rts.gd to_data/from_data carries it).
func to_data() -> Array:
	var out: Array = []
	for s in survivors:
		if not _alive(s): continue
		var p: Vector3 = (s as Node3D).global_position
		out.append({"name": s.get("survivor_name"), "art_key": s.get("art_key"), "pos": [p.x, p.y, p.z], "trust": s.get("trust"), "gifted": s.get("gifted"), "wariness": s.get("wariness")})
	return out

func from_data(rows: Array) -> void:
	for s in survivors: if _alive(s): s.queue_free()
	survivors.clear()
	for r: Variant in rows:
		var d := r as Dictionary; var a: Array = d.get("pos", [0, 0, 0])
		spawn_survivor(Vector3(float(a[0]), float(a[1]), float(a[2])), 0, d)

func _alive(s: Variant) -> bool: return s != null and is_instance_valid(s)

# One conversation: trust up (more with a wary survivor, less) unless they are cooling off. Returns a short result for the toast.
func talk(s: Node3D) -> String:
	if (s.get("cooldown") as float) > 0.0: s.call("gesture", "refuse"); return "%s doesn't want to talk yet." % s.get("survivor_name")
	s.call("gesture", "nod"); _player_gesture("beckon")
	s.set("trust", (s.get("trust") as float) + (rules.get("trust_per_talk") as float) * (s.get("wariness") as float))
	s.set("cooldown", rules.get("talk_cooldown") as float)
	return _check_join(s, "%s listens. Trust %d/%d." % [s.get("survivor_name"), int(s.get("trust")), int(rules.get("trust_to_join"))])

# Hand over what they need (once): a gift earns a lot of trust. Needs the item in the player's inventory.
func gift(s: Node3D) -> String:
	if s.get("gifted") as bool: return "%s has what they need from you." % s.get("survivor_name")
	var inv: Object = main.get("player_inv")
	var id: String = rules.get("need_item") as String; var n: int = rules.get("need_count") as int
	if inv == null or (inv.call("count", id) as int) < n: return "%s needs %d %s." % [s.get("survivor_name"), n, id]
	var left := n
	var slots := inv.get("slots") as Array
	var i := slots.size() - 1
	while i >= 0 and left > 0:
		if slots[i]["id"] == id: left -= inv.call("remove_at", i, left) as int
		i -= 1
	s.set("gifted", true); s.call("gesture", "nod")
	s.set("trust", (s.get("trust") as float) + (rules.get("gift_trust") as float) * (s.get("wariness") as float))
	return _check_join(s, "%s takes the %s. Trust %d/%d." % [s.get("survivor_name"), id, int(s.get("trust")), int(rules.get("trust_to_join"))])

func _check_join(s: Node3D, msg: String) -> String:
	if (s.get("trust") as float) < (rules.get("trust_to_join") as float): return msg
	ctl.call("recruit", {"name": s.get("survivor_name"), "art_key": s.get("art_key"), "pos": s.global_position + Vector3(1.0, 0.0, 1.0)})
	survivors.erase(s); s.queue_free()
	return "%s joins you." % s.get("survivor_name")

func _player_gesture(key: String) -> void:
	var p: Object = main.get("player")
	if p != null and p.has_method("gesture"): p.call("gesture", key)

func _say(text: String) -> void:
	var ui: Object = main.get("hud_ui")
	if ui != null and text != "": ui.call("toast", text, 3.5)

# While the talk box is up it owns the conversation: no new hold, no prompt; walking away, dying or switching to the RTS view closes it.
func _dialogue_open() -> bool:
	var dlg: Node = main.get("dialogue_ui")
	if dlg == null or not (dlg.call("is_open") as bool): return false
	var player := main.get("player") as Node3D
	var gone := _near != null and _alive(_near) and player != null and player.global_position.distance_to(_near.global_position) > (rules.get("talk_range") as float) * 2.0
	if (main.get("rts") as bool) or player == null or (player.get("dead") as bool) or gone: dlg.call("close"); return false
	return true

func _process(dt: float) -> void:
	if _dialogue_open(): _held = 0.0; _clear_hint(); return
	if survivors.is_empty(): return
	_t -= dt
	for s in survivors: if _alive(s): s.set("trust", maxf((s.get("trust") as float) - (rules.get("decay_per_minute") as float) / 60.0 * dt, 0.0))
	var player := main.get("player") as Node3D
	if player == null or (main.get("rts") as bool) or (player.get("dead") as bool): _clear_hint(); _held = 0.0; return
	if _t <= 0.0:                                                    # who is close: 10 times a second is plenty
		_t = 0.1
		_near = null
		var best: float = rules.get("talk_range") as float
		for s in survivors:
			if not _alive(s): continue
			var d := (s as Node3D).global_position.distance_to(player.global_position)
			if d < best: best = d; _near = s
		var ui: Object = main.get("hud_ui")
		if _near != null and ui != null:
			var need := "%s x%d" % [rules.get("need_item"), rules.get("need_count")]
			ui.call("prompt", "Hold [E]: talk to %s (trust %d/%d)%s" % [_near.get("survivor_name"), int(_near.get("trust")), int(rules.get("trust_to_join")), "" if _near.get("gifted") else "   - needs %s" % need]); _hint_set = true
		else: _clear_hint()
	if _near == null or not _alive(_near): _held = 0.0; return
	if Input.is_action_pressed("interact"):
		_held += dt
		if _held >= (rules.get("hold_seconds") as float):
			_held = 0.0
			var near := _near
			var dlg: Node = main.get("dialogue_ui")
			if dlg != null: _clear_hint(); dlg.call("open_survivor", self, near)          # the talk box (ui/dialogue.gd): join / give / leave
			else: _say(talk(near))
	else: _held = 0.0

func _clear_hint() -> void:
	if _hint_set:
		var ui: Object = main.get("hud_ui")
		if ui != null: ui.call("prompt", "")
		_hint_set = false
