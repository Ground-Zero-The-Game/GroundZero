extends Node
# RTS mode (Tab): camera, selection, orders and the HUD overlay. main.gd owns the view switch and calls
# enter()/leave(); everything about the squad lives here. Units are rts/unit.gd, orders rts/command.gd.
const Unit := preload("res://rts/unit.gd")
const Pilot := preload("res://rts/pilot.gd")
const Bar := preload("res://rts/bar.gd")
const Preview := preload("res://rts/preview.gd")
const Fog := preload("res://rts/fog.gd")
const Buildings := preload("res://rts/building.gd")
const Job := preload("res://rts/job.gd")
const Recruit := preload("res://rts/recruit.gd")
const Widgets := preload("res://ui/widgets.gd")
const Roofs := preload("res://rts/roofs.gd")
const LineOrder := preload("res://rts/line_order.gd")
const Sounds := preload("res://rts/rts_sounds.gd")
const Ghost := preload("res://rts/ghost.gd")
const CoverMap := preload("res://rts/cover_map.gd")
const LineJob := preload("res://rts/line_job.gd")
const Cmd := preload("res://rts/command.gd")
const MAP_LIMIT := 320.0            # the camera focus stays inside the city box (world/nav.gd BOX)
const H_MIN := 12.0
const H_MAX := 140.0
const DRAG_MIN := 6.0               # pixels before a press becomes a box
const DOUBLE_MS := 350
const NAMES := ["Reyes", "Okafor", "Brandt", "Mori"]
const KEYS := ["chr.squad.0", "chr.squad.1", "chr.squad.2", "chr.squad.3"]

class Overlay extends Control:
	var ctl: Node
	func _draw() -> void: ctl.call("draw_overlay", self)

var main: Node
var units: Array[Node3D] = []       # the squad and, last, the player's pilot (rts/pilot.gd)
var pilot: Node3D
var active: bool = false
var focus: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var height: float = 55.0
var _h_goal: float = 55.0
var _press: Vector2 = Vector2.ZERO
var _down: bool = false
var _drag: bool = false
var _mouse: Vector2 = Vector2.ZERO
var _last_click_ms: int = 0
var _pan: bool = false
var _overlay: Overlay
var _panel: Label
var _bar: Bar
var preview: Preview
var fog: Fog
var buildings := Buildings.new()
var outposts: Dictionary = {}            # building name -> {pos, level, node}: buildings claimed as outposts (radio table set up)
signal outpost_claimed(bname: String, pos: Vector3)      # hook for the base builder (Bases thread): unlock the build menu here
var building_state: Dictionary = {}      # name -> {cleared, looted, barricaded}: what the squad has done there
var loot_log: Array[Dictionary] = []     # rooms searched: {building, tag, pos}. The loot system (economy) reads these when it exists.
var planks: Array[Node3D] = []           # placeholder planks (art key prop.planks) put up by barricade orders
var recruiting: Recruit
var roofs: Roofs
var sounds: Sounds
var line_order: LineOrder                 # the drag-to-build drawing (ghost, cost)
var lines: Array[LineJob] = []            # built or being built drag-lines (sandbag walls)
var _line_id: int = 0
var _line_down: bool = false              # the build drag is held
var _ui_t: float = 0.0
var _live_cache: Array[Node3D] = []
var _live_frame: int = -1
var _job: Job
var _job_id: int = 0
var _rmb_building: String = ""           # right button went down on a building: tap = clear, hold = radial menu
var _rmb_t: float = 0.0
var _radial: bool = false
var _radial_at: Vector2 = Vector2.ZERO
var fog_enabled: bool = true
var _rmb: bool = false
var _rmb_queued: bool = false
var stats: Resource = preload("res://rts/rts.tres")
var formation_kind: StringName = &"line"
var _mode: StringName = &""             # a pending order that needs map clicks: amove, patrol
var _patrol_pts: Array[Vector3] = []
var _ambush_id: int = 0

func setup(m: Node) -> void:
	main = m
	var cl := CanvasLayer.new(); cl.layer = 5; add_child(cl)
	_overlay = Overlay.new(); _overlay.ctl = self; _overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; _overlay.visible = false; cl.add_child(_overlay)
	_panel = Label.new(); _panel.position = Vector2(16, 0); _panel.add_theme_font_size_override("font_size", 16)
	_panel.add_theme_color_override("font_outline_color", Color.BLACK); _panel.add_theme_constant_override("outline_size", 5)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); _panel.position = Vector2(16, -146); _panel.visible = false; cl.add_child(_panel)
	preview = Preview.new(); add_child(preview); preview.setup(self, m)
	fog = Fog.new(); add_child(fog); fog.setup(self, m)
	recruiting = Recruit.new(); add_child(recruiting); recruiting.setup(self, m)
	roofs = Roofs.new(); add_child(roofs); roofs.setup(self, m)
	line_order = LineOrder.new(); add_child(line_order); line_order.setup(self, m)
	sounds = Sounds.new(); add_child(sounds); sounds.setup(self)
	var dr: Node = m.get("data_reload")                                       # live tuning: .tres edits land while the game runs (docs/live-dev-plan.md)
	if dr != null: dr.connect("reloaded", func(paths: Array) -> void: _on_data_reloaded(paths))
	_bar = Bar.new(); cl.add_child(_bar); _bar.setup(self); _bar.visible = false

