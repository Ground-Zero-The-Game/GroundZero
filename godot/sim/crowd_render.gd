extends Node3D
# Draws the zombie records that have no actor: one MultiMeshInstance3D per zone (so the engine can cull a whole zone at once),
# one shared baked mesh, one shared material, no physics, no scripts. A record's position is written when its zone ticks; the
# vertex shader keeps it walking between ticks (position + velocity * time since the tick), sways it and gives it its own yaw/tint.
# The mesh is a City zombie baked once in a walking pose (no animation): hundreds of them cost a handful of draw calls.
const FLOATS := 16                      # per instance: 12 transform + 4 custom (vx, vz, tick time, yaw+tint)
const SHADER := """
shader_type spatial;
render_mode cull_back, depth_draw_opaque;
uniform sampler2D palette : source_color, filter_nearest;
uniform float sway = 0.07;
varying float v_tint;
void vertex() {
	v_tint = floor(INSTANCE_CUSTOM.w) / 16.0;
	float yaw = fract(INSTANCE_CUSTOM.w) * 6.28318;
	float s = sin(yaw), c = cos(yaw);
	vec3 lp = VERTEX;                                                     // a stiff walk without a skeleton: legs swing about the hips, arms a little, the body bobs
	float moving = step(0.05, abs(INSTANCE_CUSTOM.x) + abs(INSTANCE_CUSTOM.y));
	float phase = (TIME + INSTANCE_CUSTOM.w * 13.0) * 5.0;
	float side = sign(lp.x + 0.0001);
	float leg = clamp((0.95 - lp.y) / 0.95, 0.0, 1.0);
	lp.z += sin(phase) * side * leg * 0.32 * moving;
	lp.y += abs(sin(phase)) * 0.035 * moving - leg * abs(sin(phase)) * 0.02 * moving;
	lp.z += sin(phase + 3.14159) * side * step(1.1, lp.y) * step(0.2, abs(lp.x)) * 0.1 * moving;
	vec3 v = vec3(lp.x * c + lp.z * s, lp.y, -lp.x * s + lp.z * c);
	vec3 n = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
	float t = TIME + INSTANCE_CUSTOM.w * 17.0;
	v.x += sin(t * 2.1) * sway * v.y * 0.5;
	v.z += sin(t * 1.7 + 1.3) * sway * v.y * 0.35;
	float walk = clamp(TIME - INSTANCE_CUSTOM.z, 0.0, 6.0);
	v += vec3(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.y) * walk / MODEL_MATRIX[0][0];
	VERTEX = v; NORMAL = n;
}
void fragment() {
	float tint = v_tint;
	vec3 a = texture(palette, UV).rgb;
	ALBEDO = a * mix(vec3(0.75, 0.8, 0.75), vec3(1.15, 1.0, 0.9), tint);
	ROUGHNESS = 0.9;
}
"""
var mesh: Mesh
var material: ShaderMaterial
var _chunks := {}                       # zone id -> MultiMeshInstance3D
var draw_range: float = 200.0
var focus := Vector3.ZERO                      # where the view is: records farther than cull_range from it are not written at all (fog hides them; zones are 64 m, so a whole zone would otherwise be drawn)
var cull_range: float = 1e9
var drawn: int = 0                      # instances written in the last update (for F3 and tests)

func _init() -> void:
	name = "CrowdRender"
	var sh := Shader.new(); sh.code = SHADER
	material = ShaderMaterial.new(); material.shader = sh
	var tex := load("res://CityZombies/Textures/PolygonZombie_Texture_01_A.png") as Texture2D
	if tex != null: material.set_shader_parameter("palette", tex)

# Bake walking City zombies (VARIANTS different ones) into static meshes (needs a rendering server that keeps mesh data; headless uses a capsule).
const VARIANTS := 6
static func crowd_keys() -> Array[String]:      # the City zombies the crowd bakes: a record's variant is an index into this list (promotion uses the same key)
	var stems := (load("res://enemies/city_zombie.gd") as GDScript).get("MIX") as Array
	var out: Array[String] = []
	for k in VARIANTS: out.append("chr.zombie.city." + (stems[(k * stems.size() / VARIANTS + 1) % stems.size()] as String))   # evenly spread over the pool
	return out
var meshes: Array[Mesh] = []
var mesh_h: Array[float] = []                  # each baked mesh's native standing height
var h_min: float = 1.73
var h_max: float = 1.88
static func height_of(seed_: int, lo: float, hi: float) -> float: return lo + (hi - lo) * float(seed_ & 0xFFFF) / 65535.0
func build_mesh(art: GDScript) -> void:            # a coroutine: the skeleton's pose reaches the rendering server one frame after the animation sets it
	var keys := crowd_keys()
	for k in VARIANTS:
		var baked: ArrayMesh = null
		if DisplayServer.get_name() != "headless":
			baked = await _bake(art, keys[k])
		if baked != null and baked.get_surface_count() > 0 and baked.get_aabb().size.length() > 0.5: meshes.append(baked)
		else:
			var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.7; cap.radial_segments = 6; cap.rings = 2
			meshes.append(cap)
	for m in meshes: mesh_h.append(maxf(m.get_aabb().size.y, 0.5))
	mesh = meshes[0]

