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
var auto: bool = false               # random weather changes (menu toggle)
var sheltered: float = 0.0           # 0..1 a roof is overhead: rain is muffled and hidden there
var bank: float = 0.0                # 0..1 drifting fog bank thickness right now (atmosphere.gd thickens fog with it)
var _auto_in: float = 120.0
var _roof_in: float = 0.0
var _t: float = 0.0
var _bolt_t: float = 0.0
var _last_wet: float = -1.0
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _rain: GPUParticles3D
var _was_still: bool = false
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
	var mesh := BoxMesh.new(); mesh.size = Vector3(0.008, 0.5, 0.008)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color = Color(0.75, 0.82, 0.95, 0.42); mat.disable_fog = false
	mesh.material = mat; _rain.draw_pass_1 = mesh
	add_child(_rain)
	_bolt = MeshInstance3D.new(); var bq := QuadMesh.new(); bq.size = Vector2(1, 1); _bolt.mesh = bq   # forked lightning bolt sprite (Synty Particle FX texture)
	_bolt_mat = StandardMaterial3D.new(); _bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _bolt_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; _bolt_mat.disable_fog = true; _bolt_mat.billboard_keep_scale = true; _bolt_mat.no_depth_test = true; _bolt_mat.render_priority = 5
	_bolt_mat.albedo_texture = load("res://atmosphere/fx/PolygonParticles_Lightning_02.png") as Texture2D; _bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt.material_override = _bolt_mat; _bolt.visible = false; _bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _bolt.extra_cull_margin = 4000.0
	add_child(_bolt)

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

func pick_weighted() -> String:        # weighted by atmosphere.tres weather_weights (mostly overcast/rain/fog)
	var ws := data.get("weather_weights") as Dictionary
	var total := 0.0
	for k: String in ws.keys(): total += ws[k] as float
	var r := _rng.randf() * total
	for k: String in ws.keys():
		r -= ws[k] as float
		if r <= 0.0: return k
	return "overcast"

func set_weather(name: String) -> void:
	if (data.get("weathers") as Dictionary).has(name): target = name

func next_weather() -> String:
	set_weather(names[(names.find(target) + 1) % names.size()]); return target

func set_quality(q: int) -> void: _quality = q

func active() -> bool:     # anything differs from clear sky right now
	return target != "clear" or float(cur["rain"]) > 0.001 or float(cur["sun"]) < 0.999 or flash > 0.001

func _process(dt: float) -> void:
	_t += dt * (atmo.call("eff_motion") as float)      # fog banks drift at the Calm setting's pace
	if auto and not get_tree().paused:
		_auto_in -= dt
		if _auto_in <= 0.0:
			var ae := data.get("auto_every") as Vector2
			_auto_in = _rng.randf_range(ae.x, ae.y)
			set_weather(pick_weighted())
	_roof_check(dt)
	var tw := (data.get("weathers") as Dictionary)[target] as Dictionary
	var rate := dt / maxf(data.get("weather_transition") as float, 0.1)
	if get_tree().paused: rate = 1000.0          # editor / capture: a bookmarked weather shows at once, not after a 25 s blend
	for k: String in tw.keys(): cur[k] = move_toward(cur[k] as float, tw[k] as float, rate * 3.0)
	wind = cur["wind"] as float
	bank = (cur["fogbank"] as float) * (0.5 + 0.5 * sin(_t * 0.07) * sin(_t * 0.031 + 1.0)) * 2.0 if cur.has("fogbank") else 0.0
	RenderingServer.global_shader_parameter_set("atmo_wind", wind)
	if atmo != null and atmo.get("ambient") != null:
		var amb := atmo.get("ambient") as Node
		amb.set("gains", {"wind": wind, "rain": (cur["rain"] as float) * (1.0 - 0.7 * sheltered), "roof": (cur["rain"] as float) * sheltered, "storm": cur["lightning"]})
	_update_rain()
	_update_lightning(dt)
	_update_wet()