# --- the squad ---------------------------------------------------------------------
func spawn_squad(start: Vector3, weapon: Resource) -> void:
	var count := mini(stats.get("starting_squad") as int, KEYS.size())
	var spots: Array[Vector3] = main.get("level").call("spawn_spots", start, maxi(count, 1), 2.5, 7.0, 0.6, 1.6)
	for i in count:
		var u := Unit.new(); main.add_child(u)
		u.global_position = spots[i] if i < spots.size() else start + Vector3(2.0 + i * 1.5, 0.0, 2.0)
		u.setup_unit(main, KEYS[i], NAMES[i], weapon, 80.0)
		units.append(u); (main.get("squad") as Array[Node3D]).append(u)
		u.tree_exiting.connect(func() -> void: units.erase(u))
	var pl := Pilot.new(); pl.setup(main, main.get("player") as Node3D)       # the player is a squad member in RTS mode
	pilot = pl; units.append(pl)

# Creative mode (ui/game_mode.gd): `n` more squads of 4, each standing round the player in its own ring, named like "Reyes 2".
func spawn_extra_squads(n: int) -> void:
	n = clampi(n, 0, 4)                                              # 16 extra units is the most the frame budget is meant for
	var start: Vector3 = (main.get("player") as Node3D).global_position
	var weapon := load("res://weapons/rifle.tres") as Resource
	for sq in n:
		var spots: Array[Vector3] = main.get("level").call("spawn_spots", start, 4, 5.0 + sq * 2.0, 12.0 + sq * 3.0, 0.6, 1.6)
		for i in 4:
			var u := Unit.new(); main.add_child(u)
			u.global_position = spots[i] if i < spots.size() else start + Vector3(4.0 + sq * 2.0 + i * 1.5, 0.0, 4.0)
			u.setup_unit(main, KEYS[i], "%s %d" % [NAMES[i], sq + 2], weapon, 80.0)
			units.insert(maxi(units.size() - 1, 0), u)                          # the player's pilot stays last
			(main.get("squad") as Array[Node3D]).append(u)
			u.tree_exiting.connect(func() -> void: units.erase(u))

# --- recruiting (hook for survival mode, backlog S1) -------------------------------------------------------------
# Someone joins the squad. The game decides WHEN (a rescue, a trade, a conversation that goes well: it should be earned); this only
# makes the member. spec: {name, art_key (default a squad model), hp (80), pos (a spot; default beside the player), weapon (resource)}.
func recruit(spec: Dictionary) -> Node3D:
	var pos: Vector3 = spec.get("pos", (main.get("player") as Node3D).global_position + Vector3(2.0, 0.0, 2.0))
	var u := Unit.new(); main.add_child(u); u.global_position = pos
	var key: String = spec.get("art_key", KEYS[units.size() % KEYS.size()])
	u.set("follow", true)
	u.set_meta("recruit_art_key", key)                                    # to_data saves every recruit (the starting squad is respawned by the game itself)
	u.setup_unit(main, key, spec.get("name", "Survivor") as String, (spec.get("weapon", load("res://weapons/rifle.tres")) as Resource), spec.get("hp", 80.0) as float)
	units.insert(maxi(units.size() - 1, 0), u)                              # the player's pilot stays last
	(main.get("squad") as Array[Node3D]).append(u)
	u.tree_exiting.connect(func() -> void: units.erase(u))
	_say("%s joined your squad." % u.get("unit_name"))
	return u

# Someone leaves the squad (dismissed, left, captured). Removes them from the lists and the world.
func dismiss(u: Node3D) -> void:
	if u == pilot or not is_instance_valid(u): return
	units.erase(u); (main.get("squad") as Array[Node3D]).erase(u)
	_live_frame = -1
	_say("%s left your squad." % u.get("unit_name"))
	u.queue_free()

# Survival mode: you begin alone. The starting squad leaves, and the world gets a few survivors to win over (rts/recruit.gd).
func start_alone() -> void:
	for u in units.duplicate():
		if u != pilot and is_instance_valid(u): units.erase(u); (main.get("squad") as Array[Node3D]).erase(u); u.queue_free()
	_live_frame = -1                                                   # the unit list changed: drop this frame's cache
	select([pilot])
	recruiting.spawn_rare(recruiting.rules.get("spawn_count") as int)
	_say("You are alone. Find survivors: walk up to one and hold E.")

func is_alone() -> bool: return live_units().size() <= 1

func live_units() -> Array[Node3D]:
	var fr := Engine.get_process_frames()
	if fr == _live_frame: return _live_cache                          # several callers per frame share one scan
	var out: Array[Node3D] = []
	for u in units:
		if is_instance_valid(u) and not (u.get("dead") as bool): out.append(u)
	_live_cache = out; _live_frame = fr
	return out

func selected_units() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for u in live_units():
		if u.get("selected") as bool: out.append(u)
	return out

func select(list: Array, add: bool = false) -> void:
	if not add:
		for u in units:
			if is_instance_valid(u): u.set("selected", false)
	var newly := 0
	for u in list:
		if is_instance_valid(u) and not (u.get("dead") as bool):
			if not (u.get("selected") as bool): newly += 1
			u.set("selected", true)
	if newly > 0 and active: sounds.play(&"select")

# --- orders ------------------------------------------------------------------------
# One order for the whole selection: each gets a formation spot (nearest unit takes the nearest spot).
func order_move(pos: Vector3, queued: bool = false) -> void:
	for e in preview.compute(pos, Vector3.ZERO, false): (e.unit as Node).call("order", Cmd.move(e.pos, queued))

# Attack-move: same spread, each walks with eyes open (stops to shoot what it sees).
func order_attack_move(pos: Vector3, queued: bool = false) -> void:
	for e in preview.compute(pos, Vector3.ZERO, false): (e.unit as Node).call("order", Cmd.attack_move(e.pos, queued))

