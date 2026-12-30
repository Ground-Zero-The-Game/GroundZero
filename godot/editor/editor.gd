extends Node
# In-game map editor (developer mode). F10 (action edit_mode) toggles, F9 (edit_play) plays from the cursor and returns.
# Talks to the map only through world/map_data.gd's interface (docs/map-editor.md). Every edit goes through commands.gd (undo/redo).
# Sibling-hook: has build_menu(box), so Pause > Debug shows a "Map editor" button without touching pause.gd.
const MapData := preload("res://world/map_data.gd")
const ArtCatalog := preload("res://world/art_catalog.gd")
const Commands := preload("res://editor/commands.gd")
const Palette := preload("res://editor/palette.gd")
const Placement := preload("res://editor/placement.gd")
const Thumbs := preload("res://editor/thumbs.gd")
const PalettePanel := preload("res://editor/palette_panel.gd")
const Geo := preload("res://editor/geo.gd")
const Roads := preload("res://editor/roads.gd")
const LineTool := preload("res://editor/line_tool.gd")
var lt := LineTool.new()               # drag-to-build line tool (key 8)
const TBrush := preload("res://editor/terrain_brush.gd")
const RegionLoader := preload("res://editor/region_loader.gd")
const Widgets := preload("res://ui/widgets.gd")
const UITheme := preload("res://ui/theme.gd")
const MAPS := "res://editor/maps/"
const LIVE := "res://editor/maps/live.json"      # THE map the game loads at launch / New Game (world/map_world.gd reads it); Ctrl+S writes it; hot-reloadable (DataReload watches editor/maps)
const OLD_LIVE := "res://editor/maps/launch_map.json"
var launch_path: String = LIVE if OS.get_environment("GZ_MAP_FILE") == "" else OS.get_environment("GZ_MAP_FILE")
var use_world_map: bool = true         # share the game's own map (level.map_world.map) when the game has one; tests turn it off
var world_map: Node                    # world/map_world.gd: makes the map live nodes (geography, hand-placed objects)
signal mode_changed(on: bool)

var main: Node                         # main.gd (level, player); null in unit tests
var map: MapData = MapData.new()
var cmds: Commands = Commands.new(map)
var pl: Placement = Placement.new(map, cmds)
var active: bool = false
var tool: String = "select"            # select, place, road, region
var art: String = ""                   # palette entry being placed
var selected: Array[int] = []
var topdown: bool = false
var with_art: bool = true              # false in tests: coloured boxes instead of Synty scenes
var cam: Camera3D
var root: Node3D                       # holds one node per map object
var nodes: Dictionary = {}             # id -> Node3D
var ghost: Node3D
var pts: Array = []                    # points of the road / region being drawn
var cursor: Vector3 = Vector3.ZERO     # ground point under the mouse
var _prev_cam: Camera3D
var _was_paused: bool = false
var _gizmo: MeshInstance3D
var _lines: MeshInstance3D
var _last_mouse: Vector2 = Vector2(-1, -1)
var _last_cam: Transform3D
var _drag: Dictionary = {}             # active drag: {axis, start, from:{id:pos}}
var _ui: CanvasLayer
var _status: Label
var _info: Label
var _pal: VBoxContainer
var _thumbs: Thumbs
var geo: Geo
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _cursor: Control                    # the editor draws its own mouse cursor (arrow with a black outline)
var _cursor_layer: CanvasLayer
var regions: Node
var _file_pick: OptionButton
var _ask: TextEdit
var _ask_panel: PanelContainer         # hidden until asked for: there is no Claude backend yet (it only saves a local request file) and its text box must never hold the keyboard by surprise
var _tpl_yaw: float = 0.0
var _g_rot: Vector3 = Vector3.ZERO     # orientation of the next placement (pitch, yaw, roll): Q/E, Z/X, C/V turn it while nothing is selected; the ghost shows it
var _g_scale: float = 1.0
var _g_lift: float = 0.0               # extra height for the next placement
var _clip: Dictionary = {}
var _brush_last: Vector3 = Vector3(1e9, 0, 0)
var _stage: HSlider
var _file_name: LineEdit
var _dirty: bool = false               # edits since the last save / load
var _discard_ok_until: int = 0         # second press of Load / Reload within 4 s confirms throwing edits away
var _autosave_at: int = 0
var _help: PanelContainer
var _autosave_note: bool = false
const AUTOSAVE := "user://editor_autosave.json"
var _yaw: float = 0.0
var _pitch: float = -0.5
var _region_biome: String = "forest"
var _zone_value: float = 0.5           # new zones: density / danger 0..1
var _road_lanes: int = 2               # new roads: lanes of 5 m tiles
var _road_tiles: Dictionary = {}       # road id -> tile count (tests)
var _zone_surface: String = ""         # new zones: ground surface ("" = none)
var _zone_pool: String = ""            # new zones: zombie look pool ("" = default grounded pool; see CityZombie.ZONE_POOLS)
var _zone_faction: String = ""         # new zones and routes: owner (turf, scout routes)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Node3D.new(); root.name = "EditorMap"; add_child(root)
	cam = Camera3D.new(); cam.far = 3000.0; cam.near = 0.5; cam.fov = 70.0; add_child(cam)
	_lines = MeshInstance3D.new(); _lines.mesh = ImmediateMesh.new(); _lines.material_override = _flat(Color(1, 0.8, 0.2), true); add_child(_lines)
	_gizmo = MeshInstance3D.new(); _gizmo.mesh = ImmediateMesh.new(); _gizmo.material_override = _flat(Color.WHITE, true, true); add_child(_gizmo)
	set_process(false)
	geo = Geo.new(main)
	var lv: Node = main.get("level") if main else null
	if use_world_map and lv != null and lv.get("map_world") != null:          # the editor and the game share ONE map
		world_map = lv.get("map_world") as Node; map = world_map.get("map"); cmds = Commands.new(map); pl = Placement.new(map, cmds)
	pl.ground = terrain_height
	map.changed.connect(_on_changed)                                          # after the map is chosen (shared or own)
	regions = RegionLoader.new(); regions.name = "Regions"; add_child(regions); regions.set_process(false); regions.state_changed.connect(_on_region_state)
	if main and main.get("data_reload"): (main.get("data_reload") as Node).connect("reloaded", _on_data_reloaded)
	if world_map != null: _rebuild_all()                                       # World already loaded the file and made the nodes; show paths and the rest
	elif FileAccess.file_exists(launch_path): load_map(launch_path)            # no world map (tests, flat level): load it here
	elif launch_path == LIVE and FileAccess.file_exists(OLD_LIVE): load_map(OLD_LIVE)
	_thumbs = Thumbs.new(); add_child(_thumbs); _thumbs.ready_key.connect(_on_thumb)
	_build_ui(); _ui.visible = false

static var _stage_mats: Array = []
static func _stage_mat(i: int) -> StandardMaterial3D:
	if _stage_mats.is_empty(): for c: Color in [Color(0.6, 0.6, 0.6, 0.5), Color(0.9, 0.8, 0.2), Color(0.3, 0.8, 0.3), Color(0.85, 0.25, 0.2)]: _stage_mats.append(_flat(c))
	return _stage_mats[i]

static func _flat(c: Color, nodepth: bool = false, vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = nodepth; m.vertex_color_use_as_albedo = vcol; return m

# ---------- mode ----------
func toggle() -> void: set_active(not active)

func _streams_roads() -> bool:
	return not active and world_map != null and world_map.get("stream") != null and bool((world_map.get("stream") as Node).get("enabled"))

func _sync_roads(on: bool) -> void:       # entering the editor builds every road; leaving frees them again (the game streams its own)
	for rid: int in map.objects.keys():
		if map.objects[rid]["kind"] != "road": continue
		if on and not nodes.has(rid): _build_road(rid, map.objects[rid])
		elif not on and nodes.has(rid): (nodes[rid] as Node).queue_free(); nodes.erase(rid)

func set_active(on: bool) -> void:
	if on == active: return
	active = on
	_sync_roads(on)
	if world_map != null: world_map.call("set_streaming", not on)      # World: the game streams cells/regions/roads/patches by distance; while editing everything is loaded
	if not on: regions.release_all()                                    # the editor's own region loads go; the game's streaming takes over again
	if on:
		_playtest = false
		if main != null and not _god_saved: _god_before = main.get("god_mode") as bool; _god_saved = true
		_set_god(true)
	elif main != null and _god_saved and not _playtest:           # leaving for real restores it; leaving for a play-test (F9) keeps it on
		_set_god(_god_before); _god_saved = false
	if on: set_process(true); _clear_test_zombies()
	if on and _autosave_note: _autosave_note = false; _toast("A newer autosave exists (the editor closed with unsaved edits). Press Ctrl+Shift+R to restore it.")
	if on:
		_prev_cam = get_viewport().get_camera_3d()
		var t := get_tree()
		_was_paused = t.paused; t.paused = true
		var at := Vector3.ZERO
		if main and main.get("player"): at = (main.get("player") as Node3D).global_position
		cam.global_position = at + Vector3(0, 14, 12); _yaw = 0.0; _pitch = -0.7; _apply_cam(); cam.current = true
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN: _prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN                # our own cursor (below) is the one you see: it cannot go missing with the OS or export state
		_view_range = -1.0; cam.near = _wanted_near(); _render_lite(true); _hud(false)
		_rebuild_all()
	else:
		_render_lite(false); _hud(true)
		Input.mouse_mode = _prev_mouse                            # back to what the game had (captured while playing, visible in menus)
		get_tree().paused = _was_paused
		if _prev_cam and is_instance_valid(_prev_cam): _prev_cam.current = true
		_clear_ghost(); pts.clear(); _draw_lines()
	_ui.visible = on; _gizmo.visible = on; _lines.visible = on; _cursor_layer.visible = on
	if _path_mi: _path_mi.visible = on
	var at := _atmo()                                           # the sky dome, light shafts and rain follow the camera in Atmosphere's _process: keep it running under the paused editor
	if at != null:
		if on: _atmo_mode = at.process_mode; at.process_mode = Node.PROCESS_MODE_ALWAYS
		elif _atmo_mode >= 0: at.process_mode = _atmo_mode as Node.ProcessMode
	mode_changed.emit(on)

# Lag fix: while editing, the game world is frozen but still drawn with everything the game has on. Turn off the expensive parts
# (fog, SSAO/SSR/SSIL/glow, shadows, the street lamps) and draw less far; everything is put back on leave.
var _lite_saved: Array = []
func _render_lite(on: bool) -> void:
	if not on:
		for r: Array in _lite_saved:
			if is_instance_valid(r[0]): (r[0] as Object).set(r[1] as String, r[2])
		_lite_saved.clear(); cam.far = 3000.0; _view_range = -1.0; _set_view_range(-1.0); return
	cam.far = 700.0; _set_view_range(_wanted_range())
	if main == null: return
	for n in main.find_children("*", "WorldEnvironment", true, false):
		var env := (n as WorldEnvironment).environment
		if env == null: continue
		for prop: String in ["fog_enabled", "volumetric_fog_enabled", "ssao_enabled", "ssr_enabled", "ssil_enabled", "sdfgi_enabled", "glow_enabled"]:
			_lite_saved.append([env, prop, env.get(prop)]); env.set(prop, false)
	for n in main.find_children("*", "GPUParticles3D", true, false):
		if (n as Node3D).visible: _lite_saved.append([n, "visible", true]); (n as Node3D).visible = false
	for n in main.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l.shadow_enabled: _lite_saved.append([l, "shadow_enabled", true]); l.shadow_enabled = false
		if not (l is DirectionalLight3D) and l.visible: _lite_saved.append([l, "visible", true]); l.visible = false

# The city hides every mesh beyond the fog distance (world/level.gd _apply_fog, measured from the camera). The editor camera is high
# up, so ground and road chunks vanished (black holes) and the land below showed through (blue patches). While editing, the range
# follows the camera height; on leave the game's own fog distance is put back.
var _view_range: float = -1.0
func _wanted_range() -> float: return clampf(cam.global_position.y * 6.0, 300.0, 2500.0)
# Depth precision: a tiny near plane with a far plane of hundreds of metres makes coplanar surfaces (building floors on the ground,
# chunks over terrain) z-fight at a distance. The near plane grows with the camera's height, so the ratio stays sane.
func _wanted_near() -> float: return clampf(cam.global_position.y * 0.05, 0.4, 8.0)
func _set_view_range(r: float) -> void:
	if main == null or main.get("level") == null: return
	var lv: Node = main.get("level")
	if not lv.has_method("_apply_fog"): return
	if r < 0.0: lv.call("_apply_fog", (main.get_meta("fog_end") as float) if main.has_meta("fog_end") else 300.0); return
	lv.call("_apply_fog", r); cam.far = r + 300.0

# The game HUD (health, ammo, captions) sits under the editor panels and shows through them: off while editing.
var _hud_was: bool = true
func _hud(show_it: bool) -> void:
	var h: Variant = main.get("hud_ui") if main else null
	if h == null: return
	if not show_it: _hud_was = (h as CanvasLayer).visible; (h as CanvasLayer).visible = false
	else: (h as CanvasLayer).visible = _hud_was

# F9: put the player at the cursor and play; pressing F9/F10 in the game returns to the editor.
var test_zombies: int = 6                 # how many to drop around the cursor when play-testing (0 = none)
var _test_zs: Array[Node3D] = []          # the ones this play-test made: removed again when you return to the editor
var _god_before: bool = false
var _god_saved: bool = false
var _playtest: bool = false
var _god_label: Label
func _set_god(v: bool) -> void:
	if main != null: main.set("god_mode", v)
# main.gd calls this when god_mode changes: the small tag on screen.
func on_god_mode(v: bool) -> void:
	if _god_label == null:
		var cl := CanvasLayer.new(); cl.layer = 120; add_child(cl)
		_god_label = Widgets.label("GOD MODE", UITheme.FS_SMALL, UITheme.C_ACCENT); _god_label.set_anchors_preset(Control.PRESET_CENTER_TOP); _god_label.position = Vector2(0, 40); _god_label.theme = UITheme.get_theme(); cl.add_child(_god_label)
	_god_label.visible = v

func play_from_cursor() -> void: play_at(_ground_hit(get_viewport().get_mouse_position()))

# Play from the middle of the view (the ground under the screen centre).
func play_from_camera() -> void: play_at(_ground_hit(get_viewport().get_visible_rect().size * 0.5))

# Play at the selected spawn marker, else the map's player spawn (spawn.player), else the cursor. Returns false when it fell back.
func play_at_spawn() -> bool:
	var at := Vector3.INF
	for id: int in selected: if str(map.objects[id]["kind"]) == "spawn": at = map.pos_of(id); break
	if at == Vector3.INF and world_map != null and world_map.has_method("player_spawn"):
		var ps: Variant = world_map.call("player_spawn")
		if ps is Vector3: at = ps
	if at == Vector3.INF: play_from_cursor(); return false
	play_at(at); return true

func play_at(at: Vector3) -> void:
	_playtest = true
	cursor = at
	if main and main.get("player"): (main.get("player") as Node3D).global_position = cursor + Vector3(0, 0.3, 0)
	set_active(false)
	if main and test_zombies > 0 and main.has_method("spawn_zombies"):
		var before: Array = (main.get("zombies") as Array).duplicate()
		for ring: Array in [[50.0, 90.0], [50.0, 150.0], [50.0, 250.0]]:      # nothing within 45 m of the player (safe-start rule); where the first ring has no open ground the search widens
			if (main.call("spawn_zombies", test_zombies, cursor, ring[0] as float, ring[1] as float) as int) > 0: break
		for z: Node3D in (main.get("zombies") as Array):
			if not before.has(z): _test_zs.append(z)

func _clear_test_zombies() -> void:
	for z in _test_zs:
		if is_instance_valid(z):
			(main.get("zombies") as Array).erase(z); z.queue_free()
	_test_zs.clear()
	var hd := get_tree().get_first_node_in_group("horde")          # the shared body grid is rebuilt a few times a second: drop its stale entries now (a freed body in it errors for whoever asks next)
	if hd != null and hd.get("body_grid") != null: (hd.get("body_grid") as Object).call("clear")

func build_menu(box: VBoxContainer) -> void:      # sibling hook for Pause > Debug
	box.add_child(Widgets.button("Map editor  (F10)", func() -> void:
		var pm: Node = main.get("pause_menu") if main else null
		if pm: pm.call("set_paused", false)
		set_active(true)))

# ---------- editing API (thin wrappers over placement.gd, which the base builder shares) ----------
func place(a: String, pos: Vector3, yaw: float = 0.0, scl: float = 1.0) -> int: return pl.place(a, Palette.kind_of(a), pos, yaw, scl)
func _undo() -> void:
	if cmds.undo_stack.is_empty(): _toast("Nothing to undo"); return
	cmds.undo(); _after_history()

func _redo() -> void:
	if cmds.redo_stack.is_empty(): _toast("Nothing to redo"); return
	cmds.redo(); _after_history()

func _after_history() -> void:               # undo / redo: the status, gizmo and (if "Show trees" is on) the scattered preview follow the map
	if _bb_prev_on: set_biome_preview(true)
	_refresh()

func delete_selected() -> void:
	if selected.is_empty(): _toast("Nothing selected to delete"); return
	pl.delete(selected); selected.clear(); _refresh()
func duplicate_selected() -> void:
	if selected.is_empty(): _toast("Nothing selected to duplicate"); return
	selected = pl.duplicate(selected); _refresh()
func move_selected(delta: Vector3) -> void: pl.move(selected, delta); _refresh()
func rotate_selected(rad: float, axis: String = "yaw") -> void: pl.rotate(selected, rad, axis)
func scale_selected(f: float) -> void: pl.scale_by(selected, f)
func toggle_pin() -> void: pl.toggle_pin(selected)
func finish_path() -> void:
	pl.path_object(tool, pts, art if tool == "zone" else _region_biome, _zone_value, _zone_faction, _road_lanes, _zone_pool, _zone_surface)
	pts.clear(); _draw_lines()
func snapv(v: Vector3) -> Vector3:
	if tool == "place" and art.begins_with("land."): return Vector3(floorf(v.x / 128.0) * 128.0 + 64.0, 0.0, floorf(v.z / 128.0) * 128.0 + 64.0)       # land sits in its 128 m cell
	if tool == "place" and art.begins_with("wr."):
		var sz := Palette.region_size(art)
		if int(roundf(absf(_g_rot.y) / (PI / 2.0))) % 2 == 1: sz = Vector2(sz.y, sz.x)
		return pl.snap_region(v, 0, sz)
	return pl.snapv(v)

func save_map(name: String = "") -> bool:
	if name != "": map.path = MAPS + name + ".json"
	if map.path == "": map.path = launch_path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(map.path.get_base_dir()))
	_self_saved = Time.get_ticks_msec()
	var ok := map.save(); if ok: _dirty = false; DirAccess.remove_absolute(AUTOSAVE)
	_toast("Saved " + map.path if ok else "Save failed"); return ok

