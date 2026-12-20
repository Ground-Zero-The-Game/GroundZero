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
var use_cover: bool = true          # R6: cover is the default for a move order; Alt on the click turns it off
const LINE_SNAP := 1.5              # a line spot moves onto cover this near (the line keeps its shape)
var line_mode: bool = false         # R6: dragging in the open with 2+ units: they spread evenly along the dragged line
var line_a: Vector3 = Vector3.ZERO
var line_b: Vector3 = Vector3.ZERO
var _reach: float = 0.0
var curve: PackedVector3Array = PackedVector3Array()   # the drawn path of the cursor (ground points), first point = where the button went down
const SAMPLE_STEP := 0.5
const LINE_MIN := 2.5               # metres of drag before a press becomes a line (less is a click)
var _t: float = 0.0
var _cands_for: Vector3 = Vector3(1e9, 0, 0)
var _last_g: Vector3 = Vector3(1e9, 0, 0)
var _path_for: Dictionary = {}      # unit -> the spot its route was last planned to (routes are re-planned only when the spot moves)
static var _sil: Dictionary = {}    # silhouette textures: &"stand" and &"crouch"
var _ghosts: Array[MeshInstance3D] = []
var _gmat: StandardMaterial3D

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m
	_gmat = StandardMaterial3D.new(); _gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _gmat.albedo_color = Color(0.3, 0.9, 1.0, 0.6); _gmat.no_depth_test = true

# Which way the danger lies: toward the nearest zombie, else the way the squad is heading (so cover works in a quiet street too).
func _travel_from_squad(dest: Vector3) -> Vector3:
	var sel: Array[Node3D] = ctl.call("selected_units")
	if sel.is_empty(): return Vector3.ZERO
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	mid /= sel.size()
	var t := dest - mid; t.y = 0.0
	return t

func _threat_dir(dest: Vector3, fallback: Vector3) -> Vector3:
	var z: Node3D = main.call("nearest_zombie", dest, THREAT_RANGE)
	if z != null: return z.global_position - dest
	return fallback

# Where each selected unit should stand for an order to `dest`, facing `face` (zero: toward the threat or travel).
# Pure computation; also used for plain right-click orders.
func compute(dest: Vector3, face: Vector3, with_cover: bool) -> Array[Dictionary]:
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
		if with_cover:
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
	var sp: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state                         # a clear straight line needs no path query (snap and path cost ~1-2 ms each)
	if sp.intersect_ray(PhysicsRayQueryParameters3D.create(centre + Vector3(0, 0.5, 0), spot + Vector3(0, 0.5, 0), 1)).is_empty() and absf(spot.y - centre.y) < 0.3: return spot
	var c: Vector3 = nav.call("snap", centre)
	if _direct(nav, c, spot): return spot
	var cands: Array[Vector3] = []
	for ring in [1.5, 3.0, 4.5, 6.0]:
		for k in 12: cands.append(centre + Vector3(cos(TAU * k / 12.0), 0.0, sin(TAU * k / 12.0)) * ring)
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(spot) < b.distance_squared_to(spot))
	for cand in cands:
		var clear := true
		for o in placed: if Vector2(o.pos.x - cand.x, o.pos.z - cand.z).length() < 1.6: clear = false; break
		if clear and _direct(nav, c, cand): return nav.call("snap", cand)
	return c

func _direct(nav: Node, from: Vector3, to: Vector3) -> bool:
	var on: Vector3 = nav.call("snap", to)
	if Vector2(on.x - to.x, on.z - to.z).length() > 1.5: return false          # off the mesh: inside something
	var pth: PackedVector3Array = nav.call("path", from, on)
	var length := 0.0
	for i in range(1, pth.size()): length += pth[i].distance_to(pth[i - 1])
	return length <= Vector2(on.x - from.x, on.z - from.z).length() * 1.8 + 3.0

