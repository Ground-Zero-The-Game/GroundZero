extends Node
# Lit windows (thread GZ · Atmosphere). The Synty buildings share one glass material and the windows are not separate meshes, so a few
# randomly chosen buildings (data: lit_windows_share) get a warm additive copy of their glass surface that glows with the lamps: no lights,
# one small mesh each, a few flicker. Not for batched look-ups: reads the original (hidden) mesh nodes and their transforms.
var data: Resource
var atmo: Node
var _glows: Array[Dictionary] = []   # {mat: StandardMaterial3D, flicker: float, phase: float}

func setup(d: Resource, a: Node, city: Node) -> void:
	data = d; atmo = a
	if city == null: return
	var share := data.get("lit_windows_share") as float; var fshare := data.get("window_flicker_share") as float
	for n: Node in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not ("Bld" in mi.name): continue
		for s in mi.mesh.get_surface_count():
			var m := (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s)) as Material
			if m == null or not m.resource_name.contains("Glass"): continue
			var p := mi.global_position
			var r := fposmod(sin(p.x * 12.9898 + p.z * 78.233) * 43758.5453, 1.0)
			if r > share: continue
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
			var g := MeshInstance3D.new(); g.mesh = am; add_child(g); g.global_transform = mi.global_transform
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; gm.no_depth_test = false
			gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED; gm.albedo_color = Color(0, 0, 0, 0)
			g.material_override = gm; g.visible = false
			_glows.append({"mat": gm, "node": g, "flicker": (0.5 if fposmod(r * 97.0, 1.0) < fshare / share else 0.0), "phase": fposmod(r * 31.0, 1.0), "tint": fposmod(r * 13.0, 1.0)})

var _acc: float = 0.0
var _was_on: bool = false
func _process(dt: float) -> void:
	_acc += dt
	if _acc < 0.1: return                                   # material writes at 10 Hz, not every frame
	_acc = 0.0
	var lamp := atmo.get("lamp_level") as float
	var on := clampf((lamp - 0.55) / 0.4, 0.0, 1.0)         # windows light at dusk, a little after the lamps
	if on <= 0.01 and not _was_on: return                   # day: nothing to do at all
	_was_on = on > 0.01
	var base := (data.get("window_color") if (atmo.get("lamp_look") as int) == 1 else data.get("window_blue")) as Color; var k := data.get("window_strength") as float
	var t := Time.get_ticks_msec() * 0.001
	for g in _glows:
		var node := g["node"] as MeshInstance3D
		node.visible = on > 0.01
		if not node.visible: continue
		var f := 1.0
		var fl := g["flicker"] as float
		if fl > 0.0: f = 1.0 - fl * (0.5 + 0.5 * sin(t * (9.0 + (g["phase"] as float) * 20.0) + (g["phase"] as float) * 40.0)) * (1.0 if fposmod(t * 0.3 + (g["phase"] as float), 1.0) > 0.5 else 0.15)
		var c := base.lerp(Color(1.0, 0.85, 0.6) if (atmo.get("lamp_look") as int) == 1 else Color(0.85, 0.92, 1.0), g["tint"] as float * 0.6)
		(g["mat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, on * k * f)