func load_map(p: String) -> bool:
	var ok := map.load_file(p); _dirty = false; selected.clear(); cmds.undo_stack.clear(); cmds.redo_stack.clear()
	_resync_world(); _rebuild_all(); return ok

# World's map_world.gd ignores a whole-file "load": make its nodes match the new objects (spawn new, free gone, re-apply geography).
func _resync_world() -> void:
	if world_map == null: return
	var live: Dictionary = world_map.get("_nodes")
	for id: int in live.keys():
		if not map.objects.has(id): world_map.call("free_object", id)
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if (o["extra"] as Dictionary).has("legacy"): world_map.call("_apply", id)
		elif _managed(o): world_map.call("spawn_object", o); world_map.call("_apply", id)

# A map file changed on disk (saved here, or edited by Claude and applied live): rebuild the objects in place, no restart.
var _self_saved: int = 0
func _on_data_reloaded(paths: Array) -> void:
	if map.path != "" and paths.has(map.path) and Time.get_ticks_msec() - _self_saved > 3000: load_map(map.path)
	elif map.path == "" and paths.has(launch_path): load_map(launch_path)

func reload_if_changed() -> void:        # HQ item: auto-reload when the file changes on disk
	if map.path != "" and FileAccess.file_exists(map.path):
		var t := FileAccess.get_modified_time(map.path)
		if t != _mtime: _mtime = t; if _mtime_seen: load_map(map.path)
		_mtime_seen = true
var _mtime: int = 0
var _mtime_seen: bool = false

# ---------- scene nodes for objects ----------
func _on_changed(id: int, op: String) -> void:
	if op == "load": _rebuild_all(); return
	_dirty = true
	_sync_node(id)
	_refresh()
	if not _bounds_busy and map.objects.has(id) and map.objects[id]["kind"] in ["terrain", "world_region", "landmark"]: refresh_bounds()
	elif not _bounds_busy and op == "remove": refresh_bounds()

# Rebuilding spreads over frames (2 ms each) for big maps; small maps build at once.
var _pending: Array = []
var _paths_dirty: bool = false
func _rebuild_all() -> void:
	for c in root.get_children(): c.queue_free()
	geo.release_all(); regions.release_all()
	nodes.clear(); _alias.clear(); _tb_meshes.clear(); _paths_dirty = true
	_pending = map.objects.keys()
	if _pending.size() <= 300: _drain(1e9)
	else: set_process(true)
	_refresh()

func _drain(budget_ms: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _pending.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms:
		_sync_node(_pending.pop_back() as int)
	if _paths_dirty and _pending.is_empty(): _paths_dirty = false; _draw_all_paths()

# Far objects stop drawing (visibility ranges) like the rest of the world: props 150 m, buildings 400 m, no shadows from small props.
func _cull(n: Node3D, kind: String) -> void:
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		var g := m as GeometryInstance3D
		g.visibility_range_end = 400.0 if kind == "building" else 150.0; g.visibility_range_end_margin = 10.0
		if kind != "building": g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Objects World's map_world.gd turns into live nodes (geography, and anything whose art the catalog knows): the editor does not make a
# second copy, it points `nodes[id]` at World's node (for picking) and leaves creating/moving/freeing it to World.
var _alias: Dictionary = {}
func _managed(o: Dictionary) -> bool:
	if world_map == null: return false
	if (o["extra"] as Dictionary).has("legacy"): return true
	return not (o["kind"] in PATH_KINDS or o["kind"] == "world_region" or o["kind"] == "geo") and ArtCatalog.has(o["art"] as String)

func _sync_node(id: int) -> void:
	var o: Dictionary = map.get_obj(id)
	if not o.is_empty() and _managed(o):
		var wn: Node3D = world_map.call("node_of", id)
		if wn != null: nodes[id] = wn; _alias[id] = true
		return
	if o.is_empty() and _alias.has(id): nodes.erase(id); _alias.erase(id); return
	if not o.is_empty() and o.get("kind", "") == "terrain":
		var ex2: Dictionary = o["extra"]
		_fallback_mesh(id, TBrush.heights_of(ex2), float(ex2.get("size", 128.0)), float(ex2.get("res", 1.0)))
		return
	if o.is_empty() and _tb_meshes.has(id): (_tb_meshes[id] as Node).queue_free(); _tb_meshes.erase(id)
	if not o.is_empty() and o.get("kind", "") == "geo":        # city nodes are moved in place, no editor node
		if geo.ready(): geo.apply(id, o)
		else: _geo_wait.append(id); set_process(true)
		return
	if o.is_empty():
		geo.release(id); regions.release(id)
		if nodes.has(id): (nodes[id] as Node).queue_free(); nodes.erase(id)
		return
	var k := o["kind"] as String
	if k == "bookmark": return                                  # a camera record, nothing to draw
	if k in PATH_KINDS:
		if k == "road":
			if _streams_roads(): return                              # in the game World's map_stream builds roads by distance: the editor's copy would load every road of the map
			_build_road(id, o)
		elif k == "line_build": _build_line(id, o)
		_paths_dirty = true; if _pending.is_empty(): _drain(0.0)
		return
	if k == "biome" and nodes.has(id): (nodes[id] as Node).queue_free(); nodes.erase(id)          # radius or recipe may have changed: rebuild the disc
	var n: Node3D = nodes.get(id)
	if n == null:
		n = BBrush.disc(o) if k == "biome" else Palette.make_node(o["art"] as String, with_art, true); root.add_child(n); nodes[id] = n
		if k != "world_region" and k != "biome": _cull(n, k)
		n.set_meta("id", id)
	n.position = map.pos_of(id); n.rotation = Vector3(float(o.get("pitch", 0.0)), float(o["yaw"]), float(o.get("roll", 0.0))); n.scale = Vector3.ONE * float(o["scale"])
	if k == "world_region": (regions.sync(id, o) if (active or world_map == null or not bool((world_map.get("stream") as Node).get("enabled"))) else null); _region_view(id); _tint_region(n, o)      # only while editing: in the game World streams regions by distance
	if k == "world_region": n.visible = bool((o["extra"] as Dictionary).get("visible", true)); n.scale = Vector3.ONE
	if k == "slot":                      # stage preview: height and colour by stage (empty grey, half yellow, full green, broken red); 4 shared materials
		var st := clampi(int((o["extra"] as Dictionary).get("stage", 2)), 0, 3)
		n.scale.y *= [0.1, 0.5, 1.0, 0.35][st]
		for m in n.get_children(): if m is MeshInstance3D: (m as MeshInstance3D).material_override = _stage_mat(st)

func _build_road(id: int, o: Dictionary) -> void:
	var ex: Dictionary = o["extra"]; var tl := Roads.tiles(ex["pts"] as Array, int(ex.get("lanes", 2)))
	_road_tiles[id] = tl.size()
	if nodes.has(id): (nodes[id] as Node).queue_free(); nodes.erase(id)
	if with_art and not tl.is_empty():
		var n := Roads.node(tl); root.add_child(n); nodes[id] = n; n.set_meta("id", id)

func _build_line(id: int, o: Dictionary) -> void:
	var ex: Dictionary = o["extra"]; var p := map.pos_of(id)
	var d := LineTool.LB.build(ex["pts"] as Array, String(ex.get("profile", "sandbag")), int(ex.get("seed", 1)), (preload("res://editor/trench.gd").ground_fn(self, p.y) if ex.get("profile", "") == "trench" else LineTool.ground_fn(self, p.y)), int(ex.get("courses", 0)), ex.get("gaps", []))
	_road_tiles[id] = d["count"]
	if nodes.has(id): (nodes[id] as Node).queue_free(); nodes.erase(id)
	var n := LineTool.LB.node(d, with_art); root.add_child(n); nodes[id] = n; n.set_meta("id", id)

const PATH_KINDS := ["road", "region", "zone", "route", "line_build"]
var _path_mi: MeshInstance3D
func _draw_all_paths() -> void:
	if _path_mi == null:
		_path_mi = MeshInstance3D.new(); _path_mi.mesh = ImmediateMesh.new(); _path_mi.material_override = _flat(Color.WHITE, true, true); add_child(_path_mi)
	var im := _path_mi.mesh as ImmediateMesh; im.clear_surfaces()
	var any := false
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if not (o["kind"] in PATH_KINDS): continue
		var ps := (o["extra"] as Dictionary)["pts"] as Array
		if ps.size() < 2: continue
		if not any: im.surface_begin(Mesh.PRIMITIVE_LINES); any = true
		var closed: bool = o["kind"] == "region" or o["kind"] == "zone"
		var col: Color = Palette.ZONES.get(o["art"], Color(0.9, 0.9, 0.5) if o["kind"] != "region" else Color(0.5, 0.9, 0.6))
		if heat and o["kind"] == "zone": col = heat_color(float((o["extra"] as Dictionary).get("value", 0.5)))
		for i in ps.size() if closed else ps.size() - 1:
			var a := ps[i] as Array; var b := ps[(i + 1) % ps.size()] as Array
			im.surface_set_color(col); im.surface_add_vertex(Vector3(a[0], 0.3, a[1])); im.surface_set_color(col); im.surface_add_vertex(Vector3(b[0], 0.3, b[1]))
	if any: im.surface_end()

func _refresh() -> void:
	for tn: String in _tool_btns: (_tool_btns[tn] as Button).set_pressed_no_signal(tn == tool)
	selected = selected.filter(func(i: int) -> bool: return map.objects.has(i))
	if _info: _info.text = _describe()
	if selected.size() == 1 and zp != null and zsf != null and map.objects.has(selected[0]) and map.objects[selected[0]]["kind"] == "zone":      # the dropdowns show the selected zone's values
		var zex: Dictionary = map.objects[selected[0]]["extra"]
		var pn := str(zex.get("look_pool", "")); var sf := str(zex.get("surface", ""))
		for i in zp.item_count: if zp.get_item_text(i).trim_prefix("look pool: ") == (pn if pn != "" else "default"): zp.select(i)
		for i in zsf.item_count: if zsf.get_item_text(i).trim_prefix("surface: ") == (sf if sf != "" else "none"): zsf.select(i)
	if _status: _status.text = "%s | snap %s | %d objects | %s%s | sel %d | (%.0f, %.0f)%s" % [tool, "off" if Placement.SNAPS[pl.snap_i] == 0.0 else str(Placement.SNAPS[pl.snap_i]) + " m", map.count(), map.path.get_file() if map.path != "" else "unsaved", "  [placing " + art + "]" if tool == "place" else "", selected.size(), cursor.x, cursor.z, "   * UNSAVED (autosaves every minute)" if _dirty else ""]
	_draw_gizmo()

func _describe() -> String:
	if selected.is_empty(): return "Nothing selected"
	if selected.size() > 1: return "%d selected" % selected.size()
	var o: Dictionary = map.get_obj(selected[0]); var p := map.pos_of(selected[0])
	var extra_txt := ""
	if o["kind"] == "world_region":
		var ov := pl.region_overlaps(selected[0]); extra_txt = "\nOVERLAPS " + str(ov) if not ov.is_empty() else "\nno overlap"
	if o["kind"] == "zone":
		var zx: Dictionary = o["extra"]
		extra_txt += "\nzone value %.2f  look pool: %s  surface: %s%s" % [float(zx.get("value", 0.5)), str(zx.get("look_pool", "")) if str(zx.get("look_pool", "")) != "" else "default", str(zx.get("surface", "")) if str(zx.get("surface", "")) != "" else "none", ("  faction: " + str(zx["faction"])) if str(zx.get("faction", "")) != "" else ""]
	if (o["extra"] as Dictionary).get("geo", "") == "backdrop": extra_txt += "\nEdge picture: delete or move me"
	return "#%d %s\n(%.1f, %.1f, %.1f)\nyaw %.0f  scale %.2f\n%s%s" % [o["id"], o["art"], p.x, p.y, p.z, rad_to_deg(float(o["yaw"])), float(o["scale"]), "PINNED" if o["pinned"] else "generated", extra_txt]

# ---------- camera ----------
func _apply_cam() -> void: cam.rotation = Vector3(_pitch, _yaw, 0.0)

var _geo_wait: Array = []
func _process(dt: float) -> void:
	if active:
		if not get_tree().paused: get_tree().paused = true                       # something (the bug report closing) unpaused the game under the editor
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN: Input.mouse_mode = Input.MOUSE_MODE_HIDDEN      # something re-captured the mouse (play-test return, a click on a panel): take it back
		if _cursor != null:
			var mp0 := get_viewport().get_mouse_position()
			if mp0 != _cursor.position: _cursor.position = mp0; _cursor.queue_redraw()
	if not _geo_wait.is_empty() and geo.ready():
		for gid: int in _geo_wait: if map.objects.has(gid): geo.apply(gid, map.objects[gid])
		_geo_wait.clear()
	if not _pending.is_empty() or _paths_dirty: _drain(2.0)
	if not active:
		if _pending.is_empty() and not _paths_dirty and _geo_wait.is_empty(): set_process(false)     # idle: no per-frame work at all
		return
	if _dirty and Time.get_ticks_msec() > _autosave_at:
		_autosave_at = Time.get_ticks_msec() + 60000
		var af := FileAccess.open(AUTOSAVE, FileAccess.WRITE)
		if af: af.store_string(map.to_text())
	var fo := get_viewport().gui_get_focus_owner()
	if fo is TextEdit or fo is LineEdit: return                      # typing in the Ask box or a name field: do not fly
	var f := Input.get_vector("move_left", "move_right", "move_back", "move_fwd")
	var up := (1.0 if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_R)) else 0.0) - (1.0 if Input.is_key_pressed(KEY_F) else 0.0)      # Ctrl is for shortcuts only (Ctrl+Z used to drop the camera)
	var spd := (60.0 if Input.is_key_pressed(KEY_SHIFT) else 15.0) * _fly_mult * (cam.global_position.y / 14.0 if topdown else 1.0)
	var fwd := -cam.global_basis.z; fwd.y = 0.0; fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := cam.global_basis.x
	_vel = _vel.lerp((fwd * f.y + right * f.x + Vector3.UP * up) * spd, 1.0 - exp(-dt * 12.0))      # eases in and out (about a quarter of a second)
	if _vel.length_squared() < 0.01: _vel = Vector3.ZERO
	cam.global_position += _vel * dt
	var mp := get_viewport().get_mouse_position()
	if tool != "select" and (mp != _last_mouse or cam.global_transform != _last_cam):      # the cursor ray hits the whole city: only when needed and only when something moved
		_last_mouse = mp; _last_cam = cam.global_transform
		cursor = _ground_hit(mp)
		if ghost: ghost.position = snapv(cursor) + Vector3(0, _g_lift, 0)
		if tool in ["road", "region", "zone", "route"]: _draw_lines()
	if Engine.get_process_frames() % 120 == 0:
		reload_if_changed()
		var want := _wanted_range()
		if want > _view_range + 120.0 or want < _view_range * 0.6: _view_range = want; _set_view_range(want)      # hysteresis: no back and forth
		cam.near = _wanted_near()