# A ripple on the ground where an order was confirmed: a pooled ring that grows and fades in 0.5 s (no allocations after the pool exists).
const PING_SHADER := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, blend_mix;\ninstance uniform float age = 0.0;\nvoid fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p); float ring = smoothstep(age - 0.12, age, r) * (1.0 - smoothstep(age, age + 0.06, r)); ALBEDO = vec3(0.6, 1.0, 0.65); ALPHA = ring * (1.0 - age) * 0.9; }"
var _pings: Array[MeshInstance3D] = []
var _ping_age: Array[float] = []
var _ping_next: int = 0
func ping(pos: Vector3) -> void:
	sounds.play(&"order")
	if _pings.is_empty():
		var sh := Shader.new(); sh.code = PING_SHADER
		var mat := ShaderMaterial.new(); mat.shader = sh
		for _i in 16:
			var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2.4, 2.4); qm.orientation = PlaneMesh.FACE_Y
			mi.mesh = qm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false
			main.add_child(mi); _pings.append(mi); _ping_age.append(1.0)
	var i := _ping_next; _ping_next = (_ping_next + 1) % _pings.size()
	_pings[i].global_position = pos + Vector3(0, 0.08, 0); _pings[i].visible = true; _ping_age[i] = 0.0
	_pings[i].set_instance_shader_parameter("age", 0.0)

func _tick_pings(dt: float) -> void:
	for i in _pings.size():
		if _ping_age[i] >= 1.0: continue
		_ping_age[i] += dt * 2.0
		if _ping_age[i] >= 1.0: _pings[i].visible = false
		else: _pings[i].set_instance_shader_parameter("age", _ping_age[i])

# --- drag-to-build lines (sandbags first; docs/design-procedural-barricades.md) -----------------------------------------
# B toggles build mode: hold the left button and drag a line, release builds it (the selected squad lays the bags), right-click or Esc cancels.
func toggle_build() -> void:
	if _mode == &"build": _end_build(); return
	if selected_units().is_empty() or (selected_units().size() == 1 and selected_units()[0] == pilot): _say("Select squad members first: they lay the bags."); return
	grant_sandbags()
	_mode = &"build"; _say("BUILD: hold left mouse and drag a line of sandbags (1-4 sets the height), release to build, right-click cancels.")

func _end_build() -> void:
	if _mode == &"build": sounds.play(&"cancel")
	_mode = &""; _line_down = false; line_order.cancel()

func order_line(data: Dictionary) -> Object:
	if data.is_empty(): return null
	var sel: Array[Node3D] = []
	for u in selected_units(): if u != pilot: sel.append(u)
	if sel.is_empty(): for u in live_units(): if u != pilot: sel.append(u)
	if sel.is_empty(): _say("No one to build it."); return null
	_line_id += 1
	var j := LineJob.new(); j.start(self, main, _line_id, sel, data.result as Dictionary)
	lines.append(j)
	sounds.play(&"build")
	_say("Building a sandbag wall: %d bags, %d builders." % [(data.result as Dictionary).count, sel.size()])
	return j

# Prototype stock so there is something to build with until looting/crafting makes sandbags: the first time build mode opens with none, 60 appear
# (placeholder, and only then, so a normal game's inventory is not touched).
var _sandbags_granted: bool = false
func grant_sandbags() -> void:
	var inv: Object = main.get("player_inv")
	if _sandbags_granted or inv == null: return
	_sandbags_granted = true
	if (inv.call("count", "sandbag") as int) == 0: inv.call("add", "sandbag", 60)

func take_item(id: String, n: int) -> bool:
	var inv: Object = main.get("player_inv")
	if inv == null or (inv.call("count", id) as int) < n: return false
	var left := n
	var slots := inv.get("slots") as Array
	var i := slots.size() - 1
	while i >= 0 and left > 0:
		if slots[i]["id"] == id: left -= inv.call("remove_at", i, left) as int
		i -= 1
	return true

# --- building orders (O1-O4) ---------------------------------------------------------
const RADIAL := [["Clear", &"clear"], ["Loot", &"loot"], ["Barricade", &"barricade"], ["Outpost", &"outpost"]]

# kind: &"clear" (sweep every room), &"loot" (clear, then search each room), &"barricade" (clear, loot, then board up each room),
# &"outpost" (barricade, then set up the radio table that claims the building as your outpost; ordered again it upgrades).
func order_building(bname: String, kind: StringName) -> void:
	var sel: Array[Node3D] = []
	for u in selected_units(): if u != pilot: sel.append(u)
	if sel.is_empty(): _say("Select squad members first (the player cannot clear buildings)."); return
	if kind == &"outpost" and outposts.has(bname): upgrade_outpost(bname); return
	if not buildings.ready(main.get("level")): _say("The map is still loading: try again in a moment."); return
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	var route: Array[Vector3] = []
	var rdata: Array[Dictionary] = []
	var sweep: Object = main.get("level").get("sweep")                   # World's rooms in sweep order (ground floor up), skipping cleared ones
	if sweep != null:
		for r: Dictionary in sweep.call("rooms", bname):
			var en: Vector3 = r.entry
			if Vector2(en.x - (r.center as Vector3).x, en.z - (r.center as Vector3).z).length() > 2.5 or sweep.call("is_cleared", bname, r.idx as int): continue
			route.append(en); rdata.append(r)
	if route.is_empty(): route.assign(buildings.routes(bname, mid / sel.size(), 1)[0] as Array)
	if route.is_empty(): _say("No rooms the squad can walk to in that building."); return
	var verb := {&"clear": "Clearing", &"loot": "Looting", &"barricade": "Barricading", &"outpost": "Claiming"}.get(kind, "Working on") as String
	_say("%s the building: %d rooms, %d units." % [verb, route.size(), sel.size()])
	_job_id += 1
	var j := Job.new()
	j.room_data = rdata
	j.start(self, main, _job_id, bname, kind, sel, route)
	_job = j

