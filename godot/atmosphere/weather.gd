extends Node
# Weather (thread GZ · Atmosphere). Weather is data (atmosphere.tres `weathers`): clear, overcast, light_rain, storm.
# `cur` is the blended state; atmosphere.gd reads it to dim sun, thicken fog and drain colour; this node also drives rain
# particles (follow the camera), wet surfaces, lightning flashes + thunder, and the wind value (sound + `atmo_wind` shader global).
# Hooks for other threads: `wind` (0..3, 1 = calm) and the global shader parameter `atmo_wind` (float) for foliage sway.
# Known limit: rain falls through roofs (no shelter test yet).
var data: Resource
var atmo: Node
var names: Array = []
var target: String = "clear"
var cur: Dictionary = {}
var flash: float = 0.0               # 0..1 lightning brightness right now
var wind: float = 1.0
var _rain: GPUParticles3D
var _quality: int = -1
var _strike_in: float = 6.0
var _pulses: Array = []              # pending flash pulses [seconds until, strength]
var _thunder: Array = []             # pending thunder [seconds until]
var _rng := RandomNumberGenerator.new()
var _mats: Array = []                # [{m: StandardMaterial3D, rough: float, albedo: Color}] of the city, for the wet look

func setup(d: Resource, a: Node, city: Node) -> void:
	data = d; atmo = a; _rng.randomize()
	names = (data.get("weathers") as Dictionary).keys()
	cur = ((data.get("weathers") as Dictionary)["clear"] as Dictionary).duplicate()
	if city != null: _collect_mats(city)
	if not ProjectSettings.has_setting("shader_globals/atmo_wind"):
		RenderingServer.global_shader_parameter_add("atmo_wind", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	_rain = GPUParticles3D.new(); _rain.emitting = false; _rain.local_coords = false; _rain.lifetime = 1.1
	_rain.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80)); _rain.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(18, 0.5, 18)
	pm.direction = Vector3(0.12, -1, 0.05); pm.spread = 2.0; pm.initial_velocity_min = 22.0; pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -6, 0)
	_rain.process_material = pm
	var mesh := BoxMesh.new(); mesh.size = Vector3(0.012, 0.7, 0.012)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color = Color(0.75, 0.82, 0.95, 0.35); mat.disable_fog = false
	mesh.material = mat; _rain.draw_pass_1 = mesh
	add_child(_rain)

func _collect_mats(city: Node) -> void:
	var seen := {}
	for n: Node in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var list: Array = []
		for s in mi.mesh.get_surface_count():
			list.append(mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s))
		list.append(mi.material_override)
		for m in list:
			var sm := m as StandardMaterial3D
			if sm == null or seen.has(sm.get_rid().get_id()) or sm.resource_name.begins_with("Skydome"): continue   # the sky dome is driven by atmosphere.gd
			seen[sm.get_rid().get_id()] = true
			_mats.append({"m": sm, "rough": sm.roughness, "albedo": sm.albedo_color, "emis": sm.emission_energy_multiplier})

func set_weather(name: String) -> void:
	if (data.get("weathers") as Dictionary).has(name): target = name

func next_weather() -> String:
	set_weather(names[(names.find(target) + 1) % names.size()]); return target

func set_quality(q: int) -> void: _quality = q

func active() -> bool:     # anything differs from clear sky right now
	return target != "clear" or float(cur["rain"]) > 0.001 or float(cur["sun"]) < 0.999 or flash > 0.001

func _process(dt: float) -> void:
	var tw := (data.get("weathers") as Dictionary)[target] as Dictionary
	var rate := dt / maxf(data.get("weather_transition") as float, 0.1)
	for k: String in tw.keys(): cur[k] = move_toward(cur[k] as float, tw[k] as float, rate * 3.0)
	wind = cur["wind"] as float
	RenderingServer.global_shader_parameter_set("atmo_wind", wind)
	if atmo != null and atmo.get("ambient") != null:
		var amb := atmo.get("ambient") as Node
		amb.set("gains", {"wind": wind, "rain": cur["rain"], "storm": cur["lightning"]})
	_update_rain()
	_update_lightning(dt)
	_update_wet()

func _update_rain() -> void:
	var r := cur["rain"] as float
	var qmax := (data.get("rain_by_quality") as PackedInt32Array)[clampi(_quality, 0, 2)]
	if _rain.amount != qmax: _rain.amount = qmax
	_rain.emitting = r > 0.01
	_rain.amount_ratio = clampf(r, 0.02, 1.0)
	var cam := get_viewport().get_camera_3d()
	if cam != null: _rain.global_position = cam.global_position + Vector3(0, 12.0, 0)

func _update_lightning(dt: float) -> void:
	var l := cur["lightning"] as float
	if l > 0.5:
		_strike_in -= dt
		if _strike_in <= 0.0:
			var ev := data.get("lightning_every") as Vector2
			_strike_in = _rng.randf_range(ev.x, ev.y)
			var t := 0.0
			for i in _rng.randi_range(1, 3):
				_pulses.append([t, _rng.randf_range(0.6, 1.0)]); t += _rng.randf_range(0.08, 0.22)
			_thunder.append(_rng.randf_range(0.5, 4.0))
	flash = maxf(flash - dt * 6.0, 0.0)
	for p in _pulses.duplicate():
		p[0] = (p[0] as float) - dt
		if (p[0] as float) <= 0.0: flash = maxf(flash, p[1] as float); _pulses.erase(p)
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i] = (_thunder[i] as float) - dt
		if (_thunder[i] as float) <= 0.0:
			_thunder.remove_at(i)
			var th := data.get("thunder") as Dictionary
			if atmo != null and atmo.get("ambient") != null and not th.is_empty():
				(atmo.get("ambient") as Node).call("play_global", th["files"], th["db"])

func _update_wet() -> void:
	var w := cur["wet"] as float
	var rough := data.get("wet_roughness") as float; var dark := data.get("wet_darken") as float
	for e in _mats:
		var m := e["m"] as StandardMaterial3D
		m.roughness = lerpf(e["rough"] as float, (e["rough"] as float) * rough, w)
		m.albedo_color = (e["albedo"] as Color).lerp((e["albedo"] as Color) * dark, w)

func set_emission_scale(k: float) -> void:     # windows, neon and signs: the city materials' glow (1 = as authored)
	for e in _mats: (e["m"] as StandardMaterial3D).emission_energy_multiplier = (e["emis"] as float) * k
