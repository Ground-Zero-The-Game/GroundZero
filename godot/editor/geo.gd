extends RefCounted
# Geography editing (M5), for what World's landmarks do not cover (rocks, trees, props, vehicles): any original node of the city scene (mountain, rock, tree, prop, vehicle) becomes a movable map object.
# The city merges these into MultiMesh chunks at load (world/batch.gd), originals hidden. Adopting one hides just its MultiMesh
# instance (scale 0) and shows the original node again, collider included; apply() then puts that node where the map object says.
# Removing the object (delete, undo) restores the original place and the merged instance. Map objects: kind "geo", art "geo.<name>",
# extra {path (relative to the city node), sv (scale vector ratio), orig_pos, orig_yaw, orig_scale}. Saved with the map like anything else.
const GROUPS := {"Terrain": ["Rock", "Hill", "Cliff", "Lake", "Island"],        # mountains, coast, plates and backdrops are World's landmarks (map_world.gd), not adopted here
	 "Trees": [], "Props": [], "Vehicles": [], "Vehicles_Wrecked": []}      # group -> name fragments (empty = all)
var main: Node
var _by_id: Dictionary = {}            # object id -> city path
var _state: Dictionary = {}            # city path -> {node, orig: Transform3D, mm: Array[[mmi, idx, local xform]], vis: bool}
var _index: Dictionary = {}            # rounded origin -> Array[[mmi, idx, local xform]]; built once, on the first adopt
var _index_built: bool = false

func _init(m: Node) -> void: main = m

func city() -> Node:
	var lv: Node = main.get("level") if main else null
	return lv.get("city") as Node if lv else null

# Nearest adoptable city node under the ray (AABB test), or null.
func pick(o: Vector3, d: Vector3) -> Node3D:
	var c := city()
	if c == null: return null
	var best: Node3D = null; var bt := 1e18
	for gname: String in GROUPS:
		var g := c.get_node_or_null(gname)
		if g == null: continue
		var frags: Array = GROUPS[gname]
		for n in g.get_children():
			if not (n is MeshInstance3D): continue
			var nm := String(n.name)
			if not frags.is_empty() and not frags.any(func(f: String) -> bool: return nm.contains(f)): continue
			var mi := n as MeshInstance3D
			var inv := mi.global_transform.affine_inverse()
			var lo := inv * o; var ld := (inv.basis * d).normalized()
			var hit: Variant = mi.get_aabb().intersects_ray(lo, ld)
			if hit != null:
				var t := o.distance_to(mi.global_transform * (hit as Vector3))
				if t < bt: bt = t; best = mi
	return best

# The city is merged a moment after it loads; geography objects wait for that (their nodes must be in their final state first).
func ready() -> bool:
	var lv: Node = main.get("level") if main else null
	if lv == null or city() == null: return false
	var bs: Variant = lv.get("batch_stats")
	return bs is Dictionary and not (bs as Dictionary).is_empty()

func path_of(n: Node) -> String: return String(city().get_path_to(n))

# The map object describing `n` as it stands now.
func object_for(n: Node3D) -> Dictionary:
	var b := n.global_transform.basis; var sc := b.get_scale(); var e := b.orthonormalized().get_euler()
	var s := maxf(sc.x, 0.0001)
	return {"kind": "geo", "art": "geo." + String(n.name).get_slice(" (", 0), "pos": [n.global_position.x, n.global_position.y, n.global_position.z],
		"yaw": e.y, "pitch": e.x, "roll": e.z, "scale": s, "pinned": true,
		"extra": {"path": path_of(n), "sv": [sc.x / s, sc.y / s, sc.z / s], "orig_pos": [n.global_position.x, n.global_position.y, n.global_position.z], "visible": true}}

func _build_index() -> void:
	_index.clear(); _index_built = true
	var lv: Node = main.get("level")
	for c in lv.get_children():
		if not (c is MultiMeshInstance3D): continue
		var mmi := c as MultiMeshInstance3D; var mm := mmi.multimesh
		if mm == null: continue
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i); var g := mmi.global_transform * xf
			var key := Vector3i((g.origin * 50.0).round())             # 2 cm cells
			if not _index.has(key): _index[key] = []
			(_index[key] as Array).append([mmi, i, xf, g])

