extends Node
# Roofs and upper floors fade away when your people are inside (backlog I5). A building's mesh is split once, on demand, into one part
# per storey plus the roof by triangle height: same vertex data, several index lists, no copies. While anyone of yours is inside,
# every part above the lowest of them fades to 15% over 0.3 s; when everyone has left, they fade back. A part swaps to transparent
# copies of its own materials only while it is fading (solid parts stay on the cheap opaque path) and drops its shadow while faded.
# The scan runs 4 times a second and a tween runs only on a change. In first person nothing fades (you are under the roof).
const ROOF_BAND := 1.8          # fallback: the top slice of the bounding box counts as roof
const ROOF_THICK := 0.9         # metres below the highest big upward-facing level that still count as roof (slab and parapet)
const FADED_ALPHA := 0.15       # how visible the floors above your people stay while they are inside
const FLOOR_H := 3.2            # metres per storey
const MAX_PARTS := 7            # storeys cut apart (the rest joins the last one), plus the roof
const FADE_TIME := 0.3
const SCAN := 0.25
const MIN_XZ := 8.0
const MIN_Y := 4.5
const PAD := 0.4                # a unit counts as inside this far in from the walls

var ctl: Node
var main: Node
var _t: float = 0.0
# one entry per building: {node, box, parts: Array[Dictionary] (empty until first needed), base_y, n_floors, from: faded from this part up (-1: none)}
# a part: {node: MeshInstance3D, mats, alpha_mats, alpha, faded: bool, tween}
var _index: Array[Dictionary] = []
var _built: bool = false

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m

func _build_index() -> void:
	_built = true; _index.clear()
	var city: Node = main.get("level").get("city")
	if city == null or not city.has_node("Buildings"): return
	for b in city.get_node("Buildings").get_children():
		if not (b is MeshInstance3D) or not String(b.name).begins_with("SM_Bld_") or (b as MeshInstance3D).mesh == null: continue
		var mi := b as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		if box.size.x < MIN_XZ or box.size.z < MIN_XZ or box.size.y < MIN_Y: continue
		_index.append({"node": mi, "box": box, "parts": [], "base_y": box.position.y, "n_floors": 0, "from": -1})

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = SCAN
	if not _built: _build_index()
	if _index.is_empty(): return
	var who := _watchers()
	for e in _index:
		var box: AABB = e.box
		var lowest := 99                                                # the lowest storey any of your people stands on in this building
		for p: Vector3 in who:
			if p.x > box.position.x + PAD and p.x < box.end.x - PAD and p.z > box.position.z + PAD and p.z < box.end.z - PAD and p.y > box.position.y - 0.5 and p.y < box.end.y:
				lowest = mini(lowest, maxi(floori((p.y - (e.base_y as float)) / FLOOR_H), 0))
		var want := -1 if lowest == 99 else lowest + 1                  # parts from this index up fade; -1 = none
		if want != (e.from as int): _apply(e, want)

# Positions that count: in RTS all of your units; in third person just the player; in first person nobody.
func _watchers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var player := main.get("player") as Node3D
	if player == null: return out
	if main.get("rts") as bool:
		for u in ctl.call("live_units"): out.append((u as Node3D).global_position + Vector3(0, 0.5, 0))
	elif not (player.get("fp") as bool):
		out.append(player.global_position + Vector3(0, 0.5, 0))
	return out

func _apply(e: Dictionary, from: int) -> void:
	if (e.parts as Array).is_empty():
		if from < 0: e.from = -1; return
		_split(e)
		if (e.parts as Array).is_empty(): e.from = -1; return
	e.from = from
	for k in (e.parts as Array).size():
		var part: Dictionary = e.parts[k]
		var want_faded := from >= 0 and k >= from
		if want_faded != (part.faded as bool): _fade_part(part, want_faded)