# The squad finished clearing, looting and boarding the building and sets a radio on a table in its first room: it is now an outpost.
# Placeholder look (art key prop.radio_table); the claim is the data in `outposts`, the base builder listens to outpost_claimed.
func establish_outpost(bname: String, pos: Vector3, quiet: bool = false) -> void:
	if outposts.has(bname): return
	var node := Node3D.new(); main.add_child(node); node.global_position = pos
	var tb := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(1.2, 0.8, 0.7); tb.mesh = tm; tb.position.y = 0.4
	var radio := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.4, 0.25, 0.2); radio.mesh = rm; radio.position = Vector3(0.2, 0.93, 0)
	var m1 := StandardMaterial3D.new(); m1.albedo_color = Color(0.4, 0.3, 0.2); tb.material_override = m1
	var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(0.15, 0.2, 0.15); radio.material_override = m2
	node.add_child(tb); node.add_child(radio)
	outposts[bname] = {"pos": pos, "level": 1, "node": node}
	outpost_claimed.emit(bname, pos)
	if not quiet: _say("Outpost established: the radio is up. Right-click the building again to upgrade (level 1 of %d)." % (stats.get("outpost_max") as int))

func upgrade_outpost(bname: String, quiet: bool = false) -> void:
	var o: Dictionary = outposts[bname]
	if (o.level as int) >= (stats.get("outpost_max") as int): _say("This outpost is already at level %d." % (stats.get("outpost_max") as int)); return
	o.level = (o.level as int) + 1
	var flag := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(0.1, 0.1, 0.1) ; flag.mesh = fm     # a pip per level on the table
	flag.position = Vector3(-0.5 + 0.1 * ((o.level as int) - 1), 0.85, 0.25); (o.node as Node3D).add_child(flag)
	if not quiet: _say("Outpost upgraded to level %d of %d." % [o.level, (stats.get("outpost_max") as int)])

# rts.tres and recruit_rules.tres are reloaded in place (same objects), so everything that reads them per use is current at once;
# only values cached at setup need a nudge: the fog mask grid depends on fog_cell.
func _on_data_reloaded(paths: Array) -> void:
	for p in paths: if String(p).begins_with("res://rts/"): fog.reconfigure(); return

# Save/load (ui/save.gd calls these): outposts by building name, and what each building has had done. Plain arrays and numbers (JSON).
func to_data() -> Dictionary:
	var ops := {}
	for bn: String in outposts:
		var o: Dictionary = outposts[bn]; var p: Vector3 = o.pos
		ops[bn] = {"pos": [p.x, p.y, p.z], "level": o.level}
	var states := {}
	for bn: String in building_state:
		var st: Dictionary = building_state[bn]
		states[bn] = {"cleared": st.get("cleared", false), "looted": st.get("looted", false), "barricaded": st.get("barricaded", false)}
	var recs: Array = []
	for u in units:
		if is_instance_valid(u) and u.has_meta("recruit_art_key") and not (u.get("dead") as bool):
			recs.append({"name": u.get("unit_name"), "art_key": u.get_meta("recruit_art_key"), "hp": u.get("hp")})
	return {"outposts": ops, "buildings": states, "recruits": recs, "survivors": recruiting.to_data()}

func from_data(d: Dictionary) -> void:
	for bn: String in outposts.keys():                           # a load replaces the current claims
		if is_instance_valid(outposts[bn].node): (outposts[bn].node as Node).queue_free()
	outposts.clear(); building_state.clear()
	for u in units.duplicate(): if is_instance_valid(u) and u.has_meta("recruit_art_key"): dismiss(u)      # the saved recruits replace the current ones
	for r: Variant in (d.get("recruits", []) as Array):
		var rd := r as Dictionary
		var ru := recruit({"name": str(rd.get("name", "Survivor")), "art_key": str(rd.get("art_key", "chr.squad.1")), "hp": float(rd.get("hp", 80.0))})
		ru.set("hp", float(rd.get("hp", 80.0)))
	if d.has("survivors"): recruiting.from_data(d.survivors as Array)
	for bn: String in (d.get("outposts", {}) as Dictionary):
		var o: Dictionary = d.outposts[bn]; var a: Array = o.get("pos", [0, 0, 0])
		establish_outpost(bn, Vector3(float(a[0]), float(a[1]), float(a[2])), true)
		for _k in maxi(int(o.get("level", 1)) - 1, 0): upgrade_outpost(bn, true)
	for bn: String in (d.get("buildings", {}) as Dictionary):
		var st: Dictionary = d.buildings[bn]
		building_state[bn] = {"cleared": bool(st.get("cleared", false)), "looted": bool(st.get("looted", false)), "barricaded": bool(st.get("barricaded", false)), "rooms": []}

# A line on the HUD (toast), so an order never feels like nothing happened.
func _say(text: String) -> void:
	var ui: Object = main.get("hud_ui")
	if ui != null: ui.call("toast", text, 3.0)

func job_active() -> bool: return _job != null and not _job.done

