extends SceneTree
# Scripted first/third person playthrough (bug hunt). Not part of smoke (slow): run with
#   godot --headless --fixed-fps 60 --path godot -s res://tests/playthrough.gd 2>&1 | grep -E "PT |SCRIPT ERROR|ERROR:|WARNING:"
# Walks the city, sprints, jumps, crouches, fires, melees, reloads, cycles weapons 1-5, toggles FP/TP/RTS, opens the pause menu,
# takes damage and dies. Prints "PT FAIL ..." lines for stuck states and bad values; engine errors show up in the log around them.
var m: Node
var p: CharacterBody3D
var fails: Array[String] = []
var spikes: int = 0
var worst_ms: float = 0.0
var step: String = ""

func _init() -> void:
	m = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	_run()

func _wait(s: float) -> void:
	var t := 0.0
	var last := Time.get_ticks_usec()
	while t < s:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0; last = now
		worst_ms = maxf(worst_ms, ms)
		if ms > 250.0: spikes += 1; print("PT spike ", snappedf(ms, 1.0), " ms during: ", step)
		t += float(Engine.get_process_frames() * 0) + 1.0 / 60.0

func _tap(action: String) -> void:       # press + release the action's first key through the real input path
	for ev in InputMap.action_get_events(action):
		var e := ev.duplicate() as InputEvent
		if e is InputEventKey:
			(e as InputEventKey).pressed = true; Input.parse_input_event(e); await process_frame
			(e as InputEventKey).pressed = false; Input.parse_input_event(e)
			return

func _fail(s: String) -> void:
	fails.append(s); print("PT FAIL ", s)

func _run() -> void:
	var t := 0.0
	while m.get("player") == null and t < 180.0:
		await create_timer(0.5).timeout; t += 0.5
	p = m.get("player") as CharacterBody3D
	if p == null: _fail("player never spawned"); quit(1); return
	await _wait(2.0)
	print("PT start ", p.global_position)
	var w := p.get("weapon") as Node
	if OS.has_environment("PT_FP"): p.set("fp", true)      # run the whole thing in first person
	# 1. walk four legs, sprinting, checking we actually move and are not stuck or falling out of the world
	var total := 0.0
	for leg in 4:
		step = "walk leg %d" % leg
		p.set("yaw", float(leg) * PI * 0.5)
		var from := p.global_position
		Input.action_press("move_fwd"); Input.action_press("sprint")
		await _wait(5.0)
		Input.action_release("sprint"); Input.action_release("move_fwd")
		var d := from.distance_to(p.global_position); total += d
		print("PT leg ", leg, " moved ", snappedf(d, 0.1), " m, y=", snappedf(p.global_position.y, 0.1))
		if d < 4.0: print("PT note: leg %d blocked after %.1f m at %s (a wall or a prop, not necessarily a bug)" % [leg, d, from])
		if p.global_position.y < -5.0: _fail("fell out of the world at %s" % p.global_position)
	print("PT walked ", snappedf(total, 1.0), " m")
	if total < 30.0: _fail("barely moved in 20 s of sprinting (%.1f m)" % total)
	# 2. jump, crouch
	Input.action_press("jump"); await _wait(0.3); Input.action_release("jump"); await _wait(1.0)
	Input.action_press("crouch"); await _wait(0.5)
	if not (p.get("crouch") as bool): _fail("crouch action did not crouch")
	Input.action_release("crouch"); await _wait(0.5)
	# 3. weapons 1-5: switch, fire, reload; ammo should drop on fire
	for k in 5:
		step = "equip weapon %d" % (k + 1)
		await _tap("weapon_%d" % (k + 1)); await _wait(1.2)
		step = "fire/reload weapon %d" % (k + 1)
		var a0 := w.get("ammo") as int
		p.call("fire"); await _wait(0.4)
		print("PT weapon key ", k + 1, " slot ", w.get("slot"), " ammo ", a0, " -> ", w.get("ammo"))
		await _tap("reload"); await _wait(1.5)
	# 4. melee (key 2) swings
	step = "melee"
	await _tap("weapon_2"); await _wait(1.0)
	for i in 3: p.call("fire"); await _wait(0.6)
	# 5. view toggles: FP, TP, RTS
	step = "view toggles"
	var fp0 := p.get("fp") as bool
	await _tap("view"); await _wait(0.5)
	if (p.get("fp") as bool) == fp0: _fail("view key did not toggle first/third person")
	await _tap("view"); await _wait(0.5)
	# TP camera must not sit inside geometry: ray from the head to the camera should not be blocked early
	var cam := p.get("cam") as Camera3D
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1.6, 0), cam.global_position, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty(): print("PT note: third-person camera is behind geometry at ", hit.get("collider"), " (clipping?)")
	step = "rts on"
	m.call("toggle_rts"); await _wait(1.5)
	step = "rts off"
	if not (m.get("rts") as bool): _fail("Tab did not enter the RTS view")
	m.call("toggle_rts"); await _wait(1.0)
	# 6. pause menu
	step = "pause menu"
	var pm := m.get("pause_menu") as Node
	pm.call("set_paused", true); await _wait(0.5)
	if not self.paused: _fail("pause menu did not pause")
	pm.call("set_paused", false); await _wait(0.5)
	# 7. damage and death
	step = "damage and death"
	p.call("damage", 30.0); await _wait(1.0)
	p.call("damage", 1.0e6); await _wait(2.0)
	if not (p.get("dead") as bool): _fail("player did not die from lethal damage")
	print("PT worst frame ", snappedf(worst_ms, 1.0), " ms, frames over 250 ms: ", spikes)
	print("PT DONE fails=", fails.size())
	quit(0 if fails.is_empty() else 1)
