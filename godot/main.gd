extends Node3D
# Ground Zero Godot POC. World + spawning + cameras. Stats/art keys are data at the top.
const P := "res://Assets/Synty/PolygonApocalypse/Prefabs/"
const ART := {
	"city": "res://Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn",
	"chr.player": P + "Characters/SM_Chr_Soldier_Male_01.tscn",
	"chr.squad": [P + "Characters/SM_Chr_Soldier_Female_01.tscn", P + "Characters/SM_Chr_Sheriff_Male_01.tscn", P + "Characters/SM_Chr_Hunter_Male_01.tscn", P + "Characters/SM_Chr_Scout_Female_01.tscn"],
	"chr.zombie": [P + "Characters/SM_Chr_Zombie_Male_01.tscn", P + "Characters/SM_Chr_Zombie_Female_01.tscn", P + "Characters/SM_Chr_Zombie_Female_02.tscn", P + "Characters/SM_Chr_Zombie_Male_02.tscn"],
	"gun.rifle": P + "Weapons/Guns/SM_Wep_AssaultRifle_01.tscn",
}
const CFG := {"zombies": 5, "squad": 0, "zombie_hp": 3.0, "zombie_speed": [1.2, 2.6], "gun_dmg": 1.0, "gun_rate": 0.11,
	"squad_hp": 80.0, "squad_rate": 0.7, "squad_range": 45.0}
var player: CharacterBody3D
var squad: Array = []
var zombies: Array = []
var rts := false
var rts_cam: Camera3D
var rts_focus := Vector3.ZERO
var hud: Label
var city: Node
var car_pos := Vector3.ZERO

func _ready() -> void:
	city = load(ART["city"]).instantiate()
	add_child(city)
	var c := city.get_node_or_null("Main Camera")
	if c: c.queue_free()
	_tune_env(city.get_node("WorldEnvironment").environment)
	var g := StaticBody3D.new(); g.collision_layer = 17
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1500, 1, 1500); cs.shape = bx
	cs.position = Vector3(0, -0.5, 0); g.add_child(cs); add_child(g)
	_hud()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_all()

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
	var ch := Label.new(); ch.name = "Cross"; ch.text = "+"; ch.add_theme_font_size_override("font_size", 28)
	ch.set_anchors_preset(Control.PRESET_CENTER); ch.position -= Vector2(8, 18); cl.add_child(ch)

# --- finding open ground -------------------------------------------------
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func ground_at(x: float, z: float) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -5, z), 1)
	var r := _space().intersect_ray(q)
	if r.is_empty() or r.normal.y < 0.9 or r.position.y > 1.0 or (r.collider.collision_layer & 16) != 0: return null   # 16 = fallback ground (lake etc.)
	return r.position

func open_spot(x: float, z: float, clear: float = 1.5) -> Variant:
	var g = ground_at(x, z)
	if g == null: return null
	var sh := SphereShape3D.new(); sh.radius = clear
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
	q.transform = Transform3D(Basis(), g + Vector3(0, clear + 0.6, 0))
	if not _space().intersect_shape(q, 1).is_empty(): return null
	return g

func find_open(center: Vector3, rmin: float, rmax: float, clear: float, tries: int = 400) -> Variant:
	for i in tries:
		var a := randf() * TAU; var r := randf_range(rmin, rmax)
		var s = open_spot(center.x + cos(a) * r, center.z + sin(a) * r, clear)
		if s != null: return s
	return null

func _spawn_all() -> void:
	var start := Vector3(0, 0.1, 0)
	var away := Vector3.BACK
	var player_script := load("res://scripts/player.gd")
	player = CharacterBody3D.new(); player.set_script(player_script)
	add_child(player); player.global_position = start + Vector3(0, 0.3, 0)
	player.setup(self, ART["chr.player"], ART["gun.rifle"])
	player.yaw = atan2(away.x, away.z)  # face the car/squad; zombies come from behind the player's far side
	# zombies: ring around the start, mostly on the far side from the car
	var zs := load("res://scripts/zombie.gd")
	var n := 0
	for k in 600:
		if n >= CFG["zombies"]: break
		var s = find_open(start, 10, 40, 1.0, 1)
		if s == null: continue
		var z := CharacterBody3D.new(); z.set_script(zs); add_child(z)
		z.global_position = s + Vector3(0, 0.3, 0)
		z.setup(self, ART["chr.zombie"][randi() % ART["chr.zombie"].size()])
		zombies.append(z); n += 1
	print("GZ spawn ok: start=", start, " car=", cpos, " zombies=", n)