# A container was opened and searched: roll its loot into the colony inventory (rts.tres tables) and flag it searched.
func container_searched(u: Node3D, pos: Vector3, bname: String, cid: int = -1) -> void:
	var cs: Object = main.get("level").get("containers")
	if cid >= 0 and cs != null:                                    # a real container: its own contents go to the colony inventory
		var before: Dictionary = cs.call("contents", cid)
		var inv: Object = main.get("player_inv")
		if inv != null: cs.call("search_now", cid, inv)
		loot_log.append({"building": bname, "tag": (cs.get("list")[cid] as Dictionary).get("tag", ""), "pos": pos, "container": cid})
		var items := load("res://ui/items.gd") as GDScript
		var found := PackedStringArray()
		for k: String in before: found.append("%s x%d" % [(items.call("def", k) as Dictionary)["name"], before[k]])
		var ui: Object = main.get("hud_ui")
		if ui != null: ui.call("toast", "%s searched a %s: %s" % [u.get("unit_name"), (cs.get("list")[cid] as Dictionary).get("name", "container"), ", ".join(found) if not found.is_empty() else "empty"], 3.0)
		return
	var tag := buildings.tag_at(bname, pos) if buildings.tag_at(bname, pos) != "" else _nearest_tag(bname, pos)
	loot_log.append({"building": bname, "tag": tag, "pos": pos})
	_give_loot(u, tag)

func _nearest_tag(bname: String, pos: Vector3) -> String:
	var best := ""; var bd := 1e18
	for r: Dictionary in (buildings.get_building(bname).get("rooms", []) as Array):
		var d := Vector2(r.pos.x - pos.x, r.pos.z - pos.z).length_squared()
		if d < bd: bd = d; best = r.tag as String
	return best

# A window or door slot got another plank stage (1 half, 2 full): put up a placeholder plank for it (art key prop.planks).
func slot_planked(pos: Vector3, stage: int) -> void:
	var pl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.3, 0.12, 0.35) if stage == 1 else Vector3(1.3, 0.5, 0.15); pl.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.45, 0.3, 0.18); pl.material_override = mat
	main.add_child(pl); pl.global_position = pos + Vector3(0, 0.9 + stage * 0.25, 0); planks.append(pl)

func action_done(u: Node3D, action: String, pos: Vector3, bname: String) -> void:
	if action == "loot":
		var tag := buildings.tag_at(bname, pos)
		loot_log.append({"building": bname, "tag": tag, "pos": pos})
		_give_loot(u, tag)
	elif action == "hammer":
		var pl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.3, 0.12, 0.35); pl.mesh = bm   # placeholder look; art key prop.planks
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.45, 0.3, 0.18); pl.material_override = mat
		main.add_child(pl); pl.global_position = pos + Vector3(0, 1.2, 0); planks.append(pl)

# Rolls a room's loot table (rts.tres) into the colony inventory (main.player_inv) and says so on the HUD.
func _give_loot(u: Node3D, tag: String) -> void:
	var tables := stats.get("loot_tables") as Dictionary
	var table: Array = tables.get(tag, tables["default"])
	var found := PackedStringArray()
	var items := load("res://ui/items.gd") as GDScript
	for roll in randi_range(1, 3):
		var row: Array = table[randi() % table.size()]
		var n := randi_range(row[1] as int, row[2] as int)
		var inv: Object = main.get("player_inv")
		if inv != null: n -= inv.call("add", row[0], n) as int                    # add() returns how many did NOT fit
		if n > 0: found.append("%s x%d" % [(items.call("def", row[0]) as Dictionary)["name"], n])
	var ui: Object = main.get("hud_ui")
	if ui != null and not found.is_empty(): ui.call("toast", "%s found: %s" % [u.get("unit_name"), ", ".join(found)], 3.5)

func sequence_done(_u: Node3D, c: Dictionary) -> void:
	var st: Dictionary = building_state.get(c.building, {"cleared": false, "looted": false, "barricaded": false})
	var acts := c.actions as Array
	st.cleared = true
	if acts.has("loot"): st.looted = true
	if acts.has("hammer"): st.barricaded = true
	building_state[c.building] = st

# The building under a ground point (roofs count), or "".
func building_at(g: Vector3) -> String:
	if not buildings.ready(main.get("level")): return ""
	return buildings.at_point(g, 5.0)

func order_hold() -> void:
	for u in selected_units(): u.call("order", Cmd.hold())

# Stealth stance + a zombie: the nearest melee unit (else nearest unit) sneaks up and kills it quietly; the rest hold fire.
func order_takedown(t: Node3D) -> void:
	var best: Node3D = null; var bd := 1e18; var melee := false
	for u in selected_units():
		if u == pilot: continue
		var w: Variant = u.get("weapon")
		var is_m: bool = w != null and w.stats != null and w.stats.weapon_class == "melee"
		var d := u.global_position.distance_squared_to(t.global_position)
		if (is_m and not melee) or (is_m == melee and d < bd): best = u; bd = d; melee = is_m
	if best != null: best.call("order", Cmd.takedown(t))

func all_stealth() -> bool:
	var sel := selected_units()
	if sel.is_empty(): return false
	for u in sel: if u.get("stance") != &"stealth": return false
	return true

func order_attack(t: Node3D, queued: bool = false) -> void:
	for u in selected_units(): u.call("order", Cmd.attack(t, queued))

func order_patrol(points: Array[Vector3], queued: bool = false) -> void:
	var sel := selected_units()
	if sel.is_empty() or points.is_empty(): return
	var mid := Vector3.ZERO
	for u in sel: mid += u.global_position
	mid /= sel.size()
	for u in sel:
		var off := u.global_position - mid; off.y = 0.0
		var pts: Array[Vector3] = [u.global_position]
		for p in points: pts.append(p + off)
		u.call("order", Cmd.patrol(pts, queued))

