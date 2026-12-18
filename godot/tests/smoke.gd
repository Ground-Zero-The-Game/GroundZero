extends SceneTree
# Headless smoke test: godot --headless --path godot -s res://tests/smoke.gd
# Loads the game, checks the player stands still, walks on input, stops, holds the gun, shoots,
# and that zombies exist and die. Prints "SMOKE OK" or "SMOKE FAIL: ..." (exit code 1).
var fails: Array[String] = []
var _sk: Skeleton3D
var _w: Node3D
var _hand_err: float = -1.0

# Modifier results only exist while the skeleton updates, so the hands are measured in its signal.
func _measure_hands() -> void:
	var worst := 0.0
	for pair: Array in [["Hand_R", "grip"], ["Hand_L", "support"]]:
		var hand := _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone(pair[0])).origin
		worst = maxf(worst, hand.distance_to((_w.get(pair[1]) as Node3D).global_position))
	_hand_err = worst


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func _wait(s: float) -> void:
	await create_timer(s).timeout

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _init() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	var t := 0.0
	while m.get("player") == null and t < 180.0:
		await _wait(0.5); t += 0.5
	var p := m.get("player") as CharacterBody3D
	if p == null:
		print("SMOKE FAIL: player never spawned"); quit(1); return
	await _wait(1.5)
	var p0 := p.global_position
	await _wait(1.5)
	if _flat(p0, p.global_position) > 0.2: fails.append("player drifts with no input: %.2f m" % _flat(p0, p.global_position))
	if absf(p.global_position.y - p0.y) > 0.5: fails.append("player height unstable")
	var fwd := -p.global_basis.z
	_key(KEY_W, true); await _wait(1.0)
	var ap := p.get("anim") as AnimationPlayer
	var clip := ap.current_animation
	var t1 := ap.current_animation_position
	await _wait(0.25)
	if not clip.begins_with("Run"): fails.append("walking plays '%s', not a Run clip" % clip)
	elif is_equal_approx(t1, ap.current_animation_position): fails.append("run animation is not advancing")
	await _wait(0.25); _key(KEY_W, false)
	var moved := p.global_position - p0
	var dist := _flat(p0, p.global_position)
	if dist < 2.0 or dist > 9.0: fails.append("W for 1.5 s moved %.2f m (want 2-9)" % dist)
	elif moved.normalized().dot(fwd) < 0.8: fails.append("W did not move forward")
	if p.velocity.length() > 12.0: fails.append("speed too high: %.1f" % p.velocity.length())
	await _wait(1.0)
	var p2 := p.global_position
	await _wait(1.0)
	if _flat(p2, p.global_position) > 0.2: fails.append("player keeps moving after releasing W")
	var sk := p.get("skeleton") as Skeleton3D
	var w := p.get("weapon") as Node3D
	_sk = sk; _w = w
	sk.skeleton_updated.connect(_measure_hands)
	await _wait(0.3)
	sk.skeleton_updated.disconnect(_measure_hands)
	if _hand_err < 0.0: fails.append("skeleton never updated")
	elif _hand_err > 0.06: fails.append("hands are %.2f m off the gun" % _hand_err)
	var ammo0 := w.get("ammo") as int
	p.call("fire")
	if (w.get("ammo") as int) != ammo0 - 1: fails.append("firing did not use ammo")
	var zs := m.get("zombies") as Array
	if zs.size() < 1: fails.append("no zombies spawned")
	else:
		var z := zs[0] as Node3D
		z.call("hit", 100.0, false)
		if not (z.get("dead") as bool): fails.append("zombie did not die")
	await _wait(0.5)
	if fails.is_empty(): print("SMOKE OK")
	else: print("SMOKE FAIL: ", "; ".join(fails))
	quit(0 if fails.is_empty() else 1)