# --- targets for zombies -------------------------------------------------
func nearest_target(from: Vector3) -> Node3D:
	var best: Node3D = null; var bd := 1e9
	var all: Array = squad.duplicate(); all.append(player)
	for t in all:
		if t == null or not is_instance_valid(t) or t.dead: continue
		var d: float = (t.global_position - from).length_squared()
		if d < bd: bd = d; best = t
	return best

func nearest_zombie(from: Vector3, maxd: float) -> Node3D:
	var best: Node3D = null; var bd := maxd * maxd
	for z in zombies:
		if z.dead: continue
		var d: float = (z.global_position - from).length_squared()
		if d < bd: bd = d; best = z
	return best

# --- views ---------------------------------------------------------------
func toggle_rts() -> void:
	rts = not rts
	if rts:
		rts_focus = player.global_position
		rts_cam.current = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		player.cam.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

var rts_h := 55.0
func _process(dt: float) -> void:
	if player == null: return
	var alive := 0
	for z in zombies: if not z.dead: alive += 1
	var sq := 0
	for m in squad: if not m.dead: sq += 1
	var mode := "RTS" if rts else ("FIRST PERSON" if player.fp else "THIRD PERSON")
	hud.text = "HP %d   Zombies %d   Squad %d/%d   [%s]\nWASD move  Shift run  Ctrl crouch  Mouse aim  LMB fire  V view%s" % [
		player.hp, alive, sq, squad.size(), mode, "   (click ground = move squad)" if rts else ""]
	for c in get_children():
		if c is CanvasLayer:
			for l in c.get_children():
				if l.name == "Cross": l.visible = not rts and not player.dead
	if rts:
		var v := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): v.z -= 1
		if Input.is_key_pressed(KEY_S): v.z += 1
		if Input.is_key_pressed(KEY_A): v.x -= 1
		if Input.is_key_pressed(KEY_D): v.x += 1
		rts_focus += v * dt * rts_h * 0.9
		rts_cam.global_position = rts_focus + Vector3(0, rts_h, rts_h * 0.55)
		rts_cam.look_at(rts_focus, Vector3.UP)

func _unhandled_input(e: InputEvent) -> void:
	if rts and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: rts_h = max(15.0, rts_h - 5)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: rts_h = min(140.0, rts_h + 5)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var o := rts_cam.project_ray_origin(e.position); var d := rts_cam.project_ray_normal(e.position)
			var r := _space().intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 600, 1))
			if not r.is_empty():
				var i := 0
				for m in squad:
					if m.dead: continue
					var off := Vector3((i % 2) * 1.8 - 0.9, 0, (i / 2) * 1.8 - 0.9); i += 1
					m.move_to(r.position + off)

# --- shared fx -------------------------------------------------------------
var _snd: AudioStreamWAV
func tracer(a: Vector3, b: Vector3) -> void:
	var d := b - a; var l := d.length()
	if l < 0.5: return
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.03, 0.03, l); mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = a + d * 0.5; mi.look_at(b, Vector3.UP)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func sfx(pos: Vector3) -> void:
	if _snd == null:
		_snd = AudioStreamWAV.new(); _snd.format = AudioStreamWAV.FORMAT_8_BITS; _snd.mix_rate = 22050
		var b := PackedByteArray(); b.resize(2400)
		for i in 2400: b[i] = int(128 + (randf() - 0.5) * 220 * exp(-float(i) / 500.0)) & 255
		_snd.data = b
	var p := AudioStreamPlayer3D.new(); p.stream = _snd; p.unit_size = 12; p.max_distance = 120; p.volume_db = -4
	add_child(p); p.global_position = pos; p.play(); p.finished.connect(p.queue_free)