func _update_rain() -> void:
	var r := cur["rain"] as float
	var qmax := (data.get("rain_by_quality") as PackedInt32Array)[clampi(_quality, 0, 2)]
	if _rain.amount != qmax: _rain.amount = qmax
	_rain.emitting = r * (1.0 - sheltered) > 0.01
	_rain.amount_ratio = clampf(r * (1.0 - sheltered), 0.02, 1.0)
	var still := get_tree().paused          # editor / capture stills: thin drops vanish in a single frame, so they are drawn heavier there
	if still: _rain.amount_ratio = clampf(_rain.amount_ratio * 2.5, 0.02, 1.0)
	if still != _was_still:                 # the particle system was frozen by the pause notification: start it again, already full
		_was_still = still; _rain.speed_scale = 1.0; _rain.preprocess = 1.0 if still else 0.0; _rain.restart()
	var bm := _rain.draw_pass_1 as BoxMesh
	var w := 0.018 if still else 0.008
	if absf(bm.size.x - w) > 0.001: bm.size = Vector3(w, 0.55 if still else 0.5, w)
	var cam := get_viewport().get_camera_3d()
	if cam != null: _rain.global_position = cam.global_position + Vector3(0, 12.0, 0)

func strike(az: float = -1.0) -> void:       # one lightning strike: flash pulses, a visible bolt, thunder a little later (storm timer, debug, tests)
	var t := 0.0
	for i in _rng.randi_range(1, 3):
		_pulses.append([t, _rng.randf_range(0.6, 1.0)]); t += _rng.randf_range(0.08, 0.22)
	_thunder.append(_rng.randf_range(0.5, 4.0))
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var a := _rng.randf() * TAU if az < 0.0 else az; var dist := maxf((atmo.get("sky_radius") as float) * 0.8, 60.0)
		var h := dist * 1.1
		_bolt.global_position = cam.global_position + Vector3(sin(a) * dist, h * 0.5 - cam.global_position.y, cos(a) * dist)
		_bolt.scale = Vector3(h * 0.26 * (1.0 if _rng.randf() < 0.5 else -1.0), h, 1.0)
		_bolt_t = 0.28

func _update_lightning(dt: float) -> void:
	var l := cur["lightning"] as float
	if l > 0.5:
		_strike_in -= dt
		if _strike_in <= 0.0:
			var ev := data.get("lightning_every") as Vector2
			_strike_in = _rng.randf_range(ev.x, ev.y)
			strike()
	flash = maxf(flash - dt * 6.0, 0.0)
	if _bolt_t > 0.0:
		_bolt_t -= dt; _bolt.visible = _bolt_t > 0.0
		_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0, clampf(_bolt_t / 0.28 * 1.4, 0.0, 1.0))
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
	var w := snappedf(cur["wet"] as float, 0.01)
	if w == _last_wet: return            # material writes are costly: only when the wetness actually changed
	_last_wet = w
	var rough := data.get("wet_roughness") as float; var dark := data.get("wet_darken") as float
	for e in _mats:
		var m := e["m"] as StandardMaterial3D
		m.roughness = lerpf(e["rough"] as float, (e["rough"] as float) * rough, w)
		m.albedo_color = (e["albedo"] as Color).lerp((e["albedo"] as Color) * dark, w)

func set_emission_scale(k: float) -> void:     # windows, neon and signs: the city materials' glow (1 = as authored)
	for e in _mats: (e["m"] as StandardMaterial3D).emission_energy_multiplier = (e["emis"] as float) * k

# A roof overhead (a ray up from the camera hits something within 14 m): the rain is hidden there and its sound muffled.
func _roof_check(dt: float) -> void:
	_roof_in -= dt
	var goal := sheltered
	if _roof_in <= 0.0:
		_roof_in = 0.25
		var cam := get_viewport().get_camera_3d()
		if cam != null and (cur["rain"] as float) > 0.01:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + Vector3(0, 14, 0))
			goal = 1.0 if not cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty() else 0.0
		else: goal = 0.0
		set_meta("roof_goal", goal)
	sheltered = move_toward(sheltered, get_meta("roof_goal", 0.0) as float, dt * 3.0)
