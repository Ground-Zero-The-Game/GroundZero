extends Node3D
# Ground Zero (Godot): wires the level (world/level.gd), the player and the zombies together; HUD and the Tab RTS view.
const Player := preload("res://player/player.gd")
const Zombie := preload("res://enemies/zombie.gd")
const Art := preload("res://core/art.gd")
const LookZones := preload("res://enemies/look_zones.gd")
const Rts := preload("res://rts/rts.gd")
const Pause := preload("res://ui/pause.gd")
const BugReport := preload("res://ui/bug_report.gd")
const MapEditor := preload("res://editor/editor.gd")
const DataReload := preload("res://editor/data_reload.gd")
const Perf := preload("res://ui/perf.gd")
const Fx := preload("res://weapons/fx.gd")
const Level := preload("res://world/level.gd")
const Hud := preload("res://ui/hud.gd")
const Menu := preload("res://ui/menu.gd")
const Keys := preload("res://ui/keys.gd")
const Sfx := preload("res://ui/sfx.gd")
const Updater := preload("res://ui/updater.gd")
const Patch := preload("res://ui/patch.gd")
const Save := preload("res://ui/save.gd")
const InvUI := preload("res://ui/inv_ui.gd")
const GearUI := preload("res://ui/gear_ui.gd")
const Dialogue := preload("res://ui/dialogue.gd")
const Inventory := preload("res://ui/inventory.gd")
const Atmosphere := preload("res://atmosphere/atmosphere.gd")
const ZOMBIES := 6

var player: Player
var squad: Array[Node3D] = []
var zombies: Array[Node3D] = []
var rts: bool = false
var rts_cam: Camera3D
var rts_ctl: Rts           # RTS mode: camera, selection, orders (rts/rts.gd)
var menu_ui: Menu          # main menu + loading screen (ui/menu.gd), null in headless runs
var updater: Updater       # in-game updates (ui/updater.gd)
var dialogue_ui: Dialogue    # talk box with portrait, trust and choices (ui/dialogue.gd); RTS calls dialogue_ui.open_survivor(recruit, survivor)
var gear_ui: GearUI        # gear screen / paperdoll (ui/gear_ui.gd), opened with I
var inv_ui: InvUI          # inventory + container search panel (ui/inv_ui.gd)
var player_inv: Inventory  # the player's items (ui/inventory.gd; item defs in ui/items.gd)
var hud_ui: Hud            # HUD, toasts, prompts, damage direction (ui/hud.gd); reach it from any thread as main.hud_ui
var level: Level           # the world: ask it for ground, spawn spots and (later) paths
var version: String = "dev"
var pause_menu: Pause
var bug_report: BugReport
var map_editor: Node
var data_reload: Node
var god_mode: bool = false:      # dev: nobody on your side takes damage (player, squad). ON while the map editor is open or play-testing; F11 or Pause > Debug flips it
	set(v):
		god_mode = v
		if map_editor != null and map_editor.has_method("on_god_mode"): map_editor.call("on_god_mode", v)

func _ready() -> void:
	Sfx.setup(self)                           # one sound entry point + UI bus (ui/sfx.gd)
	Keys.setup()                              # input actions + saved bindings (ui/keys.gd)
	level = Level.new(); add_child(level)
	add_child(Fx.new())
	add_child(Atmosphere.new())                # time of day + street lamps (atmosphere/)
	_hud()
	updater = Updater.new(); add_child(updater)                          # before the menus: they show its Update button
	pause_menu = Pause.new(); add_child(pause_menu)
	bug_report = BugReport.new(); add_child(bug_report)
	player_inv = Inventory.new()
	for it: Array in [["water", 2], ["beans", 3], ["bandage", 4], ["rifle", 1], ["crowbar", 1], ["pistol", 1], ["shotgun", 1], ["helmet", 1]]: player_inv.add(it[0] as String, it[1] as int)     # stub starting kit
	for it: Array in (load("res://weapons/ammo.tres") as Resource).call("start_kit"): player_inv.add(it[0] as String, it[1] as int)      # starting ammo: weapons/ammo.tres (little or none)
	inv_ui = InvUI.new(); add_child(inv_ui); inv_ui.setup(player_inv)
	gear_ui = GearUI.new(); add_child(gear_ui)
	dialogue_ui = Dialogue.new(); add_child(dialogue_ui)
	if Menu.wanted(): menu_ui = Menu.new(); add_child(menu_ui)
	add_child(Perf.new())                      # F3: performance overlay
	data_reload = DataReload.new(); add_child(data_reload)      # dev builds: .tres/.json hot reload (editor/data_reload.gd)
	map_editor = MapEditor.new(); map_editor.main = self; add_child(map_editor)      # F10: developer map editor (editor/)
	if FileAccess.file_exists("res://version.txt"): version = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_all()

func _hud() -> void:
	hud_ui = Hud.new(); add_child(hud_ui)
	hud_ui.objectives.add("scav", "Search houses for supplies", "Loot containers with E", 3); hud_ui.objectives.add("squad", "Keep your squad alive")      # stub objectives (backlog Q-items)

