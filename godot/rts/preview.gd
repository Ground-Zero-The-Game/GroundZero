extends Node
# Order preview (backlog R2, Men of War style): while the right button is held, a ghost shows where each
# selected unit will stand (crouched at a cover spot), a line shows its route, and cover spots show as
# small shields. Press near cover and drag = slide the squad between cover spots; press in the open and
# drag = turn the squad's facing. Release commits the order; Esc or left-click cancels.
const Cmd := preload("res://rts/command.gd")
const Cover := preload("res://rts/cover.gd")
const SNAP := 3.5                   # a formation spot this close to cover moves onto it
const SLIDE_NEAR := 2.5             # pressing this close to a cover spot starts slide mode
const THREAT_RANGE := 40.0

var ctl: Node
var main: Node
var active: bool = false
var plan: Array[Dictionary] = []    # {unit, pos, face, cover, kind}
var cands: Array[Dictionary] = []   # cover spots shown as shields
var paths: Dictionary = {}          # unit -> PackedVector3Array of the route to its ghost
var _g0: Vector3 = Vector3.ZERO     # where the button went down
var _slide: bool = false
var line_mode: bool = false         # R6: dragging in the open with 2+ units: they spread evenly along the dragged line
var line_a: Vector3 = Vector3.ZERO
var line_b: Vector3 = Vector3.ZERO
const LINE_MIN := 2.5               # metres of drag before a press becomes a line (less is a click)
var _t: float = 0.0
var _ghosts: Array[MeshInstance3D] = []
var _gmat: StandardMaterial3D

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m
	_gmat = StandardMaterial3D.new(); _gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _gmat.albedo_color = Color(0.3, 0.9, 1.0, 0.6); _gmat.no_depth_test = true

func _threat_dir(dest: Vector3, fallback: Vector3) -> Vector3:
	var z: Node3D = main.call("nearest_zombie", dest, THREAT_RANGE)
	if z != null: return z.global_position - dest
	return fallback

# Where each selected unit should stand for an order to `dest`, facing `face` (zero: toward the threat or travel).
# Pure computation; also used for plain right-click orders.
func compute(dest: Vector3, face: Vector3, use_cover: bool) -> Array[Dictionary]:
	var sel: Array[Node3D] = ctl.call("selected_units")
	var out: Array[Dictionary] = []
	if sel.is_empty(): return out
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	mid /= sel.size()
	var travel := dest - mid; travel.y = 0.0
	var f := face
	var threat := _threat_dir(dest, travel)
	if f.length() < 0.01: f = threat if threat.length() > 0.01 else travel
	var spacing: float = ctl.get("stats").get("spacing") as float
	if ctl.call("all_stealth"): spacing *= 1.8                                  # stealth squads spread out
	var spots := Cmd.formation(dest, sel.size(), f, spacing, ctl.get("formation_kind"))
	var taken: Array = []
	var left: Array = sel.duplicate()
	for s in spots:
		var best: Node3D = null; var bd := 1e18
		for u: Node3D in left:
			var d: float = (u.global_position - s).length_squared()
			if d < bd: bd = d; best = u
		left.erase(best)
		var entry := {"unit": best, "pos": s, "face": f, "cover": false, "kind": &""}
		if use_cover:
			var c := Cover.nearest(cands, s, SNAP, taken)
			if not c.is_empty(): taken.append(c); entry.pos = c.pos; entry.cover = true; entry.kind = c.kind; entry.face = c.dir
		entry.pos = _walkable(dest, entry.pos as Vector3, out)
		out.append(entry)
	return out