# Unbatch (once) and put the node where the map object says. Safe to call again on every change.
func apply(id: int, o: Dictionary) -> void:
	var ex: Dictionary = o["extra"]; var path := ex["path"] as String
	var c := city()
	if c == null: return
	var n := c.get_node_or_null(path) as Node3D
	if n == null: return
	_by_id[id] = path
	if not _state.has(path):
		if not _index_built: _build_index()
		var orig := n.global_transform; var hidden: Array = []
		var k0 := Vector3i((orig.origin * 50.0).round())
		for dx in [-1, 0, 1]: for dy in [-1, 0, 1]: for dz in [-1, 0, 1]:
			for rec: Array in (_index.get(k0 + Vector3i(dx, dy, dz), []) as Array):
				var g: Transform3D = rec[3]
				if g.origin.distance_to(orig.origin) < 0.03 and g.basis.x.distance_to(orig.basis.x) < 0.02 and g.basis.z.distance_to(orig.basis.z) < 0.02:
					var mm := (rec[0] as MultiMeshInstance3D).multimesh
					mm.set_instance_transform(rec[1] as int, Transform3D(Basis.from_scale(Vector3.ZERO), g.origin))
					hidden.append(rec)
		_state[path] = {"node": n, "orig": orig, "mm": hidden, "was_visible": n.visible}
	var p := o["pos"] as Array; var sv := ex.get("sv", [1, 1, 1]) as Array
	var bs := Basis.from_euler(Vector3(float(o.get("pitch", 0.0)), float(o["yaw"]), float(o.get("roll", 0.0)))) * Basis.from_scale(Vector3(sv[0], sv[1], sv[2]) * float(o["scale"]))
	n.global_transform = Transform3D(bs, Vector3(p[0], p[1], p[2]))
	var show := bool(ex.get("visible", true))
	n.visible = show
	for col in n.find_children("*", "CollisionObject3D", true, false):
		var co := col as CollisionObject3D
		if not co.has_meta("gz_layer"): co.set_meta("gz_layer", co.collision_layer)
		co.collision_layer = co.get_meta("gz_layer") as int if show else 0
	_nav_dirty()

# The object is gone (deleted, undone, map reloaded): the node goes back to its place and the merged instance comes back.
func release(id: int) -> void:
	if not _by_id.has(id): return
	var path := _by_id[id] as String; _by_id.erase(id)
	if _by_id.values().has(path): return                       # another object still owns the same node
	var st: Dictionary = _state.get(path, {})
	if st.is_empty(): return
	_state.erase(path)
	var n: Node3D = st["node"]
	if is_instance_valid(n):
		n.global_transform = st["orig"] as Transform3D; n.visible = st["was_visible"] as bool
		for col in n.find_children("*", "CollisionObject3D", true, false):
			if col.has_meta("gz_layer"): (col as CollisionObject3D).collision_layer = col.get_meta("gz_layer") as int
	for rec: Array in (st["mm"] as Array):
		var mmi := rec[0] as MultiMeshInstance3D
		if is_instance_valid(mmi) and mmi.multimesh: mmi.multimesh.set_instance_transform(rec[1] as int, rec[2] as Transform3D)
	_nav_dirty()

func release_all() -> void:
	for id: int in _by_id.keys(): release(id)

var _dirty_t: int = 0
func _nav_dirty() -> void:           # the navmesh is baked again a moment after any change (nav.mark_dirty), not once per drag step
	var lv: Node = main.get("level") if main else null
	if lv and lv.get("nav") and (lv.get("nav") as Object).has_method("mark_dirty"):
		if Time.get_ticks_msec() - _dirty_t > 500: _dirty_t = Time.get_ticks_msec(); (lv.get("nav") as Object).call("mark_dirty")