# Ambush: the selection holds fire where it stands; the first enemy inside the range sets them all off.
func order_ambush() -> void:
	_ambush_id += 1
	for u in selected_units(): u.call("order", Cmd.ambush(_ambush_id, stats.get("ambush_range") as float))

func ambush_fire(group: int) -> void:
	for u in live_units():
		var c := u.get("cmd") as Dictionary
		if c.get("type", &"") == Cmd.AMBUSH and c.get("group", -1) == group: u.call("end_ambush")

func set_formation(kind: StringName) -> void: formation_kind = kind

func cycle_formation() -> void:
	set_formation(Cmd.FORMATIONS[(Cmd.FORMATIONS.find(formation_kind) + 1) % Cmd.FORMATIONS.size()])

func set_stance(st: StringName) -> void:
	for u in selected_units(): u.call("set_stance", st)

func toggle_crouch() -> void:
	var sel := selected_units()
	if sel.is_empty(): return
	var on := not (sel[0].get("crouched") as bool)
	for u in sel: u.call("set_crouch", on)

func centre_on(u: Node3D) -> void: focus = u.global_position

# The bar's command buttons and the hotkeys land here.
func command_button(c: StringName) -> void:
	match c:
		&"hold": order_hold()
		&"stop": order_stop()
		&"ambush": order_ambush()
		&"amove": _mode = &"amove" if not selected_units().is_empty() else &""
		&"patrol": _mode = &"patrol" if not selected_units().is_empty() else &""; _patrol_pts.clear()
		&"build": toggle_build()

func order_stop() -> void:
	for u in selected_units(): u.call("order", Cmd.stop())

# --- picking -----------------------------------------------------------------------
func _cam() -> Camera3D: return main.get("rts_cam") as Camera3D

func ground_under(p: Vector2) -> Variant:
	var c := _cam()
	var o: Vector3 = c.project_ray_origin(p); var d: Vector3 = c.project_ray_normal(p)
	var r: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 800.0, 1))
	return null if r.is_empty() else r.position

func _screen(u: Node3D) -> Vector2: return _cam().unproject_position(u.global_position + Vector3(0, 0.9, 0))

func _on_screen(u: Node3D) -> bool: return not _cam().is_position_behind(u.global_position)

func units_in_rect(r: Rect2) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for u in live_units():
		if _on_screen(u) and r.has_point(_screen(u)): out.append(u)
	return out

func zombie_at(p: Vector2) -> Node3D:
	var best: Node3D = null; var bd := 36.0
	for z in main.get("zombies"):
		if not is_instance_valid(z) or (z.get("dead") as bool) or _cam().is_position_behind(z.global_position): continue
		var d: float = _cam().unproject_position(z.global_position + Vector3(0, 0.9, 0)).distance_to(p)
		if d < bd: bd = d; best = z
	return best

func unit_at(p: Vector2) -> Node3D:
	var best: Node3D = null; var bd := 34.0
	for u in live_units():
		if not _on_screen(u): continue
		var d := _screen(u).distance_to(p)
		if d < bd: bd = d; best = u
	return best

# --- view switch ---------------------------------------------------------------------
func enter() -> void:
	active = true; _down = false; _drag = false
	focus = (main.get("player") as Node3D).global_position
	yaw = 0.0; _h_goal = height
	_overlay.visible = true; _panel.visible = true; _bar.visible = true
	if pilot != null: pilot.call("show_ring", true)
	fog.attach(_cam())
	if not CoverMap.baked: bake_cover()
	for gp: StringName in [&"stand", &"crouch", &"peek_l", &"peek_r"]: Ghost.mesh_for(gp)        # bake the ghost poses now, not on the first drag
	if fog_enabled: fog.enter()

# Every solid collider of the level becomes cover points once (rts/cover_map.gd); call again after the level changes (a streamed region).
func bake_cover() -> void:
	var n := CoverMap.bake(main.get("level"))
	print("RTS cover: %d points from %d shapes in %.0f ms" % [n, CoverMap.shapes_used, CoverMap.bake_ms])

func leave() -> void:
	active = false; _down = false; _drag = false; _pan = false; _rmb = false; preview.cancel()
	if pilot != null: pilot.call("release"); pilot.call("show_ring", false)
	_overlay.visible = false; _panel.visible = false; _bar.visible = false; _mode = &""
	fog.leave()

# --- per frame: camera, HUD -----------------------------------------------------------
func _process(dt: float) -> void:
	if _job != null and _job.tick(dt):
		_say("%s done: %d rooms %s." % ["Building", _job.room_order.size(), {&"clear": "cleared", &"loot": "cleared and searched", &"barricade": "cleared, searched and boarded up", &"outpost": "claimed as an outpost"}.get(_job.kind, "worked")])
		_job = null
	for lj in lines: if not lj.done: lj.tick(dt)
	if not active: return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if Input.is_key_pressed(KEY_Q): yaw -= dt * 1.4
	if Input.is_key_pressed(KEY_E): yaw += dt * 1.4
	var fast := 2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	focus += Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw) * dt * height * 0.9 * fast
	focus.x = clampf(focus.x, -MAP_LIMIT, MAP_LIMIT); focus.z = clampf(focus.z, -MAP_LIMIT, MAP_LIMIT)
	height = lerpf(height, _h_goal, clampf(dt * 10.0, 0.0, 1.0))
	var c := _cam()
	c.global_position = focus + Vector3(0, height, height * 0.55).rotated(Vector3.UP, yaw)
	c.look_at(focus, Vector3.UP)
	if _rmb_building != "":
		_rmb_t += dt
		if _rmb_t > (stats.get("radial_hold") as float): _radial = true
	preview.tick(dt); _tick_pings(dt)
	if _rmb:
		var gp: Variant = ground_under(get_viewport().get_mouse_position())
		if gp != null:
			preview.sample(gp as Vector3)
			preview.update(dt, gp as Vector3)
	_overlay.queue_redraw()
	_ui_t -= dt
	if _ui_t <= 0.0:                                   # the bar and hint text change slowly: 5 times a second is plenty
		_ui_t = 0.2
		_panel.text = _panel_text(); _bar.refresh()

