extends Node3D
# Ground Zero (Godot): builds the level, spawns the player and zombies, HUD, and the Tab RTS view.
const Art := preload("res://core/art.gd")
const Player := preload("res://player/player.gd")
const Zombie := preload("res://enemies/zombie.gd")
const Squad := preload("res://squad/squad.gd")
const Pause := preload("res://ui/pause.gd")
const BugReport := preload("res://ui/bug_report.gd")
const Fx := preload("res://weapons/fx.gd")
const START := Vector3(0.0, 0.2, 0.0)
const ZOMBIES := 6
const SQUAD := 0            # squad code is kept for the RTS view; not part of Milestone 1

var player: Player
var squad: Array[Node3D] = []
var zombies: Array[Node3D] = []
var rts: bool = false
var rts_cam: Camera3D
var rts_focus: Vector3 = Vector3.ZERO
var rts_h: float = 55.0
var hud: Label
var cross: Label
var city: Node
var version: String = "dev"
var pause_menu: Pause
var bug_report: BugReport

func _ready() -> void:
	if OS.has_environment("GZ_NOCITY"): _test_level()
	else:
		city = Art.scene("city").instantiate(); add_child(city)
		var c := city.get_node_or_null("Main Camera")
		if c: c.queue_free()
		_tune_env((city.get_node("WorldEnvironment") as WorldEnvironment).environment)
	var g := StaticBody3D.new(); g.collision_layer = 17      # 16 marks the fallback ground
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1500, 1, 1500)
	cs.shape = bx; cs.position = Vector3(0, -0.5, 0); g.add_child(cs); add_child(g)
	add_child(Fx.new())
	_hud()
	pause_menu = Pause.new(); add_child(pause_menu)
	bug_report = BugReport.new(); add_child(bug_report)
	if FileAccess.file_exists("res://version.txt"): version = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_all()

func _test_level() -> void:   # flat lit ground, for fast tests without the city
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.6, 0); l.shadow_enabled = true; add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.7); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.6; we.environment = e; add_child(we)
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); m.mesh = pm; add_child(m)
	var curb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 0.15, 6)
	cs.shape = bx; curb.add_child(cs); var cm := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; cm.mesh = bm; curb.add_child(cm)
	var ramp := StaticBody3D.new(); var rcs := CollisionShape3D.new(); var rbx := BoxShape3D.new(); rbx.size = Vector3(8, 0.4, 14)
	rcs.shape = rbx; ramp.add_child(rcs); var rm := MeshInstance3D.new(); var rbm := BoxMesh.new(); rbm.size = rbx.size; rm.mesh = rbm; ramp.add_child(rm)
	add_child(ramp); ramp.position = Vector3(40, 1.9, -9.0); ramp.rotation.x = deg_to_rad(18.0)      # an 18 degree ramp at x=40, for the ramp test
	add_child(curb); curb.position = Vector3(0, 0.075, -6.0)      # a 15 cm curb 3 m ahead of the start, for the step-up test

func _tune_env(e: Environment) -> void:
	e.fog_enabled = true
	e.fog_light_color = Color(1.0, 0.72, 0.45)
	e.fog_density = 0.002
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.006
	e.volumetric_fog_albedo = Color(1.0, 0.78, 0.55)
	e.glow_enabled = true
	e.glow_intensity = 0.3

func _hud() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	hud = Label.new(); hud.position = Vector2(16, 12); hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_outline_color", Color.BLACK); hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(hud)
	cross = Label.new(); cross.text = "+"; cross.add_theme_font_size_override("font_size", 28)
	cross.set_anchors_preset(Control.PRESET_CENTER); cross.position -= Vector2(8, 18); cl.add_child(cross)

# --- open ground ------------------------------------------------------------
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func ground_at(x: float, z: float) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -5, z), 1)
	var r := _space().intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.9 or (r.position as Vector3).y > 1.0: return null
	return r.position

func open_spot(x: float, z: float, clear: float) -> Variant:
	var g: Variant = ground_at(x, z)
	if g == null: return null
	var sh := SphereShape3D.new(); sh.radius = clear
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
	q.transform = Transform3D(Basis(), (g as Vector3) + Vector3(0, clear + 0.6, 0))
	if not _space().intersect_shape(q, 1).is_empty(): return null
	return g

func _spawn_all() -> void:
	player = Player.new(); add_child(player); player.global_position = START
	player.setup(self, load("res://player/player.tres"), load("res://weapons/rifle.tres"))
	for i in SQUAD:
		var m := Squad.new(); add_child(m); m.global_position = START + Vector3(2.0 + i * 1.5, 0, 2.0)
		m.setup(self, "chr.squad.%d" % (i % 4), load("res://weapons/rifle.tres"), 80.0)
		squad.append(m)
	spawn_zombies(ZOMBIES, START, 12.0, 35.0)
	rts_cam = Camera3D.new(); rts_cam.fov = 50.0; rts_cam.far = 1500.0; add_child(rts_cam)
	print("GZ spawn ok: zombies=", zombies.size())

# Spawns up to `count` zombies on open ground in a ring around `around`. Returns how many appeared.
# Also used by the pause menu's test button.
func spawn_zombies(count: int, around: Vector3, rmin: float, rmax: float) -> int:
	var zs: Resource = load("res://enemies/zombie.tres")
	var made := 0; var tries := 0
	while made < count and tries < 800:
		tries += 1
		var a := randf() * TAU; var r := randf_range(rmin, rmax)
		var s: Variant = open_spot(around.x + cos(a) * r, around.z + sin(a) * r, 1.0)
		if s == null: continue
		var z := Zombie.new(); add_child(z); z.global_position = (s as Vector3) + Vector3(0, 0.2, 0)
		z.setup(self, zs, "chr.zombie.%d" % (randi() % 4))
		zombies.append(z); made += 1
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
		rts_focus = player.global_position; rts_cam.current = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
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
	if rts:
		var v := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): v.z -= 1.0
		if Input.is_key_pressed(KEY_S): v.z += 1.0
		if Input.is_key_pressed(KEY_A): v.x -= 1.0
		if Input.is_key_pressed(KEY_D): v.x += 1.0
		rts_focus += v * dt * rts_h * 0.9
		rts_cam.global_position = rts_focus + Vector3(0, rts_h, rts_h * 0.55)
		rts_cam.look_at(rts_focus, Vector3.UP)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode == KEY_TAB:
		toggle_rts()
	if rts and e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP: rts_h = maxf(15.0, rts_h - 5.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: rts_h = minf(140.0, rts_h + 5.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var o := rts_cam.project_ray_origin(mb.position); var d := rts_cam.project_ray_normal(mb.position)
			var r := _space().intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 600.0, 1))
			if not r.is_empty():
				var i := 0
				for m in squad:
					if m.get("dead") as bool: continue
					m.call("move_to", (r.position as Vector3) + Vector3((i % 2) * 1.8 - 0.9, 0, (i / 2) * 1.8 - 0.9)); i += 1

# --- hit marker ----------------------------------------------------------------------
var _mark_t: float = 0.0
func hit_marker(kill: bool) -> void:
	cross.text = "X" if kill else "x"; _mark_t = 0.18 if kill else 0.09
	cross.add_theme_color_override("font_color", Color(1, 0.25, 0.2) if kill else Color.WHITE)