func _bake(art: GDScript, key: String) -> ArrayMesh:
	var v := art.call("visual", key) as Node3D
	if v == null: return null
	add_child(v)
	var sk := v.find_child("Skeleton3D", true, false) as Skeleton3D
	var mi: MeshInstance3D = null
	if sk != null:
		for c in sk.get_children(): if c is MeshInstance3D and (c as MeshInstance3D).skin != null: mi = c
	var baked: ArrayMesh = null
	if mi != null and mi.mesh != null:
		var ap2 := AnimationPlayer.new(); v.add_child(ap2)
		ap2.add_animation_library("", load("res://animation/polygon_anims.res") as AnimationLibrary)
		ap2.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap2.play("Walk_F"); ap2.advance(0.3 + 0.17 * float(randi() % 4))
		sk.force_update_all_bone_transforms()
		await get_tree().process_frame; await get_tree().process_frame
		baked = mi.bake_mesh_from_current_skeleton_pose()
	v.queue_free()
	return baked

func has_chunk(zid: int) -> bool: return _chunks.has(zid * 8)
func chunk_count() -> int: return _chunks.size()

# Write zone `zid`'s drawable records (those with no actor) into its multimeshes, one per baked variant.
func update_zone(zid: int, ids: PackedInt32Array, r: RefCounted, now: float, center: Vector3) -> void:
	var acts := r.get("actor") as PackedInt64Array; var vars := r.get("variant") as PackedByteArray
	var counts := PackedInt32Array(); counts.resize(VARIANTS)
	var cr2 := cull_range * cull_range
	var xs0 := r.get("x") as PackedFloat32Array; var zs0 := r.get("z") as PackedFloat32Array
	for id in ids:
		if acts[id] == 0 and (xs0[id] - focus.x) * (xs0[id] - focus.x) + (zs0[id] - focus.z) * (zs0[id] - focus.z) <= cr2: counts[vars[id] % VARIANTS] += 1
	var xs := r.get("x") as PackedFloat32Array; var ys := r.get("y") as PackedFloat32Array; var zs := r.get("z") as PackedFloat32Array
	var vxs := r.get("vx") as PackedFloat32Array; var vzs := r.get("vz") as PackedFloat32Array; var yaws := r.get("yaw") as PackedFloat32Array
	var hts := r.get("height") as PackedFloat32Array
	var tnow := fmod(now, 3600.0)
	drawn = 0
	for slot in VARIANTS:
		var n := counts[slot]
		var key := zid * 8 + slot
		var mmi := _chunks.get(key) as MultiMeshInstance3D
		if n == 0:
			if mmi != null: (mmi.multimesh as MultiMesh).visible_instance_count = 0
			continue
		if mmi == null:
			mmi = MultiMeshInstance3D.new()
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = meshes[slot] if slot < meshes.size() else mesh
			mm.instance_count = maxi(16, n + 16)
			mmi.multimesh = mm; mmi.material_override = material
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.extra_cull_margin = 4.0; mmi.visibility_range_end = draw_range * 1.1
			mmi.custom_aabb = AABB(Vector3(center.x - 44.0, -3.0, center.z - 44.0), Vector3(88.0, 8.0, 88.0))      # the whole zone (instances carry world positions; zombies drift a little between ticks)
			add_child(mmi); _chunks[key] = mmi
		var mm2 := mmi.multimesh
		if n > mm2.instance_count: mm2.instance_count = n + 16
		var buf := PackedFloat32Array(); buf.resize(mm2.instance_count * FLOATS)
		var i := 0
		for id in ids:
			if acts[id] != 0 or vars[id] % VARIANTS != slot: continue
			if (xs[id] - focus.x) * (xs[id] - focus.x) + (zs[id] - focus.z) * (zs[id] - focus.z) > cr2: continue
			var o := i * FLOATS
			var sc := hts[id] / (mesh_h[slot] if slot < mesh_h.size() else 1.8)
			buf[o] = sc; buf[o + 5] = sc; buf[o + 10] = sc                          # uniform scale = the record's own height; yaw is done in the shader
			buf[o + 3] = xs[id]; buf[o + 7] = ys[id]; buf[o + 11] = zs[id]
			buf[o + 12] = vxs[id]; buf[o + 13] = vzs[id]; buf[o + 14] = tnow
			buf[o + 15] = float(vars[id] & 15) + clampf(yaws[id] / TAU, 0.0, 0.99)
			i += 1
		mm2.buffer = buf
		mm2.visible_instance_count = n
		drawn += n

func drop_zone(zid: int) -> void:
	for slot in VARIANTS:
		var mmi := _chunks.get(zid * 8 + slot) as MultiMeshInstance3D
		if mmi != null: mmi.queue_free(); _chunks.erase(zid * 8 + slot)

func zone_ids() -> Array:
	var out := {}
	for k: int in _chunks.keys(): out[k / 8] = true
	return out.keys()
