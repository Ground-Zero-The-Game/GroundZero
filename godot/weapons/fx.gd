extends Node3D
# Shooting effects, built from the Synty Particle FX meshes: muzzle flash, smoke, tracer, shell
# casings, impacts, and the gun sounds. Anything that fires calls into this (group "fx").
const DIR := "res://weapons/fx_src/"
const Surfaces := preload("res://weapons/surfaces.gd")
const MAX_BITS := 320
const MAX_HOLES := 60
const FADE_STEPS := 6
const VOICES := 32               # a shot is 4 layers and tails overlap in full auto
const TRACER_SPEED := 420.0      # m/s; fast enough to read as a bullet, slow enough to follow
const POOL := 24                 # streak nodes made once and reused
const QUALITY_SCALE := [0.45, 0.8, 1.0]   # Low / Medium / High: how many bits and how much glitter
const STREAK_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float bright = 1.0;
uniform vec3 core : source_color = vec3(1.0, 0.96, 0.82);
uniform vec3 rim : source_color = vec3(1.0, 0.45, 0.12);
void fragment() {
	float across = clamp(1.0 - abs(UV.x * 2.0 - 1.0), 0.0, 1.0);
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6) * smoothstep(0.0, 0.25, UV.y);   // soft head (no hard bright tip), fading tail
	ALBEDO = (core * pow(across, 4.0) * 0.5 + rim * across * 0.35) * along * bright;       // stays under 1.0 so bloom never flares it
	ALPHA = 1.0;
}
"""

class Bit:
	var node: MeshInstance3D
	var vel: Vector3
	var life: float
	var age: float = 0.0
	var gravity: float = 0.0
	var spin: Vector3 = Vector3.ZERO
	var grow: float = 0.0          # scale change per second (relative)
	var floor_y: float = -1e9      # bounce plane, used by shell casings
	var base: Vector3 = Vector3.ONE
	var drag: float = 0.0          # how fast it slows down (smoke)
	var fade: Array = []           # materials from solid to clear, stepped through over the life (smoke)
	var casing: bool = false
	var fade_i: int = -1
	var bounces: int = 0

var _bits: Array[Bit] = []
var _mesh := {}
var _mat := {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _bit_pool: Array[MeshInstance3D] = []
var _flashes: Array = []                 # live muzzle flash parts: [node, age, life, scale]
var _players3d: Array[AudioStreamPlayer3D] = []
var _next3: int = 0
var _delayed: Array = []                 # sound layers waiting for their delay: [layer, at, gain, seconds left]
var _hud: Variant = null
var _hud_looked: bool = false
var _streak_mesh: ArrayMesh
var _streaks: Array = []                  # flying streaks: [node, dir, from, dist, travelled, length]
var _free_streaks: Array[MeshInstance3D] = []
var _lights: Array = []                   # pooled impact lights: [OmniLight3D, energy]
var _scale: float = 1.0
var _scale_t: float = 0.0
var _q: int = 1
var _hit_snd: Array = []
var _whoosh: AudioStreamWAV
var _thud: AudioStreamWAV
var _holes: Array[MeshInstance3D] = []
var _fades := {}
var _solids := {}
var _shot_n: int = 0
var _tink: AudioStreamWAV
var plays: int = 0                # sounds started so far (tests read this)
var last_flash: float = 0.0        # size of the latest muzzle flash (tests read this)
var last_impact: String = ""      # surface kind of the latest impact (tests read this)

func _ready() -> void:
	add_to_group("fx")
	for n: String in ["FX_Sphere_Spikes_01", "FX_Sphere_Spikes_02", "FX_Bullet_Trail_01", "SM_Wep_Ammo_BulletLarge_01", "FX_Spark_01", "SM_GoreChunk_01", "FX_Shard_Rock_Small_01", "SM_Particle_Smoke_01", "FX_WoodChip_01", "FX_Sphere_01"]:
		var s := (load(DIR + n + ".fbx") as PackedScene).instantiate()
		var mi := s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_mesh[n] = mi.mesh; s.free()
	_mat["flash"] = _flat(Color(1.0, 0.78, 0.35), true)
	_mat["tracer"] = _flat(Color(1.0, 0.9, 0.6), true)
	_mat["spark"] = _flat(Color(1.0, 0.7, 0.25), true)
	_mat["brass"] = _flat(Color(0.75, 0.6, 0.25), false)
	_mat["flash_core"] = _flat(Color(1.0, 0.95, 0.8), true)
	_mat["hole"] = _flat(Color(0.07, 0.065, 0.06), false)
	_tink = _make_tink()
	_build_streaks()
	(_mat["brass"] as StandardMaterial3D).metallic = 0.7; (_mat["brass"] as StandardMaterial3D).roughness = 0.35   # brass catches the light
	for i in VOICES:
		var p := AudioStreamPlayer.new(); add_child(p); _players.append(p)

func _flat(c: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true; m.emission = c * 0.8; m.emission_energy_multiplier = 1.0      # never above 1.0: bloom would flare it
	return m

func _solid(c: Color) -> StandardMaterial3D:
	if not _solids.has(c): _solids[c] = _flat(c, false)
	return _solids[c]

# Smoke fades by stepping through a few shared materials, so puffs need no material of their own.
func _smoke_mats(c: Color, alpha: float) -> Array:
	var key := Color(c.r, c.g, c.b, alpha)
	if not _fades.has(key):
		var list := []
		for i in FADE_STEPS:
			var m := _flat(Color(c.r, c.g, c.b, alpha * (1.0 - float(i) / (FADE_STEPS - 1))), false)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; list.append(m)
		_fades[key] = list
	return _fades[key]

# The pack has no casing sound, so a small brass "tink" is synthesised: three high partials that die fast.
func _make_tink() -> AudioStreamWAV:
	var rate := 44100; var n := int(rate * 0.16)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := (sin(TAU * 3150.0 * t) * 0.5 + sin(TAU * 5320.0 * t) * 0.3 + sin(TAU * 8100.0 * t) * 0.2) * exp(-t * 42.0)
		v += randf_range(-1.0, 1.0) * exp(-t * 900.0) * 0.5        # the click of the first contact
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

func _bit(mesh_key: String, mat_key: String, pos: Vector3, vel: Vector3, life: float, scale: float) -> Bit:
	if _bits.size() >= int(MAX_BITS * _scale):
		var old: Bit = _bits.pop_front(); _release(old.node)
	var b := Bit.new()
	if _bit_pool.is_empty():            # nodes are made once and reused: no per-shot allocation after warm-up
		b.node = MeshInstance3D.new(); b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b.node)
	else: b.node = _bit_pool.pop_back()
	b.node.visible = true; b.node.rotation = Vector3.ZERO; b.node.mesh = _mesh[mesh_key]
	b.node.material_override = _mat[mat_key] if mat_key != "" else null
	b.node.global_position = pos
	b.base = Vector3.ONE * scale; b.node.scale = b.base
	b.vel = vel; b.life = life
	_bits.append(b)
	return b

func _release(n: MeshInstance3D) -> void:
	n.visible = false; _bit_pool.append(n)

func _process(dt: float) -> void:
	_move_streaks(dt)
	var di := 0
	while di < _delayed.size():
		var dl: Array = _delayed[di]
		dl[3] = (dl[3] as float) - dt
		if (dl[3] as float) <= 0.0:
			var layer: Resource = dl[0]; var at := dl[1] as Vector3; var g := dl[2] as float
			_delayed.remove_at(di)
			var pv := layer.get("pitch_var") as float; var vv := layer.get("volume_var") as float
			var vol := (layer.get("volume_db") as float) + g + randf_range(-vv, vv)
			var pitch := (layer.get("pitch") as float) * randf_range(1.0 - pv, 1.0 + pv)
			if at == Vector3.INF: play(layer.get("stream"), vol, pitch)
			else: play_at(layer.get("stream"), at, vol + 6.0, pitch)
			continue
		di += 1
	_tick_flashes(dt)
	for l: Array in _lights:
		if (l[1] as float) > 0.0:
			l[1] = maxf(0.0, (l[1] as float) - dt * 60.0); (l[0] as OmniLight3D).light_energy = l[1]
	var i := 0
	while i < _bits.size():
		var b := _bits[i]
		b.age += dt
		if b.age >= b.life:
			_release(b.node); _bits.remove_at(i); continue
		b.vel.y -= b.gravity * dt
		var p := b.node.global_position + b.vel * dt
		if b.drag > 0.0: b.vel *= maxf(0.0, 1.0 - b.drag * dt)
		if p.y < b.floor_y:
			p.y = b.floor_y
			if b.casing: _casing_land(b, p)
			else: b.vel = Vector3.ZERO; b.gravity = 0.0; b.spin = Vector3.ZERO
		if not b.fade.is_empty():
			var fi := mini(int(b.age / b.life * FADE_STEPS), FADE_STEPS - 1)
			if fi != b.fade_i: b.fade_i = fi; b.node.material_override = b.fade[fi]      # written only when the step changes
		b.node.global_position = p
		if b.spin != Vector3.ZERO: b.node.rotation += b.spin * dt
		if b.grow != 0.0: b.node.scale = b.base * maxf(0.05, 1.0 + b.grow * b.age)
		i += 1

func _rand_dir(spread: float) -> Vector3:
	return Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))

# --- the pieces of one shot ---------------------------------------------------------------
# `size` scales the flash (1 = a bare rifle), `smoke` the smoke; attachments pass smaller numbers.
func muzzle_flash(muzzle: Node3D, size: float = 1.0, smoke: float = 1.0, sparks: bool = true) -> void:
	if not _hud_looked: _hud = get_parent().get("hud_ui"); _hud_looked = _hud != null      # sound caption for Settings > Sound captions (ui/hud.gd); looked up once
	if _hud != null: (_hud as Node).call("subtitle", "[Gunshot]", 0.8)
	_shot_n += 1; last_flash = size
	var big := size >= 0.8 and _shot_n % 3 == 0             # every third shot blooms wider, so a burst flickers
	_flash_part(muzzle, "FX_Sphere_Spikes_01" if randf() < 0.5 else "FX_Sphere_Spikes_02", "flash",
		Vector3(1, 1, 1.3) * 0.05 * size * randf_range(0.8, 1.2) * (1.35 if big else 1.0), 0.05)
	_flash_part(muzzle, "FX_Sphere_Spikes_02", "flash_core", Vector3(0.45, 0.45, 2.4) * 0.05 * size * randf_range(0.8, 1.3), 0.034)   # long hot tongue
	var fwd := -muzzle.global_basis.z
	var at := muzzle.global_position + fwd * 0.08
	if sparks:
		for k in randi_range(1, 3):                         # a few burning grains thrown forward
			var sp := _bit("FX_Spark_01", "spark", at, fwd * randf_range(8.0, 16.0) + _rand_dir(2.5), randf_range(0.05, 0.12), 0.05)
			sp.gravity = 6.0; _aim(sp)
	if smoke > 0.6:      # a brief puff of gas right at the muzzle, gone in a fraction of a second
		var b := _bit("SM_Particle_Smoke_01", "", at, fwd * randf_range(1.5, 3.0) + _rand_dir(0.3), randf_range(0.14, 0.24), 0.1 * smoke + 0.05)
		b.grow = 2.5; b.drag = 6.0; b.fade = _smoke_mats(Color(0.85, 0.83, 0.8), 0.22); b.spin = _rand_dir(1.0)

func _flash_part(muzzle: Node3D, mesh_key: String, mat_key: String, scale: Vector3, life: float) -> void:
	var key := "fx_" + mat_key          # one node per muzzle and kind, kept and reused
	var mi: MeshInstance3D = muzzle.get_meta(key) if muzzle.has_meta(key) else null
	if mi == null or not is_instance_valid(mi):
		mi = MeshInstance3D.new(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		muzzle.add_child(mi); muzzle.set_meta(key, mi)
	mi.mesh = _mesh[mesh_key]; mi.material_override = _mat[mat_key]
	mi.scale = scale; mi.rotation = Vector3(0, 0, randf() * TAU); mi.position = Vector3(0, 0, -0.03); mi.visible = true
	for f: Array in _flashes:
		if f[0] == mi: f[1] = 0.0; f[2] = life; f[3] = scale; return
	_flashes.append([mi, 0.0, life, scale])

func _tick_flashes(dt: float) -> void:
	var i := 0
	while i < _flashes.size():
		var f: Array = _flashes[i]
		f[1] = (f[1] as float) + dt
		var mi: MeshInstance3D = (f[0] as MeshInstance3D) if is_instance_valid(f[0]) else null      # check before casting: the cast itself raises on a freed node
		if mi == null or (f[1] as float) >= (f[2] as float):
			if mi != null: mi.visible = false
			_flashes.remove_at(i); continue
		mi.scale = (f[3] as Vector3) * lerpf(1.0, 0.35, (f[1] as float) / (f[2] as float))
		i += 1

# A thin wisp off a hot barrel; the weapon calls this for a moment after a long burst.
func barrel_smoke(muzzle: Node3D) -> void:
	var b := _bit("SM_Particle_Smoke_01", "", muzzle.global_position, Vector3(0, randf_range(0.25, 0.4), 0) + _rand_dir(0.08), randf_range(0.3, 0.5), 0.07)
	b.grow = 1.5; b.drag = 2.0; b.fade = _smoke_mats(Color(0.85, 0.85, 0.85), 0.14); b.spin = _rand_dir(0.5)

# --- bullets in flight ----------------------------------------------------------------------
# Two crossed strips with a shader: a hot white head and a tail that fades to orange. Added light, so it
# glows without being a solid stick. About one round in four is a tracer (bright, long); the rest leave
# only a faint short streak so you can still follow the shot.
func _build_streaks() -> void:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for plane in 2:
		var o := plane * 4
		var w := Vector3(0.5, 0, 0) if plane == 0 else Vector3(0, 0.5, 0)
		v.append_array([-w, w, -w + Vector3(0, 0, 1), w + Vector3(0, 0, 1)])
		uv.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
		idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	_streak_mesh = ArrayMesh.new()
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	_streak_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_streak_mesh.custom_aabb = AABB(Vector3(-1, -1, -0.1), Vector3(2, 2, 1.2))
	var sh := Shader.new(); sh.code = STREAK_SHADER
	for i in POOL:
		var mi := MeshInstance3D.new(); mi.mesh = _streak_mesh; mi.visible = false
		var sm := ShaderMaterial.new(); sm.shader = sh; sm.set_shader_parameter("bright", 0.0); mi.material_override = sm      # one material per streak: it fades in and out on its own
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi); _free_streaks.append(mi)

# `chance` = the share of rounds that are tracers.
func tracer(from: Vector3, to: Vector3, chance: float = 0.25) -> void:
	var d := to - from; var dist := d.length()
	if dist < 2.0 or _free_streaks.is_empty(): return
	var lit := randf() < chance
	if not lit: return                               # untraced rounds are invisible, like real life
	var mi: MeshInstance3D = _free_streaks.pop_back()
	var width := randf_range(0.07, 0.1) if lit else 0.05
	var length := randf_range(1.5, 3.0) if lit else 1.0
	mi.visible = true
	var dir := d / dist
	mi.global_position = from
	mi.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(width, width, 0.01)
	_streaks.append([mi, dir, from, dist, 0.0, length, width])

func _move_streaks(dt: float) -> void:
	var i := 0
	while i < _streaks.size():
		var s: Array = _streaks[i]
		var mi: MeshInstance3D = s[0]
		s[4] += TRACER_SPEED * dt
		var dist := s[3] as float; var trav := s[4] as float; var length := s[5] as float
		if trav >= dist + length:
			mi.visible = false; _free_streaks.append(mi); _streaks.remove_at(i); continue
		var head := minf(trav, dist)
		var tail := maxf(trav - length, 0.0)
		mi.global_position = (s[2] as Vector3) + (s[1] as Vector3) * head
		var age := trav / TRACER_SPEED
		var fade := smoothstep(0.0, 0.04, age) * clampf(1.0 - maxf(trav - dist, 0.0) / length, 0.0, 1.0)      # fades in, then out as the tail catches up: no popping
		(mi.material_override as ShaderMaterial).set_shader_parameter("bright", 0.75 * fade)
		var fl := 1.0
		mi.scale = Vector3(s[6] * fl, s[6] * fl, maxf(head - tail, 0.01))
		i += 1

func _quality() -> int:
	_scale_t -= get_process_delta_time()
	if _scale_t <= 0.0:
		_scale_t = 1.0
		var pm: Variant = get_tree().current_scene.get("pause_menu") if get_tree().current_scene != null else null
		var q := clampi((pm.get("quality") as int) if pm != null else 1, 0, 2)
		_scale = QUALITY_SCALE[q]; _q = q
	return _q

# A hot spark of light where a round lands (pooled lights, a frame or two).
func _impact_light(pos: Vector3, normal: Vector3, energy: float) -> void:
	return          # no light pops at impacts (user: looks weird, costs frames); kept as a hook
	if _quality() == 0: return
	var best: Array = _lights[0]
	for l: Array in _lights:
		if (l[1] as float) < (best[1] as float): best = l
	var light: OmniLight3D = best[0]
	light.global_position = pos + normal * 0.25; best[1] = energy; light.light_energy = energy

# A spent casing: thrown out of the port, bounces and rolls on whatever is under it, tinks, then lies there.
func shell(eject: Transform3D, floor_y: float, scale: float = 0.75, color: Color = Color(0.75, 0.6, 0.25)) -> void:
	if scale <= 0.0: return          # a revolver keeps its brass in the cylinder
	var right := eject.basis.x; var up := eject.basis.y
	var b := _bit("SM_Wep_Ammo_BulletLarge_01", "brass", eject.origin, right * randf_range(2.0, 3.2) + up * randf_range(1.4, 2.4) - eject.basis.z * randf_range(-0.6, 0.3) + _rand_dir(0.3), 7.0, scale)
	b.node.material_override = _solid(color)
	b.gravity = 12.0; b.spin = _rand_dir(22.0); b.casing = true
	var q := PhysicsRayQueryParameters3D.create(eject.origin, eject.origin + Vector3(0, -4.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	b.floor_y = (hit.position.y if not hit.is_empty() else floor_y) + 0.008

func _casing_land(b: Bit, p: Vector3) -> void:
	var speed := absf(b.vel.y)
	if speed > 0.8 and b.bounces < 3:
		play_at(_tink, p, -14.0 - 5.0 * b.bounces + minf(speed, 4.0), randf_range(0.85, 1.25), 3.0)
	b.bounces += 1
	b.vel = Vector3(b.vel.x * 0.55, -b.vel.y * 0.38, b.vel.z * 0.55) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * minf(speed * 0.3, 1.0)
	b.spin = _rand_dir(14.0) * minf(speed * 0.3, 1.0)
	if speed < 0.9:                                        # at rest: lying flat
		b.vel = Vector3.ZERO; b.gravity = 0.0; b.spin = Vector3.ZERO
		b.node.rotation = Vector3(0.0, randf() * TAU, 0.0)

# The bright 'you hit it' pop on flesh: a white flash and a burst of sparks (the blood and gore are the Zombies thread's gore.gd).
func _flesh_pop(pos: Vector3, normal: Vector3) -> void:
	_quality()
	for k in maxi(2, int(round(7 * _scale))):
		var sp := _bit("FX_Spark_01", "spark", pos, normal * randf_range(3.0, 8.0) + _rand_dir(3.5), randf_range(0.12, 0.28), randf_range(0.08, 0.16))
		sp.gravity = 9.0; _aim(sp)

# What flies off depends on what was hit (surfaces.gd). `collider` is the body the bullet struck.
func impact(pos: Vector3, normal: Vector3, collider: Object = null) -> void:
	var kind := Surfaces.kind(collider)
	var r: Dictionary = Surfaces.RECIPES[kind]
	if kind == "flesh": _flesh_pop(pos, normal)
	last_impact = kind
	_quality()
	for k in maxi(1 if (r["sparks"] as int) > 0 else 0, int(round((r["sparks"] as int) * _scale * 1.3))):
		var s := _bit("FX_Spark_01", "spark", pos, normal * randf_range(3.0, 8.0) + _rand_dir(3.5), randf_range(0.12, 0.3), randf_range(0.1, 0.2))
		s.gravity = 9.0; _aim(s)
	var chips: Array = r["chips"]
	for k in int(round((chips[1] as int) * _scale)):
		var c := _bit(chips[0], "", pos, normal * randf_range(1.0, 3.2) + _rand_dir(1.7), randf_range(0.6, 1.0), (chips[2] as float) * randf_range(0.6, 1.3))
		c.node.material_override = _solid(chips[3]); c.gravity = 12.0; c.spin = _rand_dir(12.0)
	var dust: Array = r["dust"]
	if (dust[0] as float) > 0.0:
		for k in 2:
			var d := _bit("SM_Particle_Smoke_01", "", pos + normal * 0.05, normal * randf_range(0.5, 1.6) + _rand_dir(0.4) + Vector3(0, 0.25, 0), randf_range(0.6, 1.0), (dust[0] as float) * randf_range(0.7, 1.1))
			d.grow = 3.2; d.drag = 2.5; d.fade = _smoke_mats(dust[1], 0.5); d.spin = _rand_dir(1.0)
	if (r["hole"] as float) > 0.0: _hole(pos, normal, r["hole"])

func _hole(pos: Vector3, normal: Vector3, size: float) -> void:
	var mi: MeshInstance3D
	if _holes.size() >= MAX_HOLES: mi = _holes.pop_front()          # the oldest mark is moved to the new spot: no node created or freed
	else:
		mi = MeshInstance3D.new(); mi.mesh = _mesh["FX_Sphere_01"]; mi.material_override = _mat["hole"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	mi.rotation = Vector3.ZERO; mi.global_position = pos + normal * 0.004
	if absf(normal.y) < 0.99: mi.look_at(pos + normal, Vector3.UP)
	else: mi.rotation.x = PI / 2
	var s := size * randf_range(0.8, 1.2)
	mi.scale = Vector3(s, s, s * 0.12)
	_holes.append(mi)

func _aim(b: Bit) -> void:
	if b.vel.length() > 0.1 and absf(b.vel.normalized().y) < 0.99: b.node.look_at(b.node.global_position + b.vel, Vector3.UP)

# --- melee sounds (synthesised: the pack has none) ------------------------------------------------
func swing_whoosh(pitch: float, positional: bool, at: Vector3) -> void:
	if _whoosh == null: _whoosh = _make_whoosh()
	if positional: play_at(_whoosh, at, -6.0, pitch * randf_range(0.93, 1.07))
	else: play(_whoosh, -6.0, pitch * randf_range(0.93, 1.07))

func melee_thud(kill: bool, positional: bool, at: Vector3) -> void:
	if _thud == null: _thud = _make_thud()
	var pt := randf_range(0.9, 1.1) * (0.8 if kill else 1.0)
	if positional: play_at(_thud, at, -2.0, pt)
	else: play(_thud, -2.0, pt)
	plays -= 1

func _make_whoosh() -> AudioStreamWAV:      # band-passed noise rising and falling
	var rate := 44100; var n := int(rate * 0.28); var data := PackedByteArray(); data.resize(n * 2)
	var lp := 0.0; var bp := 0.0
	for i in n:
		var t := float(i) / n; var env := sin(t * PI) * sin(t * PI)
		var f := 0.03 + 0.12 * t                 # the pitch of the swish climbs as the blade speeds up
		var x := randf_range(-1.0, 1.0)
		lp += f * (x - lp); bp += f * (lp - bp)
		data.encode_s16(i * 2, int(clampf((lp - bp) * 9.0 * env, -1.0, 1.0) * 16000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

func _make_thud() -> AudioStreamWAV:        # a dull body blow: low sine drop plus a short noise slap
	var rate := 44100; var n := int(rate * 0.22); var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := sin(TAU * (150.0 - 380.0 * t) * t) * exp(-t * 20.0) + randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.6
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 24000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

# --- hit feedback ------------------------------------------------------------------------------
# A crisp tick when a round lands on a zombie, a deeper two-tone thud on a kill. Headshot kills also freeze the
# game for a few hundredths of a second (hit-stop); not on Low.
func hit_feedback(kill: bool, head: bool) -> void:
	if _hit_snd.is_empty(): _hit_snd = [_make_ping([2400.0, 3600.0], 0.07), _make_ping([900.0, 1500.0, 2200.0], 0.22), _make_ping([600.0, 1100.0, 1800.0, 2900.0], 0.3)]
	play(_hit_snd[(2 if head else 1) if kill else 0], -9.0 if not kill else -5.0, randf_range(0.95, 1.08))
	plays -= 1          # the tick is not a gun sound layer (the smoke test counts layers per shot)
	if kill and head and _quality() > 0 and Engine.time_scale == 1.0:
		Engine.time_scale = 0.12
		get_tree().create_timer(0.05, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)

func _make_ping(freqs: Array, life: float) -> AudioStreamWAV:
	var rate := 44100; var n := int(rate * life)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var t := float(i) / rate; var v := 0.0
		for f: float in freqs: v += sin(TAU * f * t) / freqs.size()
		v *= exp(-t * (5.0 / life)) * 0.9
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 22000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	return w

# --- sound -------------------------------------------------------------------------------
# Plays one layer (sound_layer.gd). `at` = INF plays it in the player's ears; a position plays it in the world.
func play_layer(l: Resource, at: Vector3 = Vector3.INF, gain_db: float = 0.0) -> void:
	if l == null or l.get("stream") == null: return
	if at != Vector3.INF and not (l.get("far") as bool): return
	var d := l.get("delay") as float
	if d > 0.0:           # later in the shot (a bolt being worked): queued and fired from _process, no timer object per shot
		_delayed.append([l, at, gain_db, d]); return
	var pv := l.get("pitch_var") as float; var vv := l.get("volume_var") as float
	var vol := (l.get("volume_db") as float) + gain_db + randf_range(-vv, vv)
	var pitch := (l.get("pitch") as float) * randf_range(1.0 - pv, 1.0 + pv)
	if at == Vector3.INF: play(l.get("stream"), vol, pitch)
	else: play_at(l.get("stream"), at, vol + 6.0, pitch)

func play_layers(list: Array, at: Vector3 = Vector3.INF, gain_db: float = 0.0) -> void:
	for l: Resource in list: play_layer(l, at, gain_db)

func play(stream: AudioStream, volume_db: float, pitch: float, bus: String = "SFX") -> void:
	if stream == null: return
	if AudioServer.get_bus_index(bus) < 0: bus = "Master"     # the SFX bus is made by the pause menu; fall back until it exists
	var p: AudioStreamPlayer = null
	for i in _players.size():                 # a free voice if there is one, else the one that started longest ago
		var c := _players[(_next + i) % _players.size()]
		if not c.playing: p = c; _next = (_next + i + 1) % _players.size(); break
	if p == null: p = _players[_next]; _next = (_next + 1) % _players.size()
	p.stream = stream; p.volume_db = volume_db; p.pitch_scale = pitch; p.bus = bus; p.play()
	plays += 1

func play_at(stream: AudioStream, pos: Vector3, volume_db: float, pitch: float, unit_size: float = 14.0) -> void:
	if stream == null: return
	var p: AudioStreamPlayer3D = null
	for c in _players3d:
		if not c.playing: p = c; break
	if p == null:
		if _players3d.size() >= 24: p = _players3d[_next3]; _next3 = (_next3 + 1) % _players3d.size()
		else: p = AudioStreamPlayer3D.new(); p.max_distance = 150.0; add_child(p); _players3d.append(p)
	p.stream = stream; p.unit_size = unit_size; p.volume_db = volume_db; p.pitch_scale = pitch
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.global_position = pos; p.play()
	plays += 1