func _panel_text() -> String:
	if is_alone() and _mode == &"": return "ALONE: you have no one to command yet. Find survivors and hold E near them to win them over."
	if _job != null and not _job.done: return "JOB (%s): room %d of %d, %s" % [_job.kind, mini(_job._i + 1, _job.rooms.size()), _job.rooms.size(), _job._phase]
	if _mode == &"build": return "BUILD: drag a sandbag line (1-4 height, right-click or Esc cancels)"
	if _mode == &"amove": return "ATTACK-MOVE: left-click the destination (Esc cancels)"
	if _mode == &"patrol": return "PATROL: left-click waypoints (%d set), Enter or right-click to start, Esc cancels" % _patrol_pts.size()
	return "LMB select  RMB move/attack  drag box  Shift add/queue  WASD pan  Q/E rotate  wheel zoom  Tab back"

# Where every living enemy is, whatever tier it is in. Today each zombie is a node; when the horde manager keeps rows in
# packed arrays (docs/zombie-horde.md stage 2) read positions from it here, so markers never depend on a body existing.
func enemy_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var horde: Node = main.get_node_or_null("Horde")
	if horde != null and horde.has_method("positions"): out.assign(horde.call("positions")); return out
	for z in main.get("zombies"):
		if is_instance_valid(z) and not (z.get("dead") as bool): out.append(z.global_position)
	return out

# Pause menu > Debug tab hook (ui/pause.gd calls build_menu on its siblings): one click to switch the fog of war off and on.
func build_menu(box: VBoxContainer) -> void:
	box.add_child(Widgets.toggle("RTS fog of war", fog_enabled, func(on: bool) -> void: set_fog(on)))

func set_fog(on: bool) -> void:
	fog_enabled = on
	if not active: return
	if on: fog.enter()
	else: fog.leave()

# Zombies that get a red dot: everything in the fog-visible area, plus every zombie the game actually draws (a horde body that another
# system woke and showed must not go without a dot). Zombies hidden by fog or asleep stay hidden.
func _marker_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var horde: Node = main.get_node_or_null("Horde")
	if horde != null and horde.has_method("positions"):
		for p: Vector3 in enemy_points(): if fog.seen_at(p) > 0.5: out.append(p)
		return out
	for z in main.get("zombies"):
		if not is_instance_valid(z) or (z.get("dead") as bool): continue
		if fog.seen_at(z.global_position) > 0.5 or (z as Node3D).is_visible_in_tree(): out.append(z.global_position)
	return out

# Which radial option the mouse points at (up = Loot, left = Clear, right = Barricade, down = Outpost), or &"" inside the dead centre.
func _radial_pick(p: Vector2) -> StringName:
	var d := p - _radial_at
	if d.length() < 22.0: return &""
	var a := d.angle()                                     # 0 = right, -PI/2 = up
	if a > -PI * 0.75 and a < -PI * 0.25: return &"loot"
	if a >= -PI * 0.25 and a < PI * 0.25: return &"barricade"
	if a >= PI * 0.25 and a < PI * 0.75: return &"outpost"
	return &"clear"

func draw_overlay(c: Control) -> void:
	if _radial:
		c.draw_circle(_radial_at, 22.0, Color(0, 0, 0, 0.55))
		var pick := _radial_pick(_mouse)
		var spots := {&"clear": Vector2(-70, 0), &"loot": Vector2(0, -62), &"barricade": Vector2(70, 0), &"outpost": Vector2(0, 62)}
		for o: Array in RADIAL:
			var at: Vector2 = _radial_at + (spots[o[1]] as Vector2)
			c.draw_circle(at, 34.0, Color(0.2, 0.7, 0.35, 0.85) if o[1] == pick else Color(0.08, 0.09, 0.08, 0.85))
			c.draw_string(ThemeDB.fallback_font, at + Vector2(-28, 5), o[0] as String, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 13)
	preview.draw(c, _cam())
	line_order.draw(c, _mouse)
	if _down and _drag:
		var r := Rect2(_press, _mouse - _press).abs()
		c.draw_rect(r, Color(0.3, 0.9, 0.4, 0.12), true); c.draw_rect(r, Color(0.3, 0.9, 0.4, 0.9), false, 1.5)
	for bn: String in outposts:                                  # claimed buildings carry a label over them
		var op: Dictionary = outposts[bn]
		if _cam().is_position_behind(op.pos as Vector3): continue
		var lp := _cam().unproject_position((op.pos as Vector3) + Vector3(0, 3.0, 0))
		c.draw_string(ThemeDB.fallback_font, lp + Vector2(-34, 0), "OUTPOST %d" % (op.level as int), HORIZONTAL_ALIGNMENT_CENTER, 68.0, 13, Color(0.95, 0.85, 0.4))
	for zp3 in _marker_points():                                # from 55 m a zombie is a few pixels in muted colours: mark each one
		if _cam().is_position_behind(zp3): continue
		var zp := _cam().unproject_position(zp3 + Vector3(0, 0.3, 0))
		c.draw_circle(zp, 6.0, Color(0.9, 0.12, 0.1, 0.75)); c.draw_arc(zp, 6.0, 0.0, TAU, 14, Color(0, 0, 0, 0.8), 1.5)
	for u in live_units():
		if not _on_screen(u): continue
		var p := _cam().unproject_position(u.global_position + Vector3(0, 2.1, 0))
		var f := clampf((u.get("hp") as float) / (u.get("max_health") as float), 0.0, 1.0)
		c.draw_rect(Rect2(p.x - 15, p.y, 30, 4), Color(0, 0, 0, 0.7), true)
		c.draw_rect(Rect2(p.x - 14, p.y + 1, 28.0 * f, 2), Color(0.3, 0.9, 0.3) if f > 0.4 else Color(0.95, 0.35, 0.25), true)

