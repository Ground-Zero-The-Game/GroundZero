extends Node3D
# Ground Zero (Godot): wires the level (world/level.gd), the player and the zombies together; HUD and the Tab RTS view.
const Player := preload("res://player/player.gd")
const Zombie := preload("res://enemies/zombie.gd")
const Art := preload("res://core/art.gd")
const Rts := preload("res://rts/rts.gd")
const Pause := preload("res://ui/pause.gd")
const BugReport := preload("res://ui/bug_report.gd")
const Perf := preload("res://ui/perf.gd")
const Fx := preload("res://weapons/fx.gd")
const Level := preload("res://world/level.gd")
const UITheme := preload("res://ui/theme.gd")
const Atmosphere := preload("res://atmosphere/atmosphere.gd")
const ZOMBIES := 6

var player: Player
var squad: Array[Node3D] = []
var zombies: Array[Node3D] = []
var rts: bool = false
var rts_cam: Camera3D
var rts_ctl: Rts           # RTS mode: camera, selection, orders (rts/rts.gd)
var hud: Label
var cross: Label
var level: Level           # the world: ask it for ground, spawn spots and (later) paths
var version: String = "dev"
var pause_menu: Pause
var bug_report: BugReport

func _ready() -> void:
	level = Level.new(); add_child(level)
	add_child(Fx.new())
	add_child(Atmosphere.new())                # time of day + street lamps (atmosphere/)
	_hud()
	pause_menu = Pause.new(); add_child(pause_menu)
	bug_report = BugReport.new(); add_child(bug_report)
	add_child(Perf.new())                      # F3: performance overlay
	if FileAccess.file_exists("res://version.txt"): version = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_all()

func _hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	hud = Label.new(); hud.theme = UITheme.get_theme(); hud.position = Vector2(16, 12); hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_outline_color", Color.BLACK); hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(hud)
	cross = Label.new(); cross.theme = UITheme.get_theme(); cross.text = "+"; cross.add_theme_font_size_override("font_size", 28)
	cross.set_anchors_preset(Control.PRESET_CENTER); cross.position -= Vector2(8, 18); cl.add_child(cross)

func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func _spawn_all() -> void:
	var start := level.player_start()
	player = Player.new(); add_child(player); player.global_position = start
	player.setup(self, load("res://player/player.tres"), load("res://weapons/rifle.tres"))
	rts_ctl = Rts.new(); add_child(rts_ctl); rts_ctl.setup(self)
	rts_ctl.spawn_squad(start, load("res://weapons/rifle.tres"))
	spawn_zombies(ZOMBIES, start, 12.0, 35.0)
	rts_cam = Camera3D.new(); rts_cam.fov = 50.0; rts_cam.far = 1500.0; add_child(rts_cam)
	print("GZ spawn ok: zombies=", zombies.size())

# Spawns up to `count` zombies on open ground in a ring around `around`. Returns how many appeared.
# Also used by the pause menu's test button.
func spawn_zombies(count: int, around: Vector3, rmin: float, rmax: float) -> int:
	var zs: Resource = load("res://enemies/zombie.tres")
	var made := 0
	for s in level.spawn_spots(around, count, rmin, rmax):
		var z := Zombie.new(); add_child(z); z.global_position = s + Vector3(0, 0.2, 0)
		z.setup(self, zs, Art.random_zombie_key())
		zombies.append(z); made += 1
		z.tree_exiting.connect(func() -> void: zombies.erase(z))      # a freed corpse must not stay in the list (iterating it raised script errors)
	return made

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
	var alive := 0
	for z in zombies:
		if is_instance_valid(z) and not (z.get("dead") as bool): alive += 1
	var mode := "RTS VIEW" if rts else ("FIRST PERSON" if player.fp else "THIRD PERSON")
	if player.dead: hud.text = "YOU DIED - press R to restart"
	else:
		var ammo := "RELOADING" if player.weapon.is_reloading() else "%d / %d" % [player.weapon.ammo, player.weapon.stats.mag_size]
		if player.weapon.suppressed: mode += ", SUPPRESSED"
		hud.text = "HP %d   %s %s   Zombies %d   [%s]   v%s\nWASD move  Shift sprint  Alt walk  Ctrl crouch  Space jump  Mouse aim  LMB fire  RMB aim  R reload  1-3 weapons  T suppressor  V view  Tab RTS view  Esc pause/settings  M mute  F8 bug report" % [
			int(player.hp), player.weapon.stats.display_name, ammo, alive, mode, version]
	cross.visible = not rts and not player.dead and not (player.fp and player.aiming)   # iron sights replace the crosshair
	if _mark_t > 0.0:
		_mark_t -= dt
		if _mark_t <= 0.0:
			cross.text = "+"; cross.add_theme_color_override("font_color", Color.WHITE)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode == KEY_TAB:
		toggle_rts()
	if rts: rts_ctl.handle_input(e)

# --- hit marker ----------------------------------------------------------------------
var _mark_t: float = 0.0
func hit_marker(kill: bool) -> void:
	cross.text = "X" if kill else "x"; _mark_t = 0.18 if kill else 0.09
	cross.add_theme_color_override("font_color", Color(1, 0.25, 0.2) if kill else Color.WHITE)