# Freehand line move: the selected units spread evenly ALONG THE DRAWN CURVE by arc length, both ends included (2 units: one at
# each end of the drawing). The curve is the cursor path sampled every ~0.5 m while the button is held, so jitter is ignored.
# A straight drag is just the simplest curve. Spots go to units sorted by where they stand along the curve's chord, so paths do not
# cross. They face across the curve, away from the side the squad comes from (toward the threat when one is near).
func compute_curve(pts: PackedVector3Array) -> Array[Dictionary]:
	var sel: Array[Node3D] = ctl.call("selected_units")
	var out: Array[Dictionary] = []
	var n := sel.size()
	if n == 0 or pts.size() < 2: return out
	var a := pts[0]; var b := pts[pts.size() - 1]
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var along := dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
	var chord_normal := Vector3(-along.z, 0.0, along.x)
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	mid /= n
	var side := -1.0 if (mid - (a + b) * 0.5).dot(chord_normal) < 0.0 else 1.0               # away from the side the squad stands on
	var face_sign := -side
	var threat := _threat_dir((a + b) * 0.5, Vector3.ZERO)
	if threat.length() > 0.01: face_sign = 1.0 if threat.dot(chord_normal) > 0.0 else -1.0
	# cumulative arc length
	var cum := PackedFloat32Array(); cum.resize(pts.size()); cum[0] = 0.0
	for i in range(1, pts.size()): cum[i] = cum[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	var total := cum[pts.size() - 1]
	var taken: Array = []
	var order: Array = sel.duplicate()
	order.sort_custom(func(p: Node3D, q: Node3D) -> bool: return (p.global_position - a).dot(along) < (q.global_position - a).dot(along))
	var seg := 1
	for i in n:
		var target := 0.5 * total if n == 1 else total * float(i) / float(n - 1)
		while seg < pts.size() - 1 and cum[seg] < target: seg += 1
		var span := maxf(cum[seg] - cum[seg - 1], 0.0001)
		var t := clampf((target - cum[seg - 1]) / span, 0.0, 1.0)
		var spot: Vector3 = pts[seg - 1].lerp(pts[seg], t)                           # exact: the user draws where they want them
		var tan := Vector3(pts[seg].x - pts[seg - 1].x, 0.0, pts[seg].z - pts[seg - 1].z)
		tan = tan.normalized() if tan.length() > 0.001 else along
		var nrm := Vector3(-tan.z, 0.0, tan.x)
		if nrm.dot(chord_normal) < 0.0: nrm = -nrm                                    # local normal on the chord's side, then pick the facing side
		var face := nrm * face_sign
		var entry := {"unit": order[i], "pos": spot, "face": face, "cover": false, "kind": &""}
		if use_cover:
			var c := Cover.nearest(cands, spot, LINE_SNAP, taken)
			if not c.is_empty(): taken.append(c); entry.pos = c.pos; entry.cover = true; entry.kind = c.kind; entry.face = c.dir
		out.append(entry)
	return out

# Called every frame while the button is held with the ground point under the mouse: records the drawn path (cheap).
func sample(g: Vector3) -> void:
	if not active: return
	if curve.is_empty(): curve.append(_g0)
	_reach = maxf(_reach, Vector2(g.x - _g0.x, g.z - _g0.z).length())                  # how far the drawing strayed from where it started (a loop is still a drawing)
	if Vector2(g.x - curve[curve.size() - 1].x, g.z - curve[curve.size() - 1].z).length() >= SAMPLE_STEP:
		curve.append(g)
		if curve.size() > 400:                                                    # a very long drawing: keep every other point
			var thin := PackedVector3Array()
			for i in range(0, curve.size(), 2): thin.append(curve[i])
			curve = thin

func begin(g0: Vector3, cover_on: bool = true) -> void:
	active = true; _g0 = g0; _t = 0.0; use_cover = cover_on
	curve = PackedVector3Array([g0]); _reach = 0.0
	var sel: Array[Node3D] = ctl.call("selected_units")
	cands = Cover.find(main.get_world_3d(), main.get("level").get("nav"), g0, _threat_dir(g0, _travel_from_squad(g0)), 7.0) if (not sel.is_empty() and cover_on) else ([] as Array[Dictionary])
	_slide = not Cover.nearest(cands, g0, SLIDE_NEAR).is_empty()
	update(1.0, g0)                                                          # a plan exists even for a quick click

# Called each frame while the button is held, with the ground point under the mouse.
func update(dt: float, g: Vector3) -> void:
	if not active: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.2
	if g.distance_to(_last_g) < 0.4 and not plan.is_empty() and dt < 0.9: return                      # the mouse has not moved: nothing to recompute
	_last_g = g
	var sel_n: int = (ctl.call("selected_units") as Array).size()
	_reach = maxf(_reach, Vector2(g.x - _g0.x, g.z - _g0.z).length())
	line_mode = not _slide and sel_n >= 2 and _reach > LINE_MIN
	if line_mode:
		line_a = _g0; line_b = g
		if use_cover and g.distance_to(_cands_for) > 1.5:                                          # cover along the whole line, refreshed when the end moves
			_cands_for = g
			cands = Cover.find(main.get_world_3d(), main.get("level").get("nav"), (_g0 + g) * 0.5, _threat_dir((_g0 + g) * 0.5, _travel_from_squad(g)), minf(8.0, _g0.distance_to(g) * 0.5 + 3.0))
		var live := curve.duplicate()                                      # the drawn path plus the cursor's current spot as its end
		if live.is_empty(): live.append(_g0)
		if Vector2(g.x - live[live.size() - 1].x, g.z - live[live.size() - 1].z).length() > 0.05: live.append(g)
		plan = compute_curve(live)
		var lnav: Node = main.get("level").get("nav")
		_plan_paths(lnav)
		_ghosts_update()
		return
	var dest := g if _slide else _g0
	var face := Vector3.ZERO
	if not _slide and Vector2(g.x - _g0.x, g.z - _g0.z).length() > 2.0: face = g - _g0       # drag in the open: turn the squad
	if _slide or cands.is_empty():
		var sel: Array[Node3D] = ctl.call("selected_units")
		if not sel.is_empty() and use_cover: cands = Cover.find(main.get_world_3d(), main.get("level").get("nav"), dest, _threat_dir(dest, face if face.length() > 0.01 else _travel_from_squad(dest)), 7.0)
	plan = compute(dest, face, use_cover)
	var nav: Node = main.get("level").get("nav")
	_plan_paths(nav)
	_ghosts_update()

func _plan_paths(nav: Node) -> void:
	var budget := 2                                                  # a route query costs ~1.5 ms: at most two per update, the rest next time
	for e in plan:
		var spot: Vector3 = e.pos
		var prev: Variant = _path_for.get(e.unit)
		if prev == null or (prev as Vector3).distance_to(spot) > 0.5 or not paths.has(e.unit):
			if budget <= 0: _t = 0.0; continue                       # leftover units are routed on the next tick
			budget -= 1
			paths[e.unit] = nav.call("path", (e.unit as Node3D).global_position, spot); _path_for[e.unit] = spot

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
	curve = PackedVector3Array()
	_last_g = Vector3(1e9, 0, 0); _path_for.clear()
	active = false; plan.clear(); cands.clear(); paths.clear()
	for gh in _ghosts: gh.visible = false

# A flat person-shaped silhouette that always faces the camera (billboard), standing or crouched, with an arrow on the ground
# for the facing. Two small textures, one quad per unit: cheap.
static func _silhouette(crouch: bool) -> ImageTexture:
	var key: StringName = &"crouch" if crouch else &"stand"
	if _sil.has(key): return _sil[key]
	var w := 64; var h := 128 if not crouch else 80
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var white := Color(1, 1, 1, 1)
	var disc := func(cx: int, cy: int, r: int) -> void:
		for y in range(cy - r, cy + r + 1):
			for x in range(cx - r, cx + r + 1):
				if x >= 0 and y >= 0 and x < w and y < h and (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r: img.set_pixel(x, y, white)
	if not crouch:
		disc.call(32, 15, 11)
		img.fill_rect(Rect2i(28, 24, 8, 8), white)
		img.fill_rect(Rect2i(19, 30, 26, 50), white)                  # torso
		img.fill_rect(Rect2i(11, 32, 8, 42), white); img.fill_rect(Rect2i(45, 32, 8, 42), white)       # arms
		img.fill_rect(Rect2i(21, 80, 10, 46), white); img.fill_rect(Rect2i(33, 80, 10, 46), white)     # legs
	else:
		disc.call(30, 13, 11)
		img.fill_rect(Rect2i(17, 24, 26, 26), white)                  # hunched torso
		img.fill_rect(Rect2i(40, 28, 18, 8), white)                   # arms forward
		img.fill_rect(Rect2i(17, 50, 34, 12), white)                  # thighs
		img.fill_rect(Rect2i(17, 62, 11, 16), white); img.fill_rect(Rect2i(36, 62, 11, 16), white)     # shins
	var t := ImageTexture.create_from_image(img)
	_sil[key] = t
	return t

func _ghosts_update() -> void:
	while _ghosts.size() < plan.size():
		var g := MeshInstance3D.new(); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := QuadMesh.new(); g.mesh = q
		var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; mat.albedo_color = Color(0.3, 0.9, 1.0, 0.7); mat.no_depth_test = true
		g.material_override = mat; main.add_child(g)
		var arrow := MeshInstance3D.new(); var bm := PrismMesh.new(); bm.size = Vector3(0.5, 0.8, 0.04); arrow.mesh = bm        # flat triangle on the ground, pointing the way the unit will face
		arrow.rotation = Vector3(-PI / 2.0, 0.0, 0.0); arrow.position = Vector3(0, 0.05, -0.9); arrow.material_override = _gmat; arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(arrow); _ghosts.append(g)
	for i in _ghosts.size():
		var gh := _ghosts[i]
		gh.visible = i < plan.size()
		if i >= plan.size(): continue
		var e := plan[i]
		var crouch: bool = e.cover
		var h := 1.0 if crouch else 1.8                                    # crouched at cover, standing in the open
		(gh.mesh as QuadMesh).size = Vector2(0.9, h)
		(gh.material_override as StandardMaterial3D).albedo_texture = _silhouette(crouch)
		var f: Vector3 = e.face
		gh.global_position = (e.pos as Vector3) + Vector3(0, h * 0.5, 0)
		gh.rotation.y = atan2(-f.x, -f.z) if f.length() > 0.01 else 0.0
		(gh.get_child(0) as Node3D).position = Vector3(0, -h * 0.5 + 0.05, -0.9)           # arrow stays on the ground whatever the height

# Screen-space part: route lines and cover shields, drawn by the controller's overlay.
func draw(c: Control, cam: Camera3D) -> void:
	if active and line_mode and curve.size() >= 2:
		var flat := PackedVector2Array()
		for p in curve:
			if cam.is_position_behind(p): flat.clear(); break
			flat.append(cam.unproject_position(p + Vector3(0, 0.1, 0)))
		if flat.size() >= 2: c.draw_polyline(flat, Color(1.0, 0.95, 0.4, 0.9), 2.0)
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