func _fade_part(part: Dictionary, faded: bool) -> void:
	part.faded = faded
	var node := part.node as MeshInstance3D
	_to_alpha_materials(part)                                          # fading needs the transparent copies
	if part.tween != null and (part.tween as Tween).is_valid(): (part.tween as Tween).kill()
	var tw := node.create_tween(); part.tween = tw
	tw.tween_method(func(a: float) -> void: _set_alpha(part, a), part.alpha as float, FADED_ALPHA if faded else 1.0, FADE_TIME)
	if faded: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # no shadow from a floor you are looking through
	else: tw.tween_callback(func() -> void: _to_opaque_materials(part); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

func _set_alpha(part: Dictionary, a: float) -> void:
	part.alpha = a
	for m: StandardMaterial3D in part.alpha_mats: m.albedo_color.a = a

func _to_alpha_materials(part: Dictionary) -> void:
	var node := part.node as MeshInstance3D
	if (part.alpha_mats as Array).is_empty():
		for mat: Material in part.mats:
			var c := (mat.duplicate() as StandardMaterial3D) if mat is StandardMaterial3D else StandardMaterial3D.new()
			c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; c.albedo_color.a = 1.0
			(part.alpha_mats as Array).append(c)
	for i in (part.alpha_mats as Array).size(): node.set_surface_override_material(i, part.alpha_mats[i])

func _to_opaque_materials(part: Dictionary) -> void:
	var node := part.node as MeshInstance3D
	for i in (part.mats as Array).size(): node.set_surface_override_material(i, part.mats[i])

# Where the roof slab is: the highest level that has a big area of upward-facing surface (so a mast or a billboard on top does not
# fool it). Falls back to the top band of the bounding box.
func _roof_height(src: MeshInstance3D, gt: Transform3D, box: AABB) -> float:
	var bins := {}                                                     # 0.5 m level -> upward-facing area
	var biggest := 0.0
	for s in src.mesh.get_surface_count():
		var arr := src.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty(): continue
		for t in range(0, idx.size() - 2, 3):
			var a: Vector3 = gt * verts[idx[t]]; var b: Vector3 = gt * verts[idx[t + 1]]; var c: Vector3 = gt * verts[idx[t + 2]]
			var n := (b - a).cross(c - a)
			var area := n.length() * 0.5
			if area < 0.01 or n.normalized().y < 0.85: continue
			var level := roundf(((a.y + b.y + c.y) / 3.0) * 2.0) / 2.0
			bins[level] = (bins.get(level, 0.0) as float) + area
			biggest = maxf(biggest, bins[level] as float)
	var best := box.end.y - ROOF_BAND
	var top := -1e9
	for level: float in bins:
		if (bins[level] as float) >= biggest * 0.3 and level > top: top = level
	return top if top > -1e8 else best

# Splits the building's mesh by triangle height into storeys + roof (shared vertex arrays) and swaps the parts in for the original.
func _split(e: Dictionary) -> void:
	var src := e.node as MeshInstance3D
	var gt := src.global_transform
	var cut_y := _roof_height(src, gt, e.box as AABB) - ROOF_THICK
	var base_y: float = e.base_y
	var n_floors := clampi(ceili((cut_y - base_y) / FLOOR_H), 1, MAX_PARTS - 1)
	e.n_floors = n_floors
	var meshes: Array[ArrayMesh] = []; var mats: Array = []
	for k in n_floors + 1: meshes.append(ArrayMesh.new()); mats.append([] as Array[Material])
	for s in src.mesh.get_surface_count():
		var arr := src.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size()); for i in verts.size(): idx[i] = i
		var lists: Array[PackedInt32Array] = []
		for k in n_floors + 1: lists.append(PackedInt32Array())
		for t in range(0, idx.size() - 2, 3):
			var a := idx[t]; var b := idx[t + 1]; var c := idx[t + 2]
			var y: float = (gt * ((verts[a] + verts[b] + verts[c]) / 3.0)).y
			var k := n_floors if y > cut_y else clampi(floori((y - base_y) / FLOOR_H), 0, n_floors - 1)      # the last index is the roof
			lists[k].append_array(PackedInt32Array([a, b, c]))
		var mat: Material = src.get_surface_override_material(s)
		if mat == null: mat = src.mesh.surface_get_material(s)
		for k in n_floors + 1:
			if lists[k].is_empty(): continue
			var pa := arr.duplicate(); pa[Mesh.ARRAY_INDEX] = lists[k]
			meshes[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa); (mats[k] as Array).append(mat)
	var parts: Array = []
	for k in n_floors + 1:
		if meshes[k].get_surface_count() == 0: continue
		var node := _node_like(src, meshes[k], mats[k] as Array)
		parts.append({"node": node, "mats": mats[k], "alpha_mats": [], "alpha": 1.0, "faded": false, "tween": null, "floor": k})
	if parts.size() < 2: for p in parts: (p.node as Node).queue_free(); return          # nothing to cut apart: leave the building alone
	src.visible = false                                               # the original stays (collider child, name lookups) but is not drawn
	e.parts = parts

func _node_like(src: MeshInstance3D, mesh: ArrayMesh, mat_list: Array) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh
	for i in mat_list.size(): n.set_surface_override_material(i, mat_list[i] as Material)
	n.cast_shadow = src.cast_shadow; n.layers = src.layers; n.gi_mode = src.gi_mode
	src.get_parent().add_child(n); n.global_transform = src.global_transform
	return n
