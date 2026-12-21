extends Node
# Fire blast (napalm / explosion look, docs/references/hordes): one big orange flash that lights the whole street, a fireball burst,
# a smoke plume, and a few burning patches that keep burning for a while. Data-driven (atmo_data `blasts`, by kind), pooled (2 slots, built on
# first use, reused), nothing runs while idle. Trigger: Atmosphere.blast(world_pos, kind). Other threads can listen to `blasted(pos, radius, kind)`
# to scatter / burn the crowd and cars; this node only draws.
signal blasted(pos: Vector3, radius: float, kind: String)
var data: Resource
var atmo: Node
var _slots: Array[Dictionary] = []     # {root, light, ball, plume, fires[], t, cfg, busy}
var _next: int = 0

func setup(d: Resource, a: Node) -> void:
	data = d; atmo = a; set_process(false)

func _build_slot() -> Dictionary:
	var fx := atmo.get("fx") as Node
	var root := Node3D.new(); add_child(root)
	var light := OmniLight3D.new(); light.shadow_enabled = false; light.light_energy = 0.0; light.omni_attenuation = 1.2; root.add_child(light)
	var ball: GPUParticles3D = fx.call("_particles", 48, 1.1, fx.get("_mat_flame"), 4.0, Vector2(6.0, 14.0), fx.call("_ramp", [Color(1.0, 0.9, 0.5, 0.0), Color(1.0, 0.55, 0.15, 0.95), Color(0.5, 0.12, 0.04, 0.0)], [0.0, 0.2, 1.0]), Vector3(0, 3.0, 0), 80.0, Vector3(0.5, 0.2, 0.5), Vector2(0.6, 1.6))
	ball.one_shot = true; ball.emitting = false; ball.explosiveness = 0.95; root.add_child(ball)
	var plume: GPUParticles3D = fx.call("_particles", 20, 9.0, fx.get("_mat_smoke"), 9.0, Vector2(3.0, 6.0), fx.call("_ramp", [Color(0.18, 0.16, 0.15, 0.0), Color(0.2, 0.18, 0.17, 0.55), Color(0.3, 0.3, 0.32, 0.0)], [0.0, 0.15, 1.0]), Vector3(0.6, 1.2, 0.2), 20.0, Vector3(1.0, 0.2, 1.0), Vector2(1.0, 2.6))
	plume.one_shot = true; plume.emitting = false; plume.explosiveness = 0.3; root.add_child(plume)
	var fires: Array = []
	for i in 6:
		var f := fx.call("_make_fire", Vector3.ZERO) as Node3D
		root.add_child(f); f.visible = false; fires.append(f)
	return {"root": root, "light": light, "ball": ball, "plume": plume, "fires": fires, "t": 0.0, "cfg": {}, "busy": false}

func blast(pos: Vector3, kind: String = "napalm") -> bool:
	var cfg := (data.get("blasts") as Dictionary).get(kind, {}) as Dictionary
	if cfg.is_empty(): return false
	var cap := int(data.get("blast_slots"))
	var slot: Dictionary = {}
	for s: Dictionary in _slots: if not (s["busy"] as bool): slot = s; break
	if slot.is_empty():
		if _slots.size() < cap: slot = _build_slot(); _slots.append(slot)
		else: slot = _slots[_next % _slots.size()]; _next += 1               # all busy: reuse the oldest
	slot["busy"] = true; slot["t"] = 0.0; slot["cfg"] = cfg
	var root := slot["root"] as Node3D; root.global_position = pos
	var light := slot["light"] as OmniLight3D
	light.position = Vector3(0, float(cfg.get("light_height", 6.0)), 0); light.omni_range = float(cfg["light_range"]); light.light_color = cfg["light_color"] as Color
	(slot["ball"] as GPUParticles3D).restart(); (slot["ball"] as GPUParticles3D).emitting = true
	(slot["plume"] as GPUParticles3D).restart(); (slot["plume"] as GPUParticles3D).emitting = true
	var rad := float(cfg["radius"]); var fires := slot["fires"] as Array
	for i in fires.size():
		var f := fires[i] as Node3D
		var on := i < int(cfg["fires"])
		f.visible = on
		if on:
			var a := float(i) / maxf(float(cfg["fires"]), 1.0) * TAU + float(i) * 1.7
			f.position = Vector3(cos(a), 0, sin(a)) * rad * (0.25 + 0.6 * fposmod(float(i) * 0.37, 1.0))
			f.scale = Vector3.ONE * float(cfg.get("fire_scale", 3.0))
			for c in f.get_children(): if c is GPUParticles3D: (c as GPUParticles3D).emitting = true
	set_process(true)
	blasted.emit(pos, rad, kind)
	return true

func _process(dt: float) -> void:
	var any := false
	for s: Dictionary in _slots:
		if not (s["busy"] as bool): continue
		var cfg := s["cfg"] as Dictionary
		s["t"] = (s["t"] as float) + dt
		var t := s["t"] as float
		var peak := float(cfg["light_energy"]); var burn := float(cfg["burn_energy"]); var fall := float(cfg["fall_time"]); var life := float(cfg["burn_time"])
		var e := peak * exp(-t / fall) + burn * (1.0 - smoothstep(life * 0.6, life, t)) * (0.85 + 0.15 * sin(t * 23.0) * sin(t * 7.3))
		(s["light"] as OmniLight3D).light_energy = e if t < life else 0.0
		if t >= life:
			s["busy"] = false
			for f: Node3D in (s["fires"] as Array):
				f.visible = false
				for c in f.get_children(): if c is GPUParticles3D: (c as GPUParticles3D).emitting = false
		else: any = true
	if not any: set_process(false)