# --- input: main.gd forwards _unhandled_input here while the RTS view is on -------------
func handle_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		_mouse = mm.position
		if _pan:
			var k := height * 0.0016
			focus += Vector3(-mm.relative.x * k, 0, -mm.relative.y * k * 1.6).rotated(Vector3.UP, yaw)
		elif _line_down:
			var gl: Variant = ground_under(mm.position)
			if gl != null: line_order.update(gl as Vector3)
		elif _down and _press.distance_to(_mouse) > DRAG_MIN: _drag = true
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		_mouse = mb.position
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP: if mb.pressed: _h_goal = maxf(H_MIN, _h_goal * 0.88)
			MOUSE_BUTTON_WHEEL_DOWN: if mb.pressed: _h_goal = minf(H_MAX, _h_goal / 0.88)
			MOUSE_BUTTON_MIDDLE: _pan = mb.pressed
			MOUSE_BUTTON_LEFT:
				if mb.pressed and (_rmb or _rmb_building != ""): _rmb = false; _rmb_building = ""; _radial = false; preview.cancel(); return         # left-click while right is held: cancel the order
				if _mode == &"build":
					if mb.pressed:
						var gb: Variant = ground_under(mb.position)
						if gb != null: _line_down = true; line_order.begin(gb as Vector3)
					elif _line_down:
						_line_down = false
						var gbe: Variant = ground_under(mb.position)
						if gbe != null: line_order.update(gbe as Vector3)
						order_line(line_order.confirm())
				elif mb.pressed and _mode != &"":
					var ga: Variant = ground_under(mb.position)
					if ga != null and _mode == &"amove": order_attack_move(ga as Vector3, mb.shift_pressed); _mode = &""
					elif ga != null and _mode == &"patrol": _patrol_pts.append(ga as Vector3)
				elif mb.pressed: _down = true; _drag = false; _press = mb.position
				elif _down:
					_down = false
					_finish_select(mb.shift_pressed)
					_drag = false
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					if _mode == &"build":
						if _line_down: _line_down = false; line_order.cancel()
						else: _end_build()
						return
					if _mode != &"":
						if _mode == &"patrol" and not _patrol_pts.is_empty(): order_patrol(_patrol_pts)
						_mode = &""; return
					var z := zombie_at(mb.position)
					var g: Variant = ground_under(mb.position)
					if z != null: order_takedown(z) if all_stealth() else order_attack(z, mb.shift_pressed)
					elif g != null and not selected_units().is_empty():
						var bn := building_at(g as Vector3)
						if bn != "": _rmb_building = bn; _rmb_t = 0.0; _radial = false; _radial_at = mb.position
						else: _rmb = true; _rmb_queued = mb.shift_pressed; preview.begin(g as Vector3, not Input.is_key_pressed(KEY_ALT))
				elif _rmb_building != "":                   # released on a building: the radial menu's pick, or clear on a quick tap
					var bn := _rmb_building; _rmb_building = ""
					if _radial:
						_radial = false
						var pick := _radial_pick(mb.position)
						if pick != &"": order_building(bn, pick)
					else:
						order_building(bn, &"clear")
				elif _rmb:                                  # released: the order is given now
					_rmb = false
					var gr: Variant = ground_under(mb.position)
					if gr != null: preview.update(1.0, gr as Vector3)           # final position, not the last 0.12 s tick
					preview.commit(_rmb_queued)
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		if e.is_action_pressed("rts_stop"): order_stop()
		elif e.is_action_pressed("rts_hold"): order_hold()
		elif e.is_action_pressed("rts_amove"): command_button(&"amove")
		elif e.is_action_pressed("rts_patrol"): command_button(&"patrol")
		elif e.is_action_pressed("rts_ambush"): order_ambush()
		elif e.is_action_pressed("rts_build"): command_button(&"build")
		elif e.is_action_pressed("crouch"): toggle_crouch()
		elif e.is_action_pressed("rts_formation"): cycle_formation()
		elif e.is_action_pressed("rts_select_all"): select(live_units())
		else:
			match (e as InputEventKey).keycode:
				KEY_ENTER:
					if _mode == &"patrol" and not _patrol_pts.is_empty(): order_patrol(_patrol_pts)
					_mode = &""
				KEY_1, KEY_2, KEY_3, KEY_4: if _mode == &"build": line_order.set_courses((e as InputEventKey).keycode - KEY_0)
				KEY_ESCAPE: _end_build(); _rmb = false; _rmb_building = ""; _radial = false; preview.cancel()

func _finish_select(add: bool) -> void:
	if _drag:
		select(units_in_rect(Rect2(_press, _mouse - _press).abs()), add)
		return
	var u := unit_at(_mouse)
	var now := Time.get_ticks_msec()
	var dbl := now - _last_click_ms < DOUBLE_MS; _last_click_ms = now
	if u == null:
		if not add: select([])
	elif dbl: select(units_in_rect(Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)), add)   # double-click: every squad unit on screen
	elif add and u.get("selected") as bool: u.set("selected", false)
	else: select([u], add)