func _ground_hit(sp: Vector2) -> Vector3:
	var o := cam.project_ray_origin(sp); var d := cam.project_ray_normal(sp)
	if cam.get_world_3d():
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 1200.0, 1)
		var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): return h["position"]
	if absf(d.y) > 0.001:
		var t := -o.y / d.y
		if t > 0.0: return o + d * t
	return cursor

# ---------- input ----------
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("edit_mode"): toggle(); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("edit_play"):
		if active: play_from_cursor()
		else: set_active(true)
		get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("god_mode") and main != null:
		main.set("god_mode", not (main.get("god_mode") as bool)); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("capture_hide_ui"): set_ui_hidden(not _ui_hidden); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("capture_shot"): capture(); get_viewport().set_input_as_handled(); return
	if not active: return
	if e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_yaw -= m.relative.x * 0.004; _pitch = clampf(_pitch - m.relative.y * 0.004, -1.55, 1.2); _apply_cam()
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and topdown:
			cam.global_position += (-cam.global_basis.x * m.relative.x + cam.global_basis.y * m.relative.y) * 0.05 * cam.global_position.y / 14.0
		elif lt.drawing(): lt.move(self, _ground_hit(m.position))
		elif _box_from.x >= 0.0: _box_rect.visible = true; _box_rect.position = Vector2(minf(_box_from.x, m.position.x), minf(_box_from.y, m.position.y)); _box_rect.size = (m.position - _box_from).abs()
		elif not _drag.is_empty(): _drag_to(m.position)
		elif tool == "terrain" and _tb_id > 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _stroke_dab(_ground_hit(m.position), m.shift_pressed)
		elif tool == "biome" and _bb_on and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _bb_dab(_ground_hit(m.position))
		elif tool == "place" and art != "" and not art.begins_with("tpl.") and not art.begins_with("note.") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and m.shift_pressed:
			var at := snapv(_ground_hit(m.position))      # Shift + drag: a brush, one object every max(grid, 1 m)
			if at.distance_to(_brush_last) >= maxf(pl.snap_step(), 1.0): _brush_last = at; _place_here(at)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var b := e as InputEventMouseButton
		release_text_focus()                                                     # a click in the 3D view always gives the keyboard back
		if (b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN) and b.ctrl_pressed:
			_turn((1.0 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0) * deg_to_rad(1.0 if b.shift_pressed else 15.0), "yaw")
		elif (b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):      # RMB held + wheel: fly speed
			_fly_mult = clampf(_fly_mult * (1.25 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 0.1, 10.0); _toast("Fly speed x%.2f" % _fly_mult)
		elif b.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(b.position, 1.0)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(b.position, -1.0)
		elif b.button_index == MOUSE_BUTTON_LEFT: _click(b.position, b.shift_pressed)
		elif b.button_index == MOUSE_BUTTON_RIGHT and lt.drawing(): lt.cancel()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if lt.drawing(): lt.release(self, _ground_hit((e as InputEventMouseButton).position)); _refresh()
		if _box_from.x >= 0.0: _box_select((e as InputEventMouseButton).position)
		_end_drag()
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		var k := e as InputEventKey
		if k.ctrl_pressed and k.keycode == KEY_Z: (_redo() if k.shift_pressed else _undo())
		elif k.ctrl_pressed and k.keycode == KEY_Y: _redo()
		elif k.ctrl_pressed and k.keycode == KEY_S: save_map()
		elif k.ctrl_pressed and k.shift_pressed and k.keycode == KEY_R: restore_autosave()
		elif k.ctrl_pressed and k.keycode == KEY_A: selected.assign(pl_all()); _refresh(); _toast("Selected %d objects" % selected.size())
		elif k.keycode == KEY_F1: _help.visible = not _help.visible
		elif k.keycode == KEY_PERIOD or k.keycode == KEY_KP_PERIOD: focus_selected()
		elif k.ctrl_pressed and k.keycode == KEY_D: duplicate_selected()
		elif k.ctrl_pressed and k.keycode == KEY_C: _clip = pl.copy(selected); _toast("Copied %d object(s)" % selected.size())
		elif k.ctrl_pressed and k.keycode == KEY_V and not _clip.is_empty(): selected = pl.paste(_clip, snapv(_ground_hit(get_viewport().get_mouse_position())), 0.0); _refresh()
		elif k.keycode == KEY_DELETE or k.keycode == KEY_BACKSPACE: delete_selected()
		elif k.keycode == KEY_ENTER: finish_path()
		elif k.keycode == KEY_ESCAPE: lt.cancel(); pts.clear(); _clear_ghost(); tool = "select"; _draw_lines(); _refresh()
		elif k.keycode == KEY_Q: _turn(-deg_to_rad(1.0 if k.shift_pressed else 15.0), "yaw")
		elif k.keycode == KEY_E: _turn(deg_to_rad(1.0 if k.shift_pressed else 15.0), "yaw")
		elif k.keycode == KEY_Z: _turn(-deg_to_rad(1.0 if k.shift_pressed else 15.0), "pitch")
		elif k.keycode == KEY_X: _turn(deg_to_rad(1.0 if k.shift_pressed else 15.0), "pitch")
		elif k.keycode == KEY_C and not k.ctrl_pressed: _turn(-deg_to_rad(1.0 if k.shift_pressed else 15.0), "roll")
		elif k.keycode == KEY_V and not k.ctrl_pressed: _turn(deg_to_rad(1.0 if k.shift_pressed else 15.0), "roll")
		elif k.keycode == KEY_HOME:
			if selected.is_empty(): _g_rot = Vector3.ZERO; _g_lift = 0.0; _g_scale = 1.0; _apply_ghost()
			else: pl.reset_rotation(selected); _refresh()
		elif k.keycode == KEY_PAGEUP and k.ctrl_pressed: _resize(1.1)
		elif k.keycode == KEY_PAGEDOWN and k.ctrl_pressed: _resize(1.0 / 1.1)
		elif k.keycode == KEY_PAGEUP: _lift(0.05 if k.shift_pressed else pl.snap_step())
		elif k.keycode == KEY_PAGEDOWN: _lift(-0.05 if k.shift_pressed else -pl.snap_step())
		elif k.keycode == KEY_EQUAL or k.keycode == KEY_KP_ADD: _resize(1.1)
		elif k.keycode == KEY_MINUS or k.keycode == KEY_KP_SUBTRACT: _resize(1.0 / 1.1)
		elif k.keycode == KEY_G: pl.cycle_snap(); _refresh()
		elif k.keycode == KEY_T: set_topdown(not topdown)
		elif k.keycode == KEY_H: set_heat(not heat)
		elif k.keycode == KEY_P: toggle_pin()
		elif k.alt_pressed and k.keycode >= KEY_1 and k.keycode <= KEY_9: bm_jump_index(k.keycode - KEY_1)
		elif k.keycode == KEY_1: set_tool("select")
		elif k.keycode == KEY_2: set_tool("place")
		elif k.keycode == KEY_3: set_tool("road")
		elif k.keycode == KEY_4: set_tool("region")
		elif k.keycode == KEY_5: set_tool("zone")
		elif k.keycode == KEY_6: set_tool("route")
		elif k.keycode == KEY_7: set_tool("terrain")
		elif k.keycode == KEY_9: set_tool("biome")
		elif k.keycode == KEY_8: set_tool("line")
		elif tool == "line" and lt.key(self, k.keycode): pass
		elif k.keycode == KEY_N and tool == "terrain": new_terrain_cell(_ground_hit(get_viewport().get_mouse_position()))
		elif k.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and not selected.is_empty():
			var s: float = pl.snap_step()
			move_selected(Vector3((1 if k.keycode == KEY_RIGHT else 0) - (1 if k.keycode == KEY_LEFT else 0), 0, (1 if k.keycode == KEY_DOWN else 0) - (1 if k.keycode == KEY_UP else 0)) * s)

func pl_all() -> Array:
	var out: Array = []
	for id: int in map.objects: if _managed(map.objects[id]): out.append(id)
	return out

func focus_selected() -> void:                # '.' : fly the camera to look at the selection
	if selected.is_empty(): _toast("Nothing selected to focus on (select something, then press .)"); return
	var c := _gizmo_center(); var r := 6.0
	for id in selected: if nodes.has(id): r = maxf(r, _radius(nodes[id]) * 2.5)
	var back := -cam.global_basis.z
	cam.global_position = c - back * r + (Vector3(0, r * 0.5, 0) if not topdown else Vector3.ZERO)
	cam.look_at(c); _yaw = cam.rotation.y; _pitch = cam.rotation.x

func confirm_discard() -> bool:               # Load / Reload / Open: false (and a message) the first time when there are unsaved edits
	if not _dirty or Time.get_ticks_msec() < _discard_ok_until: return true
	_discard_ok_until = Time.get_ticks_msec() + 4000; _toast("Unsaved changes would be lost. Press the button again within 4 s to discard them, or Ctrl+S to save first."); return false

func restore_autosave() -> void:
	if not FileAccess.file_exists(AUTOSAVE): _toast("No autosave found"); return
	if map.from_text(FileAccess.get_file_as_string(AUTOSAVE)): _dirty = true; _toast("Autosave restored. Ctrl+S to keep it")
	else: _toast("Autosave file is damaged")

func set_topdown(on: bool) -> void:
	topdown = on
	if on: _pitch = -1.5; cam.global_position.y = maxf(cam.global_position.y, 60.0)
	else: _pitch = -0.7
	_apply_cam()

var _box_from: Vector2 = Vector2(-1, -1)      # select tool: drag on empty ground draws a box (Shift adds)
var _box_add: bool = false
var _box_rect: Panel
var _tool_btns: Dictionary = {}

func _box_select(to: Vector2) -> void:
	var from := _box_from; _box_from = Vector2(-1, -1); _box_rect.visible = false
	if from.distance_to(to) < 6.0: return
	var r := Rect2(Vector2(minf(from.x, to.x), minf(from.y, to.y)), (to - from).abs())
	if not _box_add: selected.clear()
	for id: int in pl_all():
		if not nodes.has(id): continue
		var p := (nodes[id] as Node3D).global_position
		if not cam.is_position_behind(p) and r.has_point(cam.unproject_position(p)) and not selected.has(id): selected.append(id)
	_refresh(); _toast("Selected %d object(s)" % selected.size())

var _tool_ctl: Dictionary = {}
var _vel: Vector3 = Vector3.ZERO           # camera velocity, eased toward what the keys ask

# Wheel: in and out along the ray under the mouse (the point you look at stays put), bigger steps the higher you are, never through the ground.
func zoom(sp: Vector2, dir: float) -> void:
	var ray := cam.project_ray_normal(sp)
	var step := clampf(absf(cam.global_position.y) * 0.12, 1.5, 80.0)
	if dir > 0.0: step = minf(step, maxf(0.0, cam.global_position.distance_to(_ground_hit(sp)) - 2.0) * 0.5)      # stops 2 m short
	cam.global_position += ray * step * dir

var _fly_mult: float = 1.0                # RMB held + wheel changes it
func _apply_tool_ctl() -> void:
	for t: String in _tool_ctl: for c: Variant in (_tool_ctl[t] as Array): if c is Control: (c as Control).visible = (t == tool)

func set_tool(t: String) -> void:
	tool = t; _apply_tool_ctl(); pts.clear(); _draw_lines(); _clear_ghost()
	if t == "place" and art != "": _make_ghost()
	_refresh()

func set_art(a: String) -> void:
	art = a
	if a.begins_with("zone."): set_tool("zone")
	elif a.begins_with("route."): set_tool("route")
	else: set_tool("place")

func _make_ghost() -> void:
	_clear_ghost(); ghost = Palette.make_node(art, with_art); add_child(ghost); _apply_ghost()
func _clear_ghost() -> void:
	if ghost: ghost.queue_free(); ghost = null

# Road points snap to the 5 m tile grid, and to another road's line or end within 10 m (junctions).
func _road_snap(g: Vector3) -> Vector3:
	var best := 10.0; var out := Vector3(snappedf(g.x, Roads.TILE), g.y, snappedf(g.z, Roads.TILE))
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if o["kind"] != "road": continue
		var ps: Array = (o["extra"] as Dictionary)["pts"]
		for q: Array in ps:                                          # the ends and bends first
			var d := Vector2(g.x - q[0], g.z - q[1]).length()
			if d < best: best = d; out = Vector3(q[0], g.y, q[1])
		for i in ps.size() - 1:                                      # then the line itself (a T junction)
			var a := Vector2((ps[i] as Array)[0], (ps[i] as Array)[1]); var b := Vector2((ps[i + 1] as Array)[0], (ps[i + 1] as Array)[1])
			var c := Geometry2D.get_closest_point_to_segment(Vector2(g.x, g.z), a, b); var d2 := c.distance_to(Vector2(g.x, g.z))
			if d2 < best - 2.0: best = d2; out = Vector3(snappedf(c.x, 1.0), g.y, snappedf(c.y, 1.0))
	return out

func _place_here(at: Vector3) -> void:
	pl.place(art, Palette.kind_of(art), at + Vector3(0, _g_lift, 0), _g_rot.y, _g_scale, {}, _g_rot.x, _g_rot.z)

# Turn / lift / scale what the keys act on: the selection, or the ghost of the next placement when nothing is selected.
func _turn(rad: float, axis: String) -> void:
	if not selected.is_empty(): rotate_selected(rad, axis)
	else:
		match axis:
			"yaw": _g_rot.y += rad
			"pitch": _g_rot.x += rad
			"roll": _g_rot.z += rad
		_apply_ghost()
func _lift(dy: float) -> void:
	if not selected.is_empty(): pl.lift(selected, dy); _refresh()
	else: _g_lift += dy; _apply_ghost()
func _resize(f: float) -> void:
	if not selected.is_empty(): scale_selected(f)
	else: _g_scale = clampf(_g_scale * f, 0.1, 20.0); _apply_ghost()
func _apply_ghost() -> void:
	if ghost: ghost.rotation = _g_rot; ghost.scale = Vector3.ONE * _g_scale
func _fine() -> bool: return Input.is_key_pressed(KEY_SHIFT)

func _click(sp: Vector2, add: bool) -> void:
	var g := _ground_hit(sp); var at := snapv(g)
	match tool:
		"place":
			_brush_last = at
			if art.begins_with("note."): pl.place(art, "note", at, 0.0, 1.0, {"text": _ask.text.strip_edges()})
			elif art.begins_with("land."): place_land(art.trim_prefix("land."), at)
			elif art.begins_with("tpl."): selected = pl.place_template(pl.load_template(art.trim_prefix("tpl.")), at, _g_rot.y); _refresh()
			elif art != "": _place_here(at)
		"terrain": _stroke_begin(g)
		"biome": _bb_begin(g, Input.is_key_pressed(KEY_SHIFT))
		"line":
			if Input.is_key_pressed(KEY_CTRL): lt.cut_gap(self, g)
			else: lt.press(self, g, add)
		"road", "region", "zone", "route":
			if tool == "road": at = _road_snap(g)
			pts.append([at.x, at.z]); _draw_lines()
		_:
			var ax := _pick_handle(sp)
			if ax >= 0 and not selected.is_empty(): _begin_drag(ax, sp); return
			var id := _pick_object(sp)
			if id > 0:
				if add: (selected.erase(id) if selected.has(id) else selected.append(id))
				else: selected = [id]
				_begin_drag(-1, sp)
			else:
				if not add: selected.clear()
				_box_from = sp; _box_add = add
			_refresh()

# nearest object along the mouse ray (sphere test, radius from the node's size)
func _pick_object(sp: Vector2) -> int:
	var o := cam.project_ray_origin(sp); var d := cam.project_ray_normal(sp); var best := 0; var bt := 1e9
	var gid := _pick_geo_owned(o, d)                      # an adopted city node (mountain, tree...) under the ray
	for id: int in nodes:
		var n := nodes[id] as Node3D
		if not is_instance_valid(n): continue
		if _alias.has(id) and (map.objects[id]["extra"] as Dictionary).has("legacy"):            # geography: exact box test, and plates / backdrops only with Alt (else every click on the ground would pick one)
			var geo_kind := String((map.objects[id]["extra"] as Dictionary).get("geo", ""))
			if not (geo_kind in ["mountain", "tunnel", "coast"] or Input.is_key_pressed(KEY_ALT)): continue
			var mi := n as MeshInstance3D
			if mi == null: continue
			var inv := n.global_transform.affine_inverse()
			var hit: Variant = mi.get_aabb().intersects_ray(inv * o, (inv.basis * d).normalized())
			if hit != null:
				var tt := o.distance_to(n.global_transform * (hit as Vector3))
				if tt < bt: bt = tt; best = id
			continue
		var r := maxf(_radius(n), 0.6)
		var c := n.global_position + Vector3(0, r * 0.5, 0); var t := (c - o).dot(d)
		if t > 0.0 and (o + d * t).distance_to(c) < r and t < bt: bt = t; best = id
	if best == 0:                                          # roads, zones, regions and routes are lines: pick by distance to the line
		var pb := 4.0
		for id: int in map.objects:
			var po: Dictionary = map.objects[id]
			if not (po["kind"] in PATH_KINDS): continue
			var pp: Array = (po["extra"] as Dictionary)["pts"]
			if po["kind"] == "region" or po["kind"] == "zone": pp = pp + [pp[0]]
			var gp := _ground_hit(sp)
			var pd := Roads.dist_to(pp, gp.x, gp.z)
			if pd < pb: pb = pd; best = id
		if best > 0: return best
	if gid > 0 and best == 0: return gid
	if best == 0 and geo.city() != null:                  # nothing placed there: adopt the city node under the ray
		var n := geo.pick(o, d)
		if n != null: return adopt_node(n)
	return best
func _pick_geo_owned(o: Vector3, d: Vector3) -> int:
	var best := 0; var bt := 1e9
	for id: int in map.objects:
		if map.objects[id]["kind"] != "geo": continue
		var p := geo.city().get_node_or_null((map.objects[id]["extra"] as Dictionary)["path"] as String) as MeshInstance3D if geo.city() else null
		if p == null: continue
		var inv := p.global_transform.affine_inverse()
		var hit: Variant = p.get_aabb().intersects_ray(inv * o, (inv.basis * d).normalized())
		if hit != null:
			var t := o.distance_to(p.global_transform * (hit as Vector3))
			if t < bt: bt = t; best = id
	return best
# Adopting is a normal command (one undo step); deleting or undoing it puts the city node back.
func adopt_node(n: Node3D) -> int:
	for id: int in map.objects:
		if map.objects[id]["kind"] == "geo" and (map.objects[id]["extra"] as Dictionary)["path"] == geo.path_of(n): return id
	return cmds.add(geo.object_for(n))
func _radius(n: Node3D) -> float:
	if n.has_meta("r"): return n.get_meta("r")
	var r := 1.0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var a := (c as MeshInstance3D).get_aabb(); r = maxf(r, a.size.length() * 0.5 * n.scale.x)
	n.set_meta("r", r); return r

# ---------- gizmo: three axis arrows on the selection ----------
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
func _gizmo_center() -> Vector3:
	var c := Vector3.ZERO
	for id in selected: c += map.pos_of(id)
	return c / maxf(selected.size(), 1)
func _gizmo_len() -> float: return clampf(cam.global_position.distance_to(_gizmo_center()) * 0.15, 1.0, 40.0)
func _draw_gizmo() -> void:
	var im := _gizmo.mesh as ImmediateMesh; im.clear_surfaces()
	if selected.is_empty() or not cam: return
	var c := _gizmo_center(); var l := _gizmo_len()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 3:
		var col := [Color.RED, Color.GREEN, Color.BLUE][i] as Color
		im.surface_set_color(col); im.surface_add_vertex(c); im.surface_set_color(col); im.surface_add_vertex(c + (AXES[i] as Vector3) * l)
	for i in RING_N:                                   # yaw ring (handle 3)
		for j in [i, i + 1]:
			im.surface_set_color(Color.YELLOW); im.surface_add_vertex(c + _ring_pt(j, l))
	im.surface_set_color(Color.ORANGE); im.surface_add_vertex(c); im.surface_set_color(Color.ORANGE); im.surface_add_vertex(c + SCALE_DIR * l)     # scale handle (4)
	im.surface_end()
const RING_N := 40
const SCALE_DIR := Vector3(-0.7, 0.0, -0.7)
func _ring_pt(i: int, l: float) -> Vector3: return Vector3(cos(TAU * i / RING_N), 0.0, sin(TAU * i / RING_N)) * l * 0.8
func _near(p: Vector3, sp: Vector2, r: float) -> bool: return not cam.is_position_behind(p) and cam.unproject_position(p).distance_to(sp) < r
func _pick_handle(sp: Vector2) -> int:
	if selected.is_empty(): return -1
	var c := _gizmo_center(); var l := _gizmo_len()
	for i in 3:
		if _near(c + (AXES[i] as Vector3) * l, sp, 22.0): return i
	if _near(c + SCALE_DIR * l, sp, 22.0): return 4
	for i in RING_N:
		if _near(c + _ring_pt(i, l), sp, 12.0): return 3
	return -1
func _begin_drag(axis: int, sp: Vector2) -> void:
	var from := {}; var yaws := {}; var scls := {}
	for id in selected: from[id] = map.pos_of(id); yaws[id] = float(map.get_obj(id)["yaw"]); scls[id] = float(map.get_obj(id)["scale"])
	var c := _gizmo_center()
	_drag = {"axis": axis, "start": _drag_point(axis if axis < 3 else -1, sp, c), "from": from, "yaws": yaws, "scls": scls, "c": c}
func _drag_point(axis: int, sp: Vector2, c: Vector3) -> Vector3:
	var o := cam.project_ray_origin(sp); var d := cam.project_ray_normal(sp)
	if axis < 0:
		if absf(d.y) < 0.001: return c
		return o + d * ((c.y - o.y) / d.y)
	var a: Vector3 = AXES[axis]                     # closest point on the axis line to the mouse ray
	var w := c - o; var b := a.dot(d); var den := 1.0 - b * b
	if den < 0.0001: return c
	return c + a * ((b * d.dot(w) - a.dot(w)) / den)
func _drag_to(sp: Vector2) -> void:
	var ax: int = _drag["axis"]; var cur := _drag_point(ax if ax < 3 else -1, sp, _drag["c"])
	if ax >= 3:
		var c: Vector3 = _drag["c"]; var s0: Vector3 = (_drag["start"] as Vector3) - c; var s1 := cur - c
		for id: int in _drag["from"]:
			if ax == 3: map.set_field(id, "yaw", float(_drag["yaws"][id]) - s0.signed_angle_to(s1, Vector3.UP) * -1.0)
			else: map.set_field(id, "scale", clampf(float(_drag["scls"][id]) * s1.length() / maxf(s0.length(), 0.1), 0.1, 20.0))
		return
	var delta := cur - (_drag["start"] as Vector3)
	if ax >= 0: delta = (AXES[ax] as Vector3) * delta.dot(AXES[ax])
	for id: int in _drag["from"]:
		var p := (_drag["from"][id] as Vector3) + delta
		if ax != 1: p = pl.snap_region(p, id) if pl.is_region(id) else snapv(p)
		map.set_field(id, "pos", [p.x, p.y, p.z])
	_draw_gizmo()
func _end_drag() -> void:
	if tool == "terrain": _stroke_end(); return
	if tool == "biome": _bb_end(); return
	if _drag.is_empty(): return
	var grp: Array = []
	for id: int in _drag["from"]:
		var o := _drag["from"][id] as Vector3; var n := map.pos_of(id)
		if o != n: grp.append(["set", id, "pos", [o.x, o.y, o.z], [n.x, n.y, n.z]])
	for id: int in _drag["from"]:
		var o: Dictionary = map.get_obj(id)
		if is_equal_approx(float(o["yaw"]), float(_drag["yaws"][id])) == false: grp.append(["set", id, "yaw", _drag["yaws"][id], o["yaw"]])
		if is_equal_approx(float(o["scale"]), float(_drag["scls"][id])) == false: grp.append(["set", id, "scale", _drag["scls"][id], o["scale"]])
	if not grp.is_empty(): cmds.group(grp)
	_drag.clear(); _refresh()

func _draw_lines() -> void:
	var im := _lines.mesh as ImmediateMesh; im.clear_surfaces()
	if pts.is_empty(): return
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for p: Array in pts: im.surface_add_vertex(Vector3(p[0], 0.4, p[1]))
	im.surface_add_vertex(Vector3(cursor.x, 0.4, cursor.z)); im.surface_end()

# ---------- UI ----------
func _toast(t: String) -> void:
	if _status: _status.text = t
	var h: Variant = main.get("hud_ui") if main else null
	if h: (h as Node).call("toast", t, 2.0)

func _build_ui() -> void:
	var cl := CanvasLayer.new(); cl.layer = 130; add_child(cl); _cursor_layer = cl      # above every other layer, including the main menu and the HUD
	_cursor = Control.new(); _cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE; _cursor.size = Vector2(1, 1); cl.add_child(_cursor)
	_cursor.draw.connect(func() -> void:
		var tri := PackedVector2Array([Vector2(0, 0), Vector2(0, 21), Vector2(5.5, 16.5), Vector2(10, 26), Vector2(14, 24), Vector2(9.5, 15), Vector2(16, 15)])
		_cursor.draw_colored_polygon(tri, Color(1, 1, 1))
		var loop := tri.duplicate(); loop.append(tri[0])
		_cursor.draw_polyline(loop, Color(0, 0, 0), 2.0, true))
	cl.visible = false
	_ui = CanvasLayer.new(); _ui.layer = 90; add_child(_ui)
	var rootc := Control.new(); rootc.set_anchors_preset(Control.PRESET_FULL_RECT); rootc.mouse_filter = Control.MOUSE_FILTER_IGNORE; rootc.theme = UITheme.get_theme(); _ui.add_child(rootc)
	var top := HFlowContainer.new(); top.add_theme_constant_override("h_separation", 4); top.add_theme_constant_override("v_separation", 2); top.set_anchors_preset(Control.PRESET_TOP_WIDE); rootc.add_child(top)
	for t: Array in [["Select 1", "select"], ["Place 2", "place"], ["Road 3", "road"], ["Region 4", "region"], ["Zone 5", "zone"], ["Route 6", "route"], ["Terrain 7", "terrain"], ["Line 8", "line"], ["Biome 9", "biome"]]:
		var tb: Button = Widgets.button(t[0], func() -> void: set_tool(t[1]), "Tool: " + t[0]); tb.toggle_mode = true; tb.focus_mode = Control.FOCUS_NONE; top.add_child(tb); _tool_btns[t[1]] = tb
	top.add_child(Widgets.button("Snap (G)", func() -> void: pl.cycle_snap(); _refresh()))
	top.add_child(Widgets.button("Notes", func() -> void: set_ask_shown(not _ask_panel.visible), "Note text and the (not yet connected) Ask Claude box"))
	top.add_child(Widgets.button("Shots", func() -> void: set_bm_shown(not _bm_panel.visible), "Camera bookmarks (position, angle, FOV, time, weather): Alt+1..9 jumps; the capture run renders each to a 4K PNG"))
	top.add_child(Widgets.button("Legend", func() -> void: set_legend_shown(not _legend.visible), "Colours of zone types and what is on the map"))
	top.add_child(Widgets.button("Heat (H)", func() -> void: set_heat(not heat), "Difficulty overlay: regions and zones green (easy) to red (hard)"))
	top.add_child(Widgets.button("Top-down (T)", func() -> void: set_topdown(not topdown)))
	top.add_child(Widgets.button("Undo", func() -> void: _undo()))
	top.add_child(Widgets.button("Redo", func() -> void: _redo()))
	top.add_child(Widgets.button("Save", func() -> void: save_map()))
	top.add_child(Widgets.button("Load", func() -> void: if confirm_discard(): load_map(map.path if map.path != "" else MAPS + "map.json")))
	top.add_child(Widgets.button("Play at spawn", func() -> void: play_at_spawn(), "Starts the game at the selected spawn marker, else the map's player spawn (zombies 50-90 m away; F9/F10 returns)"))
	top.add_child(Widgets.button("Play from view", play_from_camera, "Starts the game on the ground at the middle of the screen"))
	top.add_child(Widgets.button("Play here (F9)", play_from_cursor, "Drops the player at the cursor with test zombies; F9 or F10 returns and removes them"))
	var tm := OptionButton.new()
	for mname: String in TBrush.MODES: tm.add_item(mname)
	tm.item_selected.connect(func(i: int) -> void: tb_mode = TBrush.MODES[i]); top.add_child(tm)
	var tl := OptionButton.new()
	for lname: String in TBrush.LAYERS:
		var sw := Image.create(20, 20, false, Image.FORMAT_RGBA8); sw.fill(TBrush.LAYER_COLORS[lname] as Color); tl.add_icon_item(ImageTexture.create_from_image(sw), lname)
	tl.tooltip_text = "Ground layer for the paint mode (Shift erases). Colours are the Synty pack's own ground colours."
	tl.item_selected.connect(func(i: int) -> void: tb_layer = TBrush.LAYERS[i]); top.add_child(tl)
	var br := OptionButton.new(); br.tooltip_text = "Biome brush recipe (world/recipes). Drag to paint patches, Shift+drag erases"
	for rn: String in BBrush.recipes(): br.add_item(rn)
	if br.item_count > 0: bb_recipe = br.get_item_text(0)
	br.item_selected.connect(func(i: int) -> void: bb_recipe = br.get_item_text(i)); top.add_child(br)
	var bs := SpinBox.new(); bs.min_value = 4; bs.max_value = 80; bs.value = bb_radius; bs.prefix = "patch r "; bs.custom_minimum_size = Vector2(130, 0); bs.value_changed.connect(func(v: float) -> void: bb_radius = v); top.add_child(bs)
	var bd := SpinBox.new(); bd.min_value = 0.1; bd.max_value = 2.0; bd.step = 0.1; bd.value = bb_density; bd.prefix = "density "; bd.custom_minimum_size = Vector2(130, 0); bd.value_changed.connect(func(v: float) -> void: bb_density = v); top.add_child(bd)
	var rs := SpinBox.new(); rs.min_value = 1; rs.max_value = 999999; rs.value = rm_seed; rs.prefix = "seed "; rs.custom_minimum_size = Vector2(130, 0); rs.value_changed.connect(func(v: float) -> void: rm_seed = int(v)); top.add_child(rs)
	top.add_child(Widgets.button("New random map", func() -> void: if confirm_discard(): new_random_map(rm_seed), "Replaces biome patches, roads and regions with a layout generated from the seed (one undo step)"))
	top.add_child(Widgets.button("Show trees", func() -> void: set_biome_preview(not _bb_prev_on), "Scatter the painted patches with their recipe (preview only)"))
	var tr := SpinBox.new(); tr.min_value = 2; tr.max_value = 60; tr.value = tb_radius; tr.prefix = "r "; tr.custom_minimum_size = Vector2(90, 0); tr.value_changed.connect(func(v: float) -> void: tb_radius = v); top.add_child(tr)
	var ts := SpinBox.new(); ts.min_value = 0.05; ts.max_value = 3.0; ts.step = 0.05; ts.value = tb_strength; ts.prefix = "str "; ts.custom_minimum_size = Vector2(110, 0); ts.value_changed.connect(func(v: float) -> void: tb_strength = v); top.add_child(ts)
	var ls := SpinBox.new(); ls.min_value = 1; ls.max_value = 6; ls.value = _road_lanes; ls.prefix = "lanes "; ls.custom_minimum_size = Vector2(120, 0); ls.value_changed.connect(func(v: float) -> void: _road_lanes = int(v)); top.add_child(ls)
	var zs := SpinBox.new(); zs.min_value = 0; zs.max_value = 40; zs.value = test_zombies; zs.prefix = "zombies "; zs.custom_minimum_size = Vector2(140, 0); zs.value_changed.connect(func(v: float) -> void: test_zombies = int(v)); top.add_child(zs)
	top.add_child(Widgets.button("Close (F10)", func() -> void: set_active(false)))
	var biome_btns: Array = []                                                      # per-tool controls only show for their tool (the bar wrapped to 3 rows)
	for bc in top.get_children(): if bc is Button and (bc as Button).text in ["New random map", "Show trees"]: biome_btns.append(bc)
	_tool_ctl = {"terrain": [tm, tl, tr, ts], "biome": [br, bs, bd, rs] + biome_btns, "road": [ls]}
	_apply_tool_ctl()
	var tips := {"Select": "Click or drag a box to select, drag arrows to move", "Place": "Pick something in the palette, click the ground to put it down", "Road": "Click points, Enter finishes the road", "Region": "Click corners of a biome region, Enter closes it", "Zone": "Click corners of a zone, Enter closes it", "Route": "Click points of a scout route, Enter finishes", "Terrain": "Brush that raises, lowers, flattens or smooths land", "Line": "Drag to build a straight run of walls or sandbags", "Snap": "Cycle the grid step (off, 0.25, 0.5, 1, 2 m)", "Top-down": "Switch between free fly and a top-down view", "Undo": "Undo the last edit (Ctrl+Z)", "Redo": "Redo (Ctrl+Y)", "Save": "Save the map (Ctrl+S)", "Load": "Reload the map from disk (asks first if you have unsaved edits)", "Close": "Leave the editor"}
	for bn in top.get_children():
		if bn is Button and (bn as Button).tooltip_text == "":
			for tk: String in tips: if (bn as Button).text.begins_with(tk): (bn as Button).tooltip_text = tips[tk]; break
	var left := Widgets.panel(Vector2(356, 0)); left.set_anchors_preset(Control.PRESET_LEFT_WIDE); left.offset_top = 46; left.offset_bottom = -34; rootc.add_child(left)
	var lsc := ScrollContainer.new(); lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left.add_child(lsc); lsc.get_v_scroll_bar().custom_minimum_size.x = 10.0      # short windows / big UI scale: the panel scrolls, nothing falls off the screen
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.size_flags_vertical = Control.SIZE_EXPAND_FILL; lsc.add_child(v)
	_pal = PalettePanel.new(); _pal.thumbs = _thumbs; _pal.templates_fn = func() -> Array: return pl.template_names().map(func(t: String) -> String: return "tpl." + t)
	_pal.size_flags_vertical = Control.SIZE_EXPAND_FILL; _pal.picked.connect(set_art); v.add_child(_pal)
	var fr := HBoxContainer.new(); v.add_child(fr)
	_file_name = LineEdit.new(); _file_name.placeholder_text = "map name"; _file_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fr.add_child(_file_name)
	fr.add_child(Widgets.button("Save as", func() -> void: if _file_name.text.strip_edges() != "": save_map(_file_name.text.strip_edges()); _fill_files()))
	var lr := HBoxContainer.new(); v.add_child(lr)
	_file_pick = OptionButton.new(); _file_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lr.add_child(_file_pick)
	lr.add_child(Widgets.button("Open", func() -> void: if _file_pick.selected >= 0 and confirm_discard(): load_map(MAPS + _file_pick.get_item_text(_file_pick.selected) + ".json")))
	var bot := Widgets.panel(Vector2(0, 110)); _ask_panel = bot; bot.visible = false; bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); bot.offset_top = -190; bot.offset_bottom = -30; bot.offset_left = 310; bot.offset_right = -310; rootc.add_child(bot)
	var bv := HBoxContainer.new(); bot.add_child(bv)
	_ask = TextEdit.new(); _ask.placeholder_text = "NOT CONNECTED YET: this only saves a request file on this PC. Also the text for note markers. (Esc leaves the box)"; _ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _ask.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; bv.add_child(_ask)
	var bb := VBoxContainer.new(); bv.add_child(bb)
	bb.add_child(Widgets.button("Send to Claude", send_request, "Saves your text with the map, camera, selection and a screenshot to user://claude_requests/"))
	bb.add_child(Widgets.button("Drop note here", func() -> void: art = "note.pin"; set_tool("place"), "Click the ground to leave a note marker (saved with the map)"))
	bb.add_child(Widgets.button("Reload map", func() -> void: if map.path != "" and confirm_discard(): load_map(map.path)))
	_legend = Widgets.panel(Vector2(250, 0)); _legend.anchor_left = 0.0; _legend.anchor_right = 0.0; _legend.anchor_top = 1.0; _legend.anchor_bottom = 1.0; _legend.grow_vertical = Control.GROW_DIRECTION_BEGIN; _legend.offset_left = 345; _legend.offset_right = 595; _legend.offset_top = -230; _legend.offset_bottom = -40; _legend.visible = false; rootc.add_child(_legend)
	_bm_panel = Widgets.panel(Vector2(250, 0)); _bm_panel.anchor_left = 0.0; _bm_panel.anchor_right = 0.0; _bm_panel.anchor_top = 1.0; _bm_panel.anchor_bottom = 1.0; _bm_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bm_panel.offset_left = 345; _bm_panel.offset_right = 645; _bm_panel.offset_top = -330; _bm_panel.offset_bottom = -40; _bm_panel.visible = false; rootc.add_child(_bm_panel)
	var bmv := VBoxContainer.new(); _bm_panel.add_child(bmv)
	bmv.add_child(Widgets.label("Shot bookmarks (Alt+1..9 jumps)", UITheme.FS_SMALL, UITheme.C_MUTED))
	_bm_name = LineEdit.new(); _bm_name.placeholder_text = "name, e.g. city street golden hour"; bmv.add_child(_bm_name)
	var bmb := HBoxContainer.new(); bmv.add_child(bmb)
	bmb.add_child(Widgets.button("Add from view", func() -> void: bm_add(_bm_name.text.strip_edges()), "Saves the camera, FOV, time of day and weather"))
	bmb.add_child(Widgets.button("Update", func() -> void: bm_update(), "Overwrites the selected bookmark with the current view"))
	bmb.add_child(Widgets.button("Delete", func() -> void: bm_delete(), "Removes the selected bookmark"))
	_bm_list = ItemList.new(); _bm_list.custom_minimum_size = Vector2(0, 130); _bm_list.item_selected.connect(func(i: int) -> void: bm_jump_index(i)); bmv.add_child(_bm_list)
	var right := Widgets.panel(Vector2(260, 0)); right.set_anchors_preset(Control.PRESET_RIGHT_WIDE); right.offset_top = 46; right.offset_bottom = -34; right.offset_left = -290; right.offset_right = 0; right.grow_horizontal = Control.GROW_DIRECTION_BEGIN; rootc.add_child(right)
	var rsc := ScrollContainer.new(); rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(rsc)
	var rv := VBoxContainer.new(); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rsc.add_child(rv)
	_info = Widgets.label("Nothing selected"); rv.add_child(_info)
	rv.add_child(Widgets.button("Pin / unpin (P)", toggle_pin)); rv.add_child(Widgets.button("Duplicate (Ctrl+D)", duplicate_selected)); rv.add_child(Widgets.button("Delete (Del)", delete_selected))
	var zv := Widgets.slider("Zone value (density / danger)", 0.0, 1.0, 0.5, func(v: float) -> void:
		_zone_value = v
		for id in selected:
			if map.get_obj(id)["kind"] == "zone": var ex := (map.get_obj(id)["extra"] as Dictionary).duplicate(true); ex["value"] = v; cmds.set_field(id, "extra", ex))
	rv.add_child(zv)
	var zf := LineEdit.new(); zf.placeholder_text = "faction (turf / route owner)"
	zf.text_changed.connect(func(t: String) -> void:
		_zone_faction = t
		for id in selected:
			if map.get_obj(id)["kind"] in ["zone", "route"]: var ex := (map.get_obj(id)["extra"] as Dictionary).duplicate(true); ex["faction"] = t; cmds.set_field(id, "extra", ex))
	rv.add_child(zf)
	zp = OptionButton.new(); zp.tooltip_text = "Zombie look pool of the selected zone (and new zones): default grounded looks, or an oddball pool"
	zp.add_item("look pool: default")
	for pn: String in ((load("res://enemies/city_zombie.gd") as GDScript).get("ZONE_POOLS") as Dictionary).keys(): zp.add_item("look pool: " + pn)
	zp.item_selected.connect(func(i: int) -> void:
		_zone_pool = "" if i == 0 else zp.get_item_text(i).trim_prefix("look pool: ")
		for id in selected:
			if map.get_obj(id)["kind"] == "zone": var ex := (map.get_obj(id)["extra"] as Dictionary).duplicate(true); ex["look_pool"] = _zone_pool; cmds.set_field(id, "extra", ex))
	rv.add_child(zp)
	zsf = OptionButton.new(); zsf.tooltip_text = "Ground surface of the selected zone (and new zones): World paints/uses it inside the outline"
	for sn: String in ["surface: none", "surface: grass", "surface: dirt", "surface: sand", "surface: rock"]: zsf.add_item(sn)
	zsf.item_selected.connect(func(i: int) -> void:
		_zone_surface = "" if i == 0 else zsf.get_item_text(i).trim_prefix("surface: ")
		for id in selected:
			if map.get_obj(id)["kind"] == "zone": var ex := (map.get_obj(id)["extra"] as Dictionary).duplicate(true); ex["surface"] = _zone_surface; cmds.set_field(id, "extra", ex))
	rv.add_child(zsf)
	var wl := HSlider.new(); wl.min_value = -2.0; wl.max_value = 30.0; wl.step = 0.25; wl.value = 0.0; wl.tooltip_text = "Water level of the selected terrain cell, in metres (released = one undo step)"
	wl.drag_ended.connect(func(_c: bool) -> void: set_water(selected, wl.value))
	rv.add_child(Widgets.label("Water level (terrain cell)", UITheme.FS_SMALL, UITheme.C_MUTED)); rv.add_child(wl)
	rv.add_child(Widgets.button("Water off", func() -> void: set_water(selected, -1000.0)))
	var dv := Widgets.slider("Region difficulty", 0.0, 1.0, 0.3, func(v: float) -> void: set_difficulty(selected, v))
	rv.add_child(dv)
	rv.add_child(Widgets.button("Show / hide region", func() -> void:
		for id in selected:
			if pl.is_region(id) or map.get_obj(id)["kind"] == "geo":
				var ex := (map.get_obj(id)["extra"] as Dictionary).duplicate(true); ex["visible"] = not bool(ex.get("visible", true)); cmds.set_field(id, "extra", ex)))
	rv.add_child(Widgets.label("Map edge", UITheme.FS_SMALL, UITheme.C_MUTED))
	var bm := OptionButton.new(); bm.add_item("Bounds: city edge"); bm.add_item("Bounds: grow with land"); bm.add_item("Bounds: unlimited")
	bm.tooltip_text = "How big the playable map is: the original city land, everything you add (auto), or no edge at all"
	bm.select(["city", "auto", "unlimited"].find(bounds_mode()))
	bm.item_selected.connect(func(i: int) -> void: set_bounds_mode(["city", "auto", "unlimited"][i] as String))
	rv.add_child(bm)
	rv.add_child(Widgets.button("Remove all backdrops", func() -> void: _toast("%d edge pictures hidden" % hide_backdrops(true)), "Hides every edge picture (the green wallpaper at the end of the land). Undo brings them back"))
	rv.add_child(Widgets.button("Show map edge", func() -> void: set_edge_shown(_edge_mi == null or not _edge_mi.visible), "Orange line around the city's land; the green-screen picture is just outside it"))
	rv.add_child(Widgets.button("Hide edge pictures", func() -> void: _toast("%d edge pictures hidden" % hide_backdrops(true)), "The big flat pictures at the end of the land are backdrops. This hides them (undo brings them back)"))
	var ex_row := HBoxContainer.new(); rv.add_child(ex_row)
	for dd: Array in [["N", Vector2i(0, -1)], ["E", Vector2i(1, 0)], ["S", Vector2i(0, 1)], ["W", Vector2i(-1, 0)]]:
		ex_row.add_child(Widgets.button("+ " + (dd[0] as String), func() -> void: extend_land(dd[1] as Vector2i, _view_centre_ground()), "Adds a flat, walkable terrain cell on that side of the selection / the middle of the screen"))
	_tpl_cat = OptionButton.new(); _tpl_cat.tooltip_text = "Template category (what kind of place this is)"
	for c: String in pl.CATEGORIES: _tpl_cat.add_item(c if c != "" else "category: none")
	rv.add_child(_tpl_cat)
	_tpl_tags = LineEdit.new(); _tpl_tags.placeholder_text = "tags (comma separated)"; rv.add_child(_tpl_tags)
	var vg := LineEdit.new(); vg.placeholder_text = "variant group of selection (one is picked per placement)"; vg.tooltip_text = "Objects sharing a variant group name are alternatives: a template placement (or the random map) keeps exactly one of them. Empty clears."
	vg.text_submitted.connect(func(t: String) -> void: set_variant(selected, t.strip_edges()))
	rv.add_child(vg)
	var _rl := Widgets.label("Placement rules (random map; applied to the next template you save)", UITheme.FS_SMALL, UITheme.C_MUTED); rv.add_child(_rl)
	_tpl_rules = {}
	for rr: Array in [["count min", "cmin", 0, 20, 0], ["count max", "cmax", 0, 20, 1], ["min road dist m", "road", 0, 300, 0], ["max road dist m (0 = any)", "xroad", 0, 400, 0], ["min other POI m", "poi", 0, 500, 60], ["slope max deg", "slope", 0, 60, 25]]:
		var sb := SpinBox.new(); sb.min_value = rr[2]; sb.max_value = rr[3]; sb.value = rr[4]; sb.prefix = (rr[0] as String) + " "; sb.tooltip_text = "Template rule: " + (rr[0] as String)
		var rk: String = rr[1]; _tpl_rules[rk] = float(rr[4]); sb.value_changed.connect(func(v: float) -> void: _tpl_rules[rk] = v); rv.add_child(sb)
	_tpl_regions = LineEdit.new(); _tpl_regions.placeholder_text = "only inside regions (wr.town, wr.prison...)"; _tpl_regions.tooltip_text = "Comma-separated region art keys (wr.town, wr.prison, wr.police, wr.woodland). Empty = anywhere outside regions."
	rv.add_child(_tpl_regions)
	rv.add_child(Widgets.button("Save selection as template", func() -> void: save_template(), "Saves the selection under the file name above, with the category and tags; shows a picture in the Templates palette"))
	_stage = HSlider.new(); _stage.min_value = 0; _stage.max_value = 3; _stage.step = 1; _stage.value = 2; _stage.tooltip_text = "Slot stage: empty, half, full, broken"
	_stage.value_changed.connect(func(v: float) -> void: pl.set_stage(selected, int(v)))
	rv.add_child(Widgets.label("Slot stage (empty / half / full / broken)", UITheme.FS_SMALL, UITheme.C_MUTED)); rv.add_child(_stage)
	var hint := Widgets.label("Q/E turn  Z/X lean  C/V roll (Shift = 1°, Ctrl+wheel turns)\nPgUp/PgDn height  +/- scale  Home reset\nShift+drag brush  Ctrl+C / Ctrl+V\nArrows nudge  Enter finishes road/region\nRMB look, WASD fly, Space or R up, F down", UITheme.FS_SMALL, UITheme.C_MUTED); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rv.add_child(hint)
	var relayout := func() -> void:       # top bar wraps onto more rows on narrow windows; the side panels start below it and the Ask panel sits between them
		var th := maxf(top.size.y, 40.0) + 2.0
		left.offset_top = th; right.offset_top = th
		bot.offset_right = -(right.size.x + 10.0); bot.offset_left = left.size.x + 10.0
		_status.offset_left = left.size.x + 10.0
	top.resized.connect(relayout); right.resized.connect(relayout); left.resized.connect(relayout); rootc.resized.connect(relayout)
	_status = Widgets.label("", UITheme.FS_SMALL, UITheme.C_ACCENT); _status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); _status.offset_top = -30; _status.offset_left = 310; rootc.add_child(_status)
	_box_rect = Panel.new(); _box_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box_rect.visible = false
	var bsb := StyleBoxFlat.new(); bsb.bg_color = Color(1, 0.8, 0.2, 0.15); bsb.border_color = Color(1, 0.8, 0.2, 0.9); bsb.set_border_width_all(1); _box_rect.add_theme_stylebox_override("panel", bsb); rootc.add_child(_box_rect)
	_help = Widgets.panel(Vector2(560, 0)); _help.set_anchors_preset(Control.PRESET_CENTER); _help.grow_horizontal = Control.GROW_DIRECTION_BOTH; _help.grow_vertical = Control.GROW_DIRECTION_BOTH; _help.visible = false; _help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(Widgets.label("MAP EDITOR KEYS  (F1 closes)\n\nTools: 1 Select  2 Place  3 Road  4 Region  5 Zone  6 Route  7 Terrain  8 Line   Esc = back to Select\nSelect: click, drag a box on empty ground (Shift adds), Shift+click adds, Ctrl+A all, Delete removes, Ctrl+D duplicate, Ctrl+C / Ctrl+V copy / paste\nMove: drag arrows, arrow keys nudge by the grid, PgUp / PgDn height, Q/E turn, Z/X lean, C/V roll, +/- scale, Home reset\nView: RMB look, WASD fly, Space up, F down, Shift fast, wheel zooms to the cursor, RMB+wheel speed (RMB held: fly speed), T top-down, . (period) focus selection\nSnap: G cycles the grid.  P pin / unpin.  H difficulty overlay\nFile: Ctrl+S save (autosaves every minute while you have unsaved edits), Ctrl+Z undo, Ctrl+Y redo\nPlay: F9 play from the cursor, F10 close the editor, F11 god mode\n\nPalette: tabs on the left, search spans every category, right-click an item for favourite or similar."))
	rootc.add_child(_help)
	for pn: Control in [right, _bm_panel, _legend]:                                # a long single-line label used to widen the panel (the right one drew 550 px wide): wrap them
		for lb in pn.find_children("*", "Label", true, false): (lb as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; (lb as Label).custom_minimum_size.x = 10.0
	if FileAccess.file_exists(AUTOSAVE) and FileAccess.get_modified_time(AUTOSAVE) > FileAccess.get_modified_time(map.path if map.path != "" else LIVE): _autosave_note = true
	_fill_list(); _fill_files()

func _fill_files() -> void:
	_file_pick.clear()
	for f in DirAccess.get_files_at(MAPS): if f.ends_with(".json"): _file_pick.add_item(f.get_basename())

func _fill_list() -> void: if _pal: _pal.fill()

func _on_thumb(key: String, tex: Texture2D) -> void: if _pal: _pal.on_thumb(key, tex)

func send_request() -> String:
	var dir := "user://claude_requests/req_" + Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(dir)
	var sel: Array = []
	for id in selected: sel.append(map.get_obj(id))
	var req := {"text": _ask.text if _ask else "", "map": map.path, "camera": {"pos": [cam.global_position.x, cam.global_position.y, cam.global_position.z], "yaw": _yaw, "pitch": _pitch, "topdown": topdown}, "cursor": [cursor.x, cursor.y, cursor.z], "selected": sel}
	var f := FileAccess.open(dir + "/request.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(req, "\t", true))
	if DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		if img: img.save_png(dir + "/screen.png")
	_toast("Request saved: " + ProjectSettings.globalize_path(dir)); return dir

func save_template() -> void:
	var n := _file_name.text.strip_edges() if _file_name and _file_name.text.strip_edges() != "" else "template_%d" % pl.template_names().size()
	var cat: String = pl.CATEGORIES[maxi(_tpl_cat.selected, 0)] if _tpl_cat else ""
	var tags: Array = []
	if _tpl_tags: for t: String in _tpl_tags.text.split(","): if t.strip_edges() != "": tags.append(t.strip_edges().to_lower())
	var regs: Array = []
	if _tpl_regions: for t: String in _tpl_regions.text.split(","): if t.strip_edges() != "": regs.append(t.strip_edges())
	var rules := {"biomes": ["temperate"], "regions": regs, "min_road_dist": float(_tpl_rules.get("road", 0.0)), "max_road_dist": float(_tpl_rules.get("xroad", 0.0)), "count": [int(_tpl_rules.get("cmin", 0)), maxi(int(_tpl_rules.get("cmax", 1)), int(_tpl_rules.get("cmin", 0)))],
		"slope_max_deg": float(_tpl_rules.get("slope", 25.0)), "min_poi_dist": float(_tpl_rules.get("poi", 60.0))}
	var ok: bool = pl.save_template(selected, n, cat, tags, rules)
	if ok: _thumbs.forget("tpl." + n)                                  # the picture is redrawn from the new contents
	_toast("Template saved: " + n if ok else "Select objects first"); _fill_list()

# ---- capture helper (trailer, Steam page): F7 hides every UI layer (editor panels, HUD), F6 saves the screen to user://captures/.
# Works in the game and in edit mode; in edit mode the free camera (and T for top-down) frames the shot.
var _ui_hidden: bool = false
var _hidden_nodes: Array[Node] = []
var _god_label_was: bool = false
var _atmo_mode: int = -1
func set_ui_hidden(on: bool) -> void:
	var _ui_hidden_before := _ui_hidden
	_ui_hidden = on
	if _cursor_layer: _cursor_layer.visible = active and not on                    # no cursor in captures
	if _god_label != null:                                                                              # the "GOD MODE" tag is not part of a capture
		if on and not _ui_hidden_before: _god_label_was = _god_label.visible
		_god_label.visible = false if on else _god_label_was
	if active:
		_gizmo.visible = not on; _lines.visible = not on                                          # no editor lines, paths or handles in a capture
		if _path_mi: _path_mi.visible = not on
	for nid: int in nodes:                                                                      # editor-only drawings of the map objects: biome discs and region plates/outlines are not part of a capture
		var nk := str(map.objects[nid]["kind"]) if map.objects.has(nid) else ""
		if nk == "biome": (nodes[nid] as Node3D).visible = not on
		elif nk == "world_region" and not _alias.has(nid) and (nodes[nid] as Node3D).get_child_count() >= 3:          # the plate's box, label and outline only: the region's own scene hangs under the same node
			if on: for ci in 3: ((nodes[nid] as Node3D).get_child(ci) as Node3D).visible = false
			else: ((nodes[nid] as Node3D).get_child(1) as Node3D).visible = true; _region_view(nid)
	var al := _atmo()
	if al != null and al.get("_label") != null: (al.get("_label") as Control).modulate.a = 1.0 if not on else 0.0        # nor is the "Time 18:00" tag
	if on:
		_hidden_nodes.clear()
		for c in (main if main else get_parent()).get_children():
			if (c is CanvasLayer or c is Control) and c != _ui and c.get("visible") == true: _hidden_nodes.append(c); c.set("visible", false)
		_ui.visible = false
	else:
		for c in _hidden_nodes: if is_instance_valid(c): c.set("visible", true)
		_hidden_nodes.clear(); _ui.visible = active

func capture() -> String:
	var dir := "user://captures"; DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/shot_" + Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_") + ".png"
	if DisplayServer.get_name() == "headless": return path
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img: img.save_png(path)
	if not _ui_hidden: _toast("Saved " + ProjectSettings.globalize_path(path))
	return path

# ---------- terrain brush (M5): a "terrain" object is one 128 m cell of editable heights (docs/map-editor.md); World renders it ----------
var heat: bool = false                # difficulty heat overlay: region plates and zone lines coloured green (easy) to red (hard)
var tb_mode: String = "raise"          # raise, lower, flatten, smooth
var tb_radius: float = 12.0
var tb_strength: float = 0.5           # metres per dab (raise / lower) or 0..1 blend (flatten / smooth)
var _tb_id: int = 0
var _tb_heights: PackedFloat32Array
var _tb_splat: PackedByteArray
var tb_layer: String = "grass"          # the ground layer the "paint" mode lays down (grass, dirt, sand, rock)
var _tb_extra: Dictionary
var _tb_target: float = 0.0
var _tb_last_prev: int = 0
var _tb_meshes: Dictionary = {}        # id -> MeshInstance3D (fallback view while World has no terrain node)

func terrain_height(x: float, z: float) -> float:          # the editable terrain under (x, z); 0 where there is none (the city is flat at 0)
	var id := terrain_cell_at(x, z)
	if id == 0: return 0.0
	var ex: Dictionary = map.objects[id]["extra"]; var p := map.pos_of(id); var sz := float(ex.get("size", 128.0))
	return p.y + TBrush.height_at(TBrush.heights_of(ex), sz, float(ex.get("res", 1.0)), x - (p.x - sz * 0.5), z - (p.z - sz * 0.5))

func terrain_cell_at(x: float, z: float) -> int:
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if o["kind"] != "terrain": continue
		var sz := float((o["extra"] as Dictionary).get("size", 128.0)); var p := map.pos_of(id)
		if absf(x - p.x) <= sz * 0.5 and absf(z - p.z) <= sz * 0.5: return id
	return 0

# A flat cell on the 128 m region grid under `at` (N in the terrain tool). Undoable.
func new_terrain_cell(at: Vector3, surface: String = "grass") -> int:
	var cx := floorf(at.x / 128.0) * 128.0 + 64.0; var cz := floorf(at.z / 128.0) * 128.0 + 64.0
	if terrain_cell_at(cx, cz) > 0: return 0
	var ex := {"size": 128.0, "res": 1.0, "water": -1000.0, "deleted": false, "surface": surface, "heights": TBrush.to_array(TBrush.flat())}
	return cmds.add({"kind": "terrain", "art": "terrain.cell", "pos": [cx, 0.0, cz], "pinned": true, "extra": ex})

func _stroke_begin(g: Vector3) -> void:
	var id := terrain_cell_at(g.x, g.z)
	if id == 0: _toast("No terrain cell here: press N to make one"); return
	_tb_id = id; _tb_extra = (map.objects[id]["extra"] as Dictionary).duplicate(true)
	_tb_heights = TBrush.heights_of(_tb_extra)
	_tb_splat = TBrush.splat_from_b64(str(_tb_extra.get("splat_b64", "")), str(_tb_extra.get("surface", "grass")))
	var p := map.pos_of(id); var sz := float(_tb_extra["size"])
	_tb_target = TBrush.height_at(_tb_heights, sz, float(_tb_extra["res"]), g.x - (p.x - sz * 0.5), g.z - (p.z - sz * 0.5))
	_stroke_dab(g, Input.is_key_pressed(KEY_SHIFT))

func _stroke_dab(g: Vector3, invert: bool) -> void:
	if _tb_id == 0: return
	var p := map.pos_of(_tb_id); var sz := float(_tb_extra["size"]); var res := float(_tb_extra["res"])
	var mode := tb_mode
	if invert and mode == "raise": mode = "lower"
	elif invert and mode == "lower": mode = "raise"
	var lx := g.x - (p.x - sz * 0.5); var lz := g.z - (p.z - sz * 0.5)
	var dirty := Rect2i()
	if mode == "paint": dirty = TBrush.paint(_tb_splat, sz, tb_layer, lx, lz, tb_radius, clampf(tb_strength, 0.0, 1.0), invert)
	else: dirty = TBrush.dab(_tb_heights, sz, res, mode, lx, lz, tb_radius, tb_strength, _tb_target)
	if dirty.size == Vector2i.ZERO: return
	var now := Time.get_ticks_msec()
	if now - _tb_last_prev < 66: return                                  # at most 15 live updates a second
	_tb_last_prev = now; _terrain_preview(_tb_id, dirty)

func _terrain_preview(id: int, dirty: Rect2i) -> void:
	if tb_mode == "paint":                                                # World's paint fast path (texel rect) when it has one, else the editor's own coloured preview
		if world_map != null and world_map.has_method("terrain_paint_preview"): world_map.call("terrain_paint_preview", id, _tb_splat, dirty)
		else: _fallback_mesh(id, _tb_heights, float((map.objects[id]["extra"] as Dictionary).get("size", 128.0)), float((map.objects[id]["extra"] as Dictionary).get("res", 1.0)), true)
		return
	if world_map != null and world_map.has_method("terrain_preview"): world_map.call("terrain_preview", id, _tb_heights, dirty)      # World's fast path
	else: _fallback_mesh(id, _tb_heights, float((map.objects[id]["extra"] as Dictionary).get("size", 128.0)), float((map.objects[id]["extra"] as Dictionary).get("res", 1.0)))

func _stroke_end() -> void:
	if _tb_id == 0: return
	var id := _tb_id; _tb_id = 0
	var ex := (map.objects[id]["extra"] as Dictionary).duplicate(true)
	if tb_mode == "paint": ex["splat_b64"] = TBrush.splat_to_b64(_tb_splat); ex["surface"] = TBrush.dominant(_tb_splat)
	else: ex["heights"] = TBrush.to_array(_tb_heights)
	cmds.set_field(id, "extra", ex)                                      # one undo step per stroke

# Until World's terrain node exists the editor draws the cell itself (a plain mesh, no collider).
func _fallback_mesh(id: int, heights: PackedFloat32Array, size: float, res: float, force: bool = false) -> void:
	if not force and world_map != null and world_map.has_method("terrain_preview"): return
	var n := TBrush.grid_n(size, res); var p := map.pos_of(id)
	var ex0: Dictionary = map.objects[id]["extra"] if map.objects.has(id) else {}
	var splat: PackedByteArray = _tb_splat if (_tb_id == id and not _tb_splat.is_empty()) else TBrush.splat_from_b64(str(ex0.get("splat_b64", "")), str(ex0.get("surface", "grass")))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in n - 1:
		for x in n - 1:
			var v00 := Vector3(x * res, heights[z * n + x], z * res); var v10 := Vector3((x + 1) * res, heights[z * n + x + 1], z * res)
			var v01 := Vector3(x * res, heights[(z + 1) * n + x], (z + 1) * res); var v11 := Vector3((x + 1) * res, heights[(z + 1) * n + x + 1], (z + 1) * res)
			for v: Vector3 in [v00, v10, v01, v10, v11, v01]:
				st.set_color(TBrush.vertex_color(splat, size, v.x, v.z)); st.add_vertex(v)
	st.generate_normals()
	var mi: MeshInstance3D = _tb_meshes.get(id) if is_instance_valid(_tb_meshes.get(id)) else null
	if mi == null:
		mi = MeshInstance3D.new(); mi.material_override = _flat(Color.WHITE, false, true); root.add_child(mi); _tb_meshes[id] = mi
	mi.mesh = st.commit(); mi.position = Vector3(p.x - size * 0.5, 0.05, p.z - size * 0.5)

# ---------- difficulty heat overlay (M5): regions carry extra.difficulty 0..1 (default 0.3), zones carry extra.value ----------
static func heat_color(v: float) -> Color: return Color.from_hsv(lerpf(0.33, 0.0, clampf(v, 0.0, 1.0)), 0.85, 0.95)

func set_heat(on: bool) -> void:
	heat = on
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if o["kind"] == "world_region" and nodes.has(id) and not _alias.has(id): _tint_region(nodes[id] as Node3D, o)
	_paths_dirty = true; _drain(0.0); _refresh()

# What the placeholder shows for a region, by what World says: loading (solid plate), loaded (outline only, the real content is there),
# unavailable (outline + "placeholder, not imported yet" so it cannot be mistaken for the map).
func _region_view(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n == null or n.get_child_count() < 3 or _alias.has(id): return
	var st: String = regions.state.get(id, "")
	if st == "": return                                      # no level (tests): leave the plate as it is
	var box := n.get_child(0) as MeshInstance3D; var lab := n.get_child(1) as Label3D; var ol := n.get_child(2) as MeshInstance3D
	var nm := (map.objects[id]["art"] as String).trim_prefix("wr.")
	match st:
		"loading": box.visible = true; ol.visible = false; lab.text = nm + "\nloading..."
		"loaded": box.visible = false; ol.visible = true; lab.text = nm
		_:
			box.visible = false; ol.visible = true
			lab.text = nm + ("\nREGION FAILED TO LOAD (see the log)" if regions.raw_state(id) == "failed" else "\nPLACEHOLDER: no map scene imported yet")
	if _ui_hidden: box.visible = false; lab.visible = false; ol.visible = false        # a state change during a capture must not bring the plate back

func _on_region_state(id: int, _st: String) -> void: _region_view(id)

func _tint_region(n: Node3D, o: Dictionary) -> void:
	var mi := n.get_child(0) as MeshInstance3D if n.get_child_count() > 0 else null
	if mi == null or not (mi.mesh is BoxMesh): return
	var mat := (mi.mesh as BoxMesh).material as StandardMaterial3D
	if mat == null: return
	if not n.has_meta("base_col"): n.set_meta("base_col", mat.albedo_color)
	var c: Color = heat_color(float((o["extra"] as Dictionary).get("difficulty", 0.3))) if heat else (n.get_meta("base_col") as Color)
	var oc: Color = Color(c.r, c.g, c.b, 1.0).lightened(0.2)
	c.a = 0.45; mat.albedo_color = c
	if n.get_child_count() > 2 and (n.get_child(2) as MeshInstance3D).material_override is StandardMaterial3D: ((n.get_child(2) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = oc

func set_difficulty(ids: Array, v: float) -> void:
	for id: int in ids:
		var o: Dictionary = map.get_obj(id)
		if o.is_empty() or o["kind"] != "world_region": continue
		var ex := (o["extra"] as Dictionary).duplicate(true); ex["difficulty"] = v; cmds.set_field(id, "extra", ex)

func set_water(ids: Array, level: float) -> void:        # -1000 = no water; otherwise a translucent plane at that height (World draws it)
	for id: int in ids:
		var o: Dictionary = map.get_obj(id)
		if o.is_empty() or o["kind"] != "terrain": continue
		var ex := (o["extra"] as Dictionary).duplicate(true); ex["water"] = level; cmds.set_field(id, "extra", ex)

# ---------- map edge: show it, hide the backdrop pictures, extend the land (user: "the max size of this map has a wall with a green screen on it") ----------
var _edge_mi: MeshInstance3D

# The land the city ships with: the union of its land plates and coast pieces (world rectangle), or an empty rect without a world map.
func map_edge_rect() -> Rect2:
	var r := Rect2(); var first := true
	if world_map == null: return r
	for id: int in map.objects:
		var ex: Dictionary = map.objects[id]["extra"]
		if not (ex.get("geo", "") in ["land", "coast"]): continue
		var n: Node3D = world_map.call("node_of", id); var mi := n as MeshInstance3D
		if mi == null: continue
		var b := mi.global_transform * mi.get_aabb(); var rr := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		r = rr if first else r.merge(rr); first = false
	return r

func set_edge_shown(on: bool) -> void:
	if _edge_mi == null:
		_edge_mi = MeshInstance3D.new(); _edge_mi.mesh = ImmediateMesh.new(); _edge_mi.material_override = _flat(Color(1.0, 0.45, 0.1), true); add_child(_edge_mi)
	var im := _edge_mi.mesh as ImmediateMesh; im.clear_surfaces(); _edge_mi.visible = on
	if not on: return
	var r := map_edge_rect()
	if r.size == Vector2.ZERO: _toast("No map edge to show (no world map)"); return
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]: im.surface_add_vertex(Vector3(c.x, 2.0, c.y))
	im.surface_end()
	_toast("Map edge: %.0f x %.0f m (orange line). Edge pictures sit just outside it." % [r.size.x, r.size.y])

# Hides (or shows again) every edge picture (backdrop landmark): one undo step. Returns how many.
func hide_backdrops(hide_them: bool = true) -> int:
	var grp: Array = []
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]
		if (o["extra"] as Dictionary).get("geo", "") != "backdrop": continue
		var ex := (o["extra"] as Dictionary).duplicate(true)
		if bool(ex.get("deleted", false)) == hide_them: continue
		ex["deleted"] = hide_them
		var old: Dictionary = o["extra"]; map.set_field(id, "extra", ex); grp.append(["set", id, "extra", old, ex])
	if not grp.is_empty(): cmds.group(grp)
	return grp.size()

# Adds a flat, walkable terrain cell next to the cell under `from` on the given side (dir: (1,0) east, (-1,0) west, (0,1) south, (0,-1) north), flush on the 128 m grid.
func extend_land(dir: Vector2i, from: Vector3) -> int:
	var cx := floorf(from.x / 128.0) * 128.0 + 64.0; var cz := floorf(from.z / 128.0) * 128.0 + 64.0
	var id := new_terrain_cell(Vector3(cx + dir.x * 128.0, 0, cz + dir.y * 128.0))
	if id == 0: _toast("There is land (or a terrain cell) on that side already")
	return id

func _view_centre_ground() -> Vector3:
	if not selected.is_empty(): return map.pos_of(selected[0])
	return _ground_hit(get_viewport().get_visible_rect().size * 0.5)

# "Land" palette entry: a flat walkable terrain cell of a ground type on the 128 m grid, or (when the cell exists) change its ground type.
func place_land(surface: String, at: Vector3) -> int:
	var cx := floorf(at.x / 128.0) * 128.0 + 64.0; var cz := floorf(at.z / 128.0) * 128.0 + 64.0
	var ex_id := terrain_cell_at(cx, cz)
	if ex_id == 0: return new_terrain_cell(at, surface)
	var ex := (map.objects[ex_id]["extra"] as Dictionary).duplicate(true); ex["surface"] = surface; ex.erase("splat_b64")        # a filled tile: the whole cell is that ground
	cmds.set_field(ex_id, "extra", ex)
	return ex_id

func set_ask_shown(on: bool) -> void:
	_ask_panel.visible = on
	if not on: release_text_focus()

# Whatever text box has the keyboard lets go: the fly camera and the shortcuts work again (Esc, a click in the 3D view, closing the panel).
func release_text_focus() -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if fo != null: fo.release_focus()

func _input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		var fo := get_viewport().gui_get_focus_owner()
		if fo is TextEdit or fo is LineEdit: release_text_focus(); get_viewport().set_input_as_handled()

# ---------- world bounds (map-size settings, saved in the map) ----------
# One object `kind "world_bounds"`, art "world.bounds", extra {mode: "city" | "auto" | "unlimited", rect: [x0, z0, x1, z1]}. "city" = the original land only; "auto" = the union of
# every land plate, terrain cell and region (grows by itself when you place land or a region); "unlimited" = no edge at all. World reads it for the kill plane,
# nav extents, camera far and the like (their side); the editor keeps `rect` current. Backdrop pictures are hidden by "Remove all backdrops".
var _bounds_busy: bool = false
func bounds_id() -> int:
	for id: int in map.objects: if map.objects[id]["kind"] == "world_bounds": return id
	return 0

func bounds_mode() -> String:
	var id := bounds_id()
	return str((map.objects[id]["extra"] as Dictionary).get("mode", "city")) if id > 0 else "city"

func set_bounds_mode(mode: String) -> void:
	var id := bounds_id()
	if id == 0: cmds.add({"kind": "world_bounds", "art": "world.bounds", "pos": [0.0, 0.0, 0.0], "pinned": true, "extra": {"mode": mode, "rect": [0.0, 0.0, 0.0, 0.0]}})
	else:
		var ex := (map.objects[id]["extra"] as Dictionary).duplicate(true); ex["mode"] = mode; cmds.set_field(id, "extra", ex)
	if mode == "unlimited": hide_backdrops(true)           # no edge pictures once there is no edge
	refresh_bounds()

# The land the map really has: city land plates and coast, terrain cells and regions, as one rectangle [x0, z0, x1, z1].
func land_rect() -> Rect2:
	var r := map_edge_rect(); var first := r.size == Vector2.ZERO
	for id: int in map.objects:
		var o: Dictionary = map.objects[id]; var rr := Rect2()
		if o["kind"] == "terrain":
			var p := map.pos_of(id); var sz := float((o["extra"] as Dictionary).get("size", 128.0)); rr = Rect2(p.x - sz * 0.5, p.z - sz * 0.5, sz, sz)
		elif o["kind"] == "world_region": rr = pl.region_rect(id)
		else: continue
		r = rr if first else r.merge(rr); first = false
	return r

func refresh_bounds() -> void:                # derived data, not a user edit: written straight to the map, no undo step
	var id := bounds_id()
	if id == 0: return
	var ex: Dictionary = map.objects[id]["extra"]; var mode := str(ex.get("mode", "city")); var want: Array
	if mode == "unlimited": want = [-1.0e7, -1.0e7, 1.0e7, 1.0e7]
	else:
		var r := land_rect(); want = [r.position.x, r.position.y, r.end.x, r.end.y]
		if mode == "city": var c := map_edge_rect(); want = [c.position.x, c.position.y, c.end.x, c.end.y]
	var old: Array = ex.get("rect", [])
	if old.size() == 4 and absf(float(old[0]) - float(want[0])) + absf(float(old[1]) - float(want[1])) + absf(float(old[2]) - float(want[2])) + absf(float(old[3]) - float(want[3])) < 0.5: return
	var nex := ex.duplicate(true); nex["rect"] = want
	_bounds_busy = true; map.set_field(id, "extra", nex); _bounds_busy = false


# ---------- biome brush (Dec 22): see editor/biome_brush.gd; patches are kind "biome" objects ----------
const BBrush := preload("res://editor/biome_brush.gd")
var bb_recipe: String = "woodland"
var bb_radius: float = 20.0
var bb_density: float = 1.0
var _bb_on: bool = false
var _bb_erase: bool = false
var _bb_cmds: Array = []
var _bb_last: Vector3 = Vector3(1e9, 0, 1e9)
var _bb_prev: Node3D
var _bb_prev_on: bool = false

func _bb_begin(g: Vector3, erase: bool) -> void:
	_bb_on = true; _bb_erase = erase; _bb_cmds = []; _bb_last = Vector3(1e9, 0, 1e9); _bb_dab(g)

func _bb_dab(g: Vector3) -> void:
	if not _bb_on or g.distance_to(_bb_last) < bb_radius * 0.6: return
	_bb_last = g
	if _bb_erase:
		for id: int in map.objects.keys():
			var o: Dictionary = map.objects[id]
			if o["kind"] == "biome" and map.pos_of(id).distance_to(g) < bb_radius:
				var old: Dictionary = map.call("remove", id)
				if not old.is_empty(): _bb_cmds.append(["remove", old])
		return
	var id: int = map.call("add", {"kind": "biome", "art": "biome." + bb_recipe, "pos": [g.x, g.y, g.z], "pinned": true,
		"extra": {"recipe": bb_recipe, "r": bb_radius, "density": bb_density, "seed": (hash(bb_recipe) & 0xffff) + 1}})
	_bb_cmds.append(["add", (map.call("get_obj", id) as Dictionary).duplicate(true)])

func _bb_end() -> void:
	if not _bb_on: return
	_bb_on = false
	if not _bb_cmds.is_empty(): cmds.group(_bb_cmds)           # one undo step per stroke
	_bb_cmds = []
	if _bb_prev_on: set_biome_preview(true)

func set_biome_preview(on: bool) -> void:
	_bb_prev_on = on
	if _bb_prev != null: _bb_prev.queue_free(); _bb_prev = null
	if not on: return
	_bb_prev = Node3D.new(); _bb_prev.name = "BiomePreview"; root.add_child(_bb_prev)
	BBrush.preview(_bb_prev, map)

var rm_seed: int = 1
var _tpl_rules: Dictionary = {}
var _tpl_regions: LineEdit
var _tpl_cat: OptionButton
var _tpl_tags: LineEdit

func new_random_map(seed: int) -> Dictionary:
	var st: Dictionary = RMap.generate(map, cmds, seed, 1024.0, bb_recipe, pl)
	selected.clear(); _refresh()
	if _bb_prev_on: set_biome_preview(true)
	return st
const RMap := preload("res://editor/random_map.gd")

func set_variant(ids: Array, group: String) -> void:
	var grp: Array = []
	for id: int in ids:
		var o: Dictionary = map.call("get_obj", id); var ex := (o["extra"] as Dictionary).duplicate(true)
		if group == "": ex.erase("variant")
		else: ex["variant"] = group
		cmds.set_field(id, "extra", ex)

# ---------- legend (zones, roads, regions: colour and count) ----------
var _legend: Control
var zp: OptionButton
var zsf: OptionButton
func set_legend_shown(on: bool) -> void:
	_legend.visible = on
	if not on: return
	for c in _legend.get_children(): c.queue_free()
	var v := VBoxContainer.new(); _legend.add_child(v); v.add_child(Widgets.label("Legend", UITheme.FS_SMALL, UITheme.C_MUTED))
	var count := {}
	for id: int in map.objects: var k := str(map.objects[id]["art"]); count[k] = int(count.get(k, 0)) + 1
	for key: String in Palette.ZONES:
		var row := HBoxContainer.new(); var sw := ColorRect.new(); sw.color = Palette.ZONES[key]; sw.custom_minimum_size = Vector2(16, 16); row.add_child(sw)
		row.add_child(Widgets.label("  %s  (%d)" % [key.get_slice(".", 1), int(count.get(key, 0))], UITheme.FS_SMALL)); v.add_child(row)
	var pools: Array = [""] + ((load("res://enemies/city_zombie.gd") as GDScript).get("ZONE_POOLS") as Dictionary).keys()
	v.add_child(Widgets.label("look pools: " + ", ".join(pools.map(func(p: String) -> String: return p if p != "" else "default")), UITheme.FS_SMALL, UITheme.C_MUTED))
	v.add_child(Widgets.label("heat key: green easy, red hard (H)", UITheme.FS_SMALL, UITheme.C_MUTED))

# ---------- shot bookmarks (Steam page prep): kind "bookmark", extra {name, yaw, pitch, fov, hour, weather, horde, order} ----------
var _bm_panel: Control
var _bm_name: LineEdit
var _bm_list: ItemList

func set_bm_shown(on: bool) -> void:
	_bm_panel.visible = on
	if on: bm_refresh()

func bookmarks() -> Array:                                           # ids in order
	var l: Array = []
	for id: int in map.objects: if map.objects[id]["kind"] == "bookmark": l.append(id)
	l.sort_custom(func(a: int, b: int) -> bool: return int((map.objects[a]["extra"] as Dictionary).get("order", a)) < int((map.objects[b]["extra"] as Dictionary).get("order", b)))
	return l

func bm_refresh() -> void:
	if _bm_list == null: return
	_bm_list.clear()
	var n := 0
	for id: int in bookmarks():
		n += 1; var ex: Dictionary = map.objects[id]["extra"]
		_bm_list.add_item("%d  %s   %02d:%02d %s%s" % [n, str(ex.get("name", "")), int(float(ex.get("hour", 18.0))), int(fposmod(float(ex.get("hour", 18.0)), 1.0) * 60.0), str(ex.get("weather", "")), ("  horde %d" % int(ex["horde"])) if int(ex.get("horde", 0)) > 0 else ""])

func _atmo() -> Node:
	if main == null: return null
	for c in main.get_children(): if c.get_script() != null and str((c.get_script() as Script).resource_path).ends_with("atmosphere/atmosphere.gd"): return c
	return null

func bm_state() -> Dictionary:                                       # the current view as bookmark fields
	var a := _atmo(); var w := ""
	if a != null and a.get("weather") != null: w = str((a.get("weather") as Node).get("target"))
	return {"yaw": _yaw, "pitch": _pitch, "fov": cam.fov, "hour": float(a.get("hour")) if a != null else 18.0, "weather": w}

func bm_add(bname: String, horde: int = 0) -> int:
	if bname == "": bname = "shot %d" % (bookmarks().size() + 1)
	var ex := bm_state(); ex["name"] = bname; ex["horde"] = horde; ex["order"] = bookmarks().size() + 1
	var p := cam.global_position
	var id := cmds.add({"kind": "bookmark", "art": "", "pos": [p.x, p.y, p.z], "pinned": true, "extra": ex})
	bm_refresh(); return id

func bm_update() -> void:
	var sel := _bm_list.get_selected_items() if _bm_list else PackedInt32Array()
	if sel.is_empty(): return
	var id: int = bookmarks()[sel[0]]; var ex := (map.objects[id]["extra"] as Dictionary).duplicate(true)
	for k: String in bm_state(): ex[k] = bm_state()[k]
	cmds.set_field(id, "extra", ex); var p := cam.global_position; cmds.set_field(id, "pos", [p.x, p.y, p.z]); bm_refresh()

func bm_delete() -> void:
	var sel := _bm_list.get_selected_items() if _bm_list else PackedInt32Array()
	if sel.is_empty(): return
	cmds.remove(bookmarks()[sel[0]]); bm_refresh()

func bm_jump_index(i: int) -> bool:
	var l := bookmarks()
	if i < 0 or i >= l.size(): return false
	bm_jump(l[i]); return true

# Moves the camera to a bookmark and sets its time of day and weather. `scene` also spawns its horde (the capture run does; the editor does not).
func bm_jump(id: int, scene: bool = false) -> void:
	var o: Dictionary = map.objects[id]; var ex: Dictionary = o["extra"]
	cam.global_position = map.pos_of(id); _yaw = float(ex.get("yaw", 0.0)); _pitch = float(ex.get("pitch", 0.0)); cam.fov = float(ex.get("fov", 70.0)); _apply_cam()
	var a := _atmo()
	if a != null:
		if ex.has("hour"): a.call("set_hour", float(ex["hour"]))
		if str(ex.get("weather", "")) != "" and a.get("weather") != null: (a.get("weather") as Node).call("set_weather", str(ex["weather"]))
	if scene and int(ex.get("horde", 0)) > 0 and main != null and main.has_method("spawn_zombies"):
		main.call("spawn_zombies", int(ex["horde"]), Vector3(cam.global_position.x, 0, cam.global_position.z) + cam.global_basis * Vector3(0, 0, -30.0), 6.0, 28.0)

# Saves the frame to `path` (full viewport size). Used by the capture run.
func capture_to(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null: return false
	return img.save_png(path) == OK