func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func _spawn_all() -> void:
	var start := level.player_start()
	player = Player.new(); add_child(player); player.global_position = start
	player.setup(self, load("res://player/player.tres"), load("res://weapons/rifle.tres"))
	rts_ctl = Rts.new(); add_child(rts_ctl); rts_ctl.setup(self)
	rts_ctl.spawn_squad(start, load("res://weapons/rifle.tres"))
	spawn_zombies(ZOMBIES, start, 70.0, 130.0)                          # nobody within 70 m of the start: the player begins in a quiet spot
	rts_cam = Camera3D.new(); rts_cam.fov = 50.0; rts_cam.far = 1500.0; add_child(rts_cam)
	print("GZ spawn ok: zombies=", zombies.size())
	var resumed := Patch.take_resume()                                   # an update just relaunched us: back to where you were
	if menu_ui: menu_ui.loaded()
	if resumed:
		Save.apply(self, Save.read()); hud_ui.toast("Updated to v%s" % version, 4.0)
		if menu_ui: menu_ui.resume_now()
	Patch.confirm()                                                      # the (patched) game reached its world: keep the patch

# Spawns up to `count` zombies on open ground in a ring around `around`. Returns how many appeared.
# Also used by the pause menu's test button.
const SPAWN_NOW_MAX := 12
func spawn_zombies(count: int, around: Vector3, rmin: float, rmax: float) -> int:
	var made := 0
	var spots := level.spawn_spots(around, count, rmin, rmax)            # street spots reachable on the navmesh...
	var tries := 0
	while spots.size() < count and tries < 300:                          # ...but away from the streets (fields, woods, indoors) there are none: plain open ground then
		tries += 1
		var a := randf() * TAU; var r := sqrt(randf_range(rmin * rmin, rmax * rmax))
		var o: Variant = level.open_spot(around.x + cos(a) * r, around.z + sin(a) * r, 1.0)
		if o != null and (o as Vector3).y > -0.5: spots.append(o as Vector3)
	var horde: Node = ((load("res://enemies/horde.gd") as GDScript).call("of", self) as Node) if spots.size() > SPAWN_NOW_MAX else null
	if horde != null:      # a big batch (the debug horde) is built a few per frame: 150 at once was a multi-second freeze
		horde.call("queue_spots", spots)
		return spots.size()
	for s in spots:
		spawn_zombie_at(s); made += 1
	return made

# A horde of `count` zombies in a ring around `around`: made as crowd records of one roaming horde (numbers, drawn as a MultiMesh), and only the
# nearest turn into real zombies. Use this for big hordes (the debug horde); spawn_zombies makes exactly `count` real zombies. Returns how many.
func spawn_horde(count: int, around: Vector3, rmin: float, rmax: float) -> int:
	var sim := (load("res://sim/zombie_sim.gd") as GDScript).call("of", self) as Node
	if not (sim.call("active") as bool): return spawn_zombies(count, around, rmin, rmax)      # a level without the crowd sim (headless, flat test level): real zombies, as before
	var spots := level.spawn_spots(around, count, rmin, rmax)
	var tries := 0
	while spots.size() < count and tries < 300:
		tries += 1
		var a := randf() * TAU; var r := sqrt(randf_range(rmin * rmin, rmax * rmax))
		var o: Variant = level.open_spot(around.x + cos(a) * r, around.z + sin(a) * r, 1.0)
		if o != null and (o as Vector3).y > -0.5: spots.append(o as Vector3)
	return sim.call("add_horde", spots) as int

# One zombie at `pos` (feet). `art_key` and `hp` restore a saved one; defaults roll a new one.
func spawn_zombie_at(pos: Vector3, art_key: String = "", hp: float = -1.0) -> Node3D:
	var zs: Resource = load("res://enemies/zombie.tres")
	var z := Zombie.new(); add_child(z); z.global_position = pos + Vector3(0, 0.2, 0)
	z.setup(self, zs, art_key if art_key != "" else Art.random_zombie_key(LookZones.pool_at(self, pos)))   # a map zone can name a look pool (enemies/look_zones.gd)
	if hp > 0.0: z.hp = hp
	zombies.append(z)
	z.tree_exiting.connect(func() -> void: zombies.erase(z))      # a freed corpse must not stay in the list (iterating it raised script errors)
	return z

# --- who is near whom ---------------------------------------------------------
func nearest_target(from: Vector3) -> Node3D:
	var best: Node3D = null; var bd := 1e9
	var all: Array[Node3D] = squad.duplicate(); all.append(player)
	for t in all:
		if t == null or not is_instance_valid(t) or (t.get("dead") as bool): continue
		var d := t.global_position.distance_squared_to(from)
		if d < bd: bd = d; best = t
	return best

func nearest_zombie(from: Vector3, maxd: float) -> Node3D:
	var best: Node3D = null; var bd := maxd * maxd
	for z in zombies:
		if not is_instance_valid(z) or (z.get("dead") as bool): continue
		var d := z.global_position.distance_squared_to(from)
		if d < bd: bd = d; best = z
	return best

# --- views ----------------------------------------------------------------------
func toggle_rts() -> void:
	if player == null or player.dead: return
	rts = not rts
	if rts:
		rts_ctl.enter(); rts_cam.current = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		rts_ctl.leave()
		player.cam.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(dt: float) -> void:
	if player == null: return
	hud_ui.update_from(self, dt)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and e.is_action_pressed("rts"):
		toggle_rts()
	if rts: rts_ctl.handle_input(e)

# --- hit marker (drawn by the HUD) ------------------------------------------------------
func hit_marker(kill: bool) -> void: hud_ui.hit_marker(kill)
