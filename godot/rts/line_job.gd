extends RefCounted
# A builder job for a drag-built line (backlog: procedural barricades). The squad walks the path and lays the bags one by one, in the
# generator's build order, several builders working different bags at once. Each bag: walk to it, pick up (Actions key "pickup"), place it
# (Actions key "place"); the cost is taken from the colony inventory one sandbag at a time, so a short supply makes builders wait.
# The finished structure is one MultiMesh (a draw call), merged box colliders on layer 1 (so the cover search and bullets see a wall), and
# a health pool per segment (damage_segment): a destroyed segment loses its bags and its collider.
const Cmd := preload("res://rts/command.gd")
const LineGen := preload("res://rts/line_gen.gd")
const SEG_HP_PER_COURSE := 60.0       # data: health of one ~4 m segment per course of bags (move to rts.tres with the other numbers)
const PLACE_RADIUS := 1.6             # a builder lays a bag from this far away

var ctl: Node
var main: Node
var id: int = 0
var units: Array[Node3D] = []
var result: Dictionary = {}
var done: bool = false
var placed: PackedByteArray = PackedByteArray()
var placed_count: int = 0
var root: Node3D
var solid: MultiMeshInstance3D
var plan: MultiMeshInstance3D
var body: StaticBody3D
var seg_hp: Array[float] = []
var seg_left: PackedInt32Array = PackedInt32Array()          # bags still to place per segment
var seg_shape: Array = []                                    # CollisionShape3D per finished segment (null until then)
var cover: StringName = &"low"
var _next: int = 0
var _assign: Dictionary = {}                                 # unit -> {bag, phase: walk|pick|place, t}
var _wait_msg: float = 0.0

func start(c: Node, m: Node, job_id: int, us: Array[Node3D], res: Dictionary) -> void:
	ctl = c; main = m; id = job_id; units = us; result = res
	var bags: Array = res.bags
	placed.resize(bags.size()); placed.fill(0)
	root = Node3D.new(); root.name = "Barricade%d" % id; main.add_child(root)
	var mesh := LineGen.bag_mesh(0)
	solid = _mm(mesh, null); plan = _mm(mesh, _plan_mat())
	for i in bags.size():
		solid.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), (bags[i] as Transform3D).origin))
		plan.multimesh.set_instance_transform(i, bags[i] as Transform3D)
	body = StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0; root.add_child(body)
	var nseg := (res.colliders as Array).size()
	seg_hp.resize(nseg); seg_left.resize(nseg); seg_shape.resize(nseg)
	for i in nseg: seg_hp[i] = SEG_HP_PER_COURSE * (res.height as float) / 0.22; seg_shape[i] = null
	for s in (res.segment_of_bag as PackedInt32Array): seg_left[s] += 1
	cover = &"high" if (res.height as float) >= 0.85 else &"low"
	for u in units: u.call("order", Cmd.stop())                  # drop whatever they were doing: this job owns them now
	if units.is_empty() or bags.is_empty(): done = true

func _mm(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new(); n.multimesh = MultiMesh.new(); n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.mesh = mesh; n.multimesh.instance_count = (result.bags as Array).size()
	if mat != null: n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n); return n

func _plan_mat() -> Material:
	var mt := StandardMaterial3D.new(); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(0.4, 0.7, 0.95, 0.3); return mt

func _alive(u: Variant) -> bool: return u != null and is_instance_valid(u) and not (u.get("dead") as bool)

func _tag(c: Dictionary) -> Dictionary:
	c["job"] = id; return c

# Where a builder stands to lay bag i: beside the wall on the side it comes from.
func _spot(i: int, from: Vector3) -> Vector3:
	var xf: Transform3D = (result.bags as Array)[i]
	var side := xf.basis.z.normalized()                          # the bag's thickness axis
	var s1 := xf.origin + side * 0.9; var s2 := xf.origin - side * 0.9
	var spot := s1 if from.distance_squared_to(s1) <= from.distance_squared_to(s2) else s2
	var nav: Node = main.get("level").get("nav")
	if nav != null: spot = nav.call("snap", spot)
	return spot