# A formation spot can sit right behind a wall, fence or car: the mesh snaps it to a point on the far side and the walk
# there is a 100 m detour (this once sent a unit off across the map). If the route from the formation centre to the spot is
# much longer than the straight line, use the nearest spot around the centre that is directly reachable instead.
func _walkable(centre: Vector3, spot: Vector3, placed: Array[Dictionary]) -> Vector3:
	var nav: Node = main.get("level").get("nav")
	if nav == null or not nav.get("ready_to_use"): return spot
	var c: Vector3 = nav.call("snap", centre)
	if _direct(nav, c, spot): return spot
	var cands: Array[Vector3] = []
	for ring in [1.5, 3.0, 4.5, 6.0]:
		for k in 12: cands.append(centre + Vector3(cos(TAU * k / 12.0), 0.0, sin(TAU * k / 12.0)) * ring)
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(spot) < b.distance_squared_to(spot))
	for cand in cands:
		var clear := true
		for o in placed: if Vector2(o.pos.x - cand.x, o.pos.z - cand.z).length() < 1.2: clear = false; break
		if clear and _direct(nav, c, cand): return nav.call("snap", cand)
	return c

func _direct(nav: Node, from: Vector3, to: Vector3) -> bool:
	var on: Vector3 = nav.call("snap", to)
	if Vector2(on.x - to.x, on.z - to.z).length() > 1.5: return false          # off the mesh: inside something
	var pth: PackedVector3Array = nav.call("path", from, on)
	var length := 0.0
	for i in range(1, pth.size()): length += pth[i].distance_to(pth[i - 1])
	return length <= Vector2(on.x - from.x, on.z - from.z).length() * 1.8 + 3.0

# R6 line move: the selected units spread evenly along the line a -> b, both ends included (2 units: one at each end).
# Spots are handed out in order along the line to the units sorted by where they stand along it, so paths do not cross.
# They face across the line, away from the side the squad comes from (toward the threat when one is near).
func compute_line(a: Vector3, b: Vector3) -> Array[Dictionary]:
	var sel: Array[Node3D] = ctl.call("selected_units")
	var out: Array[Dictionary] = []
	var n := sel.size()
	if n == 0: return out
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var along := dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
	var normal := Vector3(-along.z, 0.0, along.x)
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	mid /= n
	var face := normal if (mid - (a + b) * 0.5).dot(normal) < 0.0 else -normal              # away from the side the squad stands on
	var threat := _threat_dir((a + b) * 0.5, Vector3.ZERO)
	if threat.length() > 0.01: face = normal if threat.dot(normal) > 0.0 else -normal
	var order: Array = sel.duplicate()
	order.sort_custom(func(p: Node3D, q: Node3D) -> bool: return (p.global_position - a).dot(along) < (q.global_position - a).dot(along))
	for i in n:
		var t := 0.5 if n == 1 else float(i) / float(n - 1)
		var spot: Vector3 = a.lerp(b, t)                                          # exact: the user draws where they want them
		out.append({"unit": order[i], "pos": spot, "face": face, "cover": false, "kind": &""})
	return out

func begin(g0: Vector3) -> void:
	active = true; _g0 = g0; _t = 0.0
	var sel: Array[Node3D] = ctl.call("selected_units")
	cands = Cover.find(main.get_world_3d(), main.get("level").get("nav"), g0, _threat_dir(g0, Vector3.ZERO), 7.0) if not sel.is_empty() else []
	_slide = not Cover.nearest(cands, g0, SLIDE_NEAR).is_empty()
	update(1.0, g0)                                                          # a plan exists even for a quick click

# Called each frame while the button is held, with the ground point under the mouse.
func update(dt: float, g: Vector3) -> void:
	if not active: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.12
	var sel_n: int = (ctl.call("selected_units") as Array).size()
	line_mode = not _slide and sel_n >= 2 and Vector2(g.x - _g0.x, g.z - _g0.z).length() > LINE_MIN
	if line_mode:
		line_a = _g0; line_b = g
		plan = compute_line(_g0, g)
		var lnav: Node = main.get("level").get("nav")
		paths.clear()
		for e in plan: paths[e.unit] = lnav.call("path", (e.unit as Node3D).global_position, e.pos)
		_ghosts_update()
		return
	var dest := g if _slide else _g0
	var face := Vector3.ZERO
	if not _slide and Vector2(g.x - _g0.x, g.z - _g0.z).length() > 2.0: face = g - _g0       # drag in the open: turn the squad
	if _slide or cands.is_empty():
		var sel: Array[Node3D] = ctl.call("selected_units")
		if not sel.is_empty(): cands = Cover.find(main.get_world_3d(), main.get("level").get("nav"), dest, _threat_dir(dest, face), 7.0)
	plan = compute(dest, face, true)
	var nav: Node = main.get("level").get("nav")
	paths.clear()
	for e in plan: paths[e.unit] = nav.call("path", (e.unit as Node3D).global_position, e.pos)
	_ghosts_update()

func commit(queued: bool) -> void:
	if not active: return
	var i := 0
	for e in plan:
		var c := Cmd.move(e.pos, queued, e.face if (e.face as Vector3).length() > 0.01 else Vector3.ZERO, e.cover as bool)
		if ctl.call("all_stealth"): c["delay"] = i * 0.7                  # leave one at a time, not as a tight group
		(e.unit as Node).call("order", c); i += 1
	cancel()

func cancel() -> void:
	line_mode = false
	active = false; plan.clear(); cands.clear(); paths.clear()
	for gh in _ghosts: gh.visible = false

func _ghosts_update() -> void:
	while _ghosts.size() < plan.size():
		var g := MeshInstance3D.new(); g.material_override = _gmat; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.mesh = CapsuleMesh.new(); main.add_child(g)
		var arrow := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.12, 0.12, 0.7); arrow.mesh = bm; arrow.position = Vector3(0, 0.3, -0.55); g.add_child(arrow)   # points where the unit will face
		_ghosts.append(g)
	for i in _ghosts.size():
		var gh := _ghosts[i]
		gh.visible = i < plan.size()
		if i >= plan.size(): continue
		var e := plan[i]
		var h := 1.0 if e.cover else 1.8                                   # crouched at cover, standing in the open
		(gh.mesh as CapsuleMesh).radius = 0.35; (gh.mesh as CapsuleMesh).height = h
		var f: Vector3 = e.face
		gh.global_position = (e.pos as Vector3) + Vector3(0, h * 0.5, 0)
		gh.rotation.y = atan2(-f.x, -f.z) if f.length() > 0.01 else 0.0

# Screen-space part: route lines and cover shields, drawn by the controller's overlay.
func draw(c: Control, cam: Camera3D) -> void:
	if active and line_mode and not cam.is_position_behind(line_a) and not cam.is_position_behind(line_b):
		c.draw_line(cam.unproject_position(line_a + Vector3(0, 0.1, 0)), cam.unproject_position(line_b + Vector3(0, 0.1, 0)), Color(1.0, 0.95, 0.4, 0.9), 2.0)
	if active and not line_mode:
		for cv in cands:
			var p := cam.unproject_position((cv.pos as Vector3) + Vector3(0, 0.8, 0))
			var col := Color(0.4, 0.85, 1.0, 0.9) if cv.kind == &"high" else Color(0.95, 0.85, 0.35, 0.9)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -7), p + Vector2(6, -7), p + Vector2(6, 1), p + Vector2(0, 8), p + Vector2(-6, 1)]), col)
	if active:
		for u in paths:
			_line(c, cam, paths[u] as PackedVector3Array, Color(0.4, 0.9, 1.0, 0.8))
	for u: Node3D in ctl.call("selected_units"):                             # routes of orders already given
		var pts: Variant = u.call("route")
		if pts != null: _line(c, cam, pts as PackedVector3Array, Color(0.5, 1.0, 0.5, 0.45))

func _line(c: Control, cam: Camera3D, pts: PackedVector3Array, col: Color) -> void:
	if pts.size() < 2: return
	var flat := PackedVector2Array()
	for p in pts:
		if cam.is_position_behind(p): return
		flat.append(cam.unproject_position(p + Vector3(0, 0.1, 0)))
	c.draw_polyline(flat, col, 1.5)