func tick(dt: float) -> bool:
	if done: return true
	var alive: Array[Node3D] = []
	for u in units:
		if not _alive(u): continue
		var c := u.get("cmd") as Dictionary
		if not c.is_empty() and c.get("job", -1) != id: _assign.erase(u); continue           # given another order: out of the job
		alive.append(u)
	units = alive
	if units.is_empty(): done = true; return true
	var bags: Array = result.bags
	for u in units:
		var a: Dictionary = _assign.get(u, {})
		if a.is_empty():
			while _next < bags.size() and placed[_next] == 1: _next += 1
			var take := -1
			for k in range(_next, bags.size()): if placed[k] == 0 and not _claimed(k): take = k; break
			if take < 0: continue
			_assign[u] = {"bag": take, "phase": "walk", "t": 0.0}
			u.call("order", _tag(Cmd.move(_spot(take, u.global_position), false)))
			continue
		a.t += dt
		var bi: int = a.bag; var target: Vector3 = (bags[bi] as Transform3D).origin
		var idle := (u.get("cmd") as Dictionary).is_empty()
		match a.phase:
			"walk":
				var near := Vector2(u.global_position.x - target.x, u.global_position.z - target.z).length() <= PLACE_RADIUS
				if (idle and near) or near and a.t > 2.0 or a.t > 14.0:                       # arrived (or close enough / gave up waiting): pick up a bag
					a.phase = "pick"; a.t = 0.0
					u.call("order", _tag(Cmd.work("pickup")))                                  # Actions key (animation/actions.gd): bend down and pick up a bag
			"pick":
				if idle:
					a.phase = "place"; a.t = 0.0
					u.call("order", _tag(Cmd.work("place")))                                   # Actions key: crouch and set the bag down
			"place":
				if idle or a.t > 4.0:
					if ctl.call("take_item", "sandbag", 1):
						_place(bi); _assign.erase(u)
					else:
						_wait_msg -= dt
						if _wait_msg <= 0.0: _wait_msg = 6.0; ctl.call("_say", "Out of sandbags: %d of %d bags placed." % [placed_count, bags.size()])
	if placed_count >= bags.size(): _finish()
	return done

func _claimed(k: int) -> bool:
	for u in _assign: if (_assign[u] as Dictionary).bag == k: return true
	return false

func _place(i: int) -> void:
	if placed[i] == 1: return
	placed[i] = 1; placed_count += 1
	var xf: Transform3D = (result.bags as Array)[i]
	solid.multimesh.set_instance_transform(i, xf)
	plan.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))
	var s: int = (result.segment_of_bag as PackedInt32Array)[i]
	seg_left[s] -= 1
	if seg_left[s] == 0 and seg_hp[s] > 0.0: _add_collider(s)

func _add_collider(s: int) -> void:
	var cd: Dictionary = (result.colliders as Array)[s]
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = cd.size; cs.shape = bx
	body.add_child(cs); cs.global_transform = Transform3D(Basis(Vector3.UP, cd.yaw as float), cd.center as Vector3)
	seg_shape[s] = cs

func _finish() -> void:
	done = true; plan.queue_free()
	for u in units: u.call("order", Cmd.stop())
	ctl.call("_say", "Sandbag wall finished: %d bags, %s cover." % [placed_count, cover])

# Damage one segment; at 0 health its bags and collider go. Returns true if the segment fell.
func damage_segment(s: int, amount: float) -> bool:
	if s < 0 or s >= seg_hp.size() or seg_hp[s] <= 0.0: return false
	seg_hp[s] -= amount
	if seg_hp[s] > 0.0: return false
	var sob := result.segment_of_bag as PackedInt32Array
	for i in sob.size():
		if sob[i] == s and placed[i] == 1:
			solid.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), (result.bags as Array)[i].origin)); placed[i] = 0; placed_count -= 1
	if seg_shape[s] != null: (seg_shape[s] as Node).queue_free(); seg_shape[s] = null
	return true

func segment_at(p: Vector3) -> int:
	var best := -1; var bd := 1.5
	var sob := result.segment_of_bag as PackedInt32Array
	for i in sob.size():
		if placed[i] == 0: continue
		var d := ((result.bags as Array)[i] as Transform3D).origin.distance_to(p)
		if d < bd: bd = d; best = sob[i]
	return best

func free_all() -> void:
	if root != null and is_instance_valid(root): root.queue_free()
