extends Control
# RTS minimap (top-right, RTS view only). Draws what the fog of war lets you know: explored ground (dim) and ground in sight
# (lighter), your squad, and zombies only where they are in sight right now. Shapes differ as well as colours
# (squad = square, you = ring, zombie = triangle) so it reads with any colour vision. Click to move the RTS camera.
const UITheme := preload("res://ui/theme.gd")
const SIZE := 190
const STEP := 5                       # fog cells per minimap pixel
var main: Node
var _img: Image
var _tex: ImageTexture
var _px: int = 0
var _t: float = 0.0

func setup(m: Node) -> void:
	main = m; custom_minimum_size = Vector2(SIZE, SIZE); size = Vector2(SIZE, SIZE); mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIZE - 12; offset_right = -12; offset_top = 44; offset_bottom = 44 + SIZE; visible = false

func _fog() -> Node:
	var r: Variant = main.get("rts_ctl")
	return null if r == null else (r as Node).get("fog") as Node

func _process(dt: float) -> void:
	var on := (main.get("rts") as bool)
	if on != visible: visible = on
	if not on: return
	_t -= dt
	if _t > 0.0: return
	_t = 1.0; _rebuild(); queue_redraw()          # 66x66 px every second: the fog itself only changes slowly

func _rebuild() -> void:
	var fog := _fog()
	if fog == null: return
	var w := fog.get("w") as int; var vis: PackedByteArray = fog.get("vis"); var expl: PackedByteArray = fog.get("expl")
	_px = w / STEP
	var data := PackedByteArray(); data.resize(_px * _px * 4)
	for y in _px:
		for x in _px:
			var i := (y * STEP) * w + x * STEP
			var o := (y * _px + x) * 4
			var c := Color(0.07, 0.07, 0.06) if expl[i] == 0 else (Color(0.34, 0.38, 0.3) if vis[i] > 100 else Color(0.2, 0.22, 0.19))
			data[o] = int(c.r * 255.0); data[o + 1] = int(c.g * 255.0); data[o + 2] = int(c.b * 255.0); data[o + 3] = 255
	if _img == null or _img.get_width() != _px: _img = Image.create_empty(_px, _px, false, Image.FORMAT_RGBA8); _tex = ImageTexture.create_from_image(_img)
	_img.set_data(_px, _px, false, Image.FORMAT_RGBA8, data); _tex.update(_img)

func _world_to_map(p: Vector3) -> Vector2:
	var fog := _fog()
	var org: Vector2 = fog.get_script().get("MAP_ORIGIN"); var sz: float = fog.get_script().get("MAP_SIZE")
	return Vector2((p.x - org.x) / sz, (p.z - org.y) / sz) * SIZE

func _draw() -> void:
	var fog := _fog()
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), Color(0, 0, 0, 0.8))
	if fog == null or _tex == null: return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), false)
	var rts := main.get("rts_ctl") as Node
	var friend := UITheme.friend(); var enemy := UITheme.enemy()
	for z: Vector3 in (rts.call("enemy_points") as Array):                      # zombies: only while in sight
		if (fog.call("seen_at", z) as float) < 0.5: continue
		var q := _world_to_map(z)
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -3), q + Vector2(3, 3), q + Vector2(-3, 3)]), enemy)
	for u: Node3D in (rts.call("live_units") as Array):
		var q := _world_to_map(u.global_position)
		if u == main.get("player"): draw_arc(q, 4.0, 0.0, TAU, 12, Color.WHITE, 2.0)
		else: draw_rect(Rect2(q - Vector2(2.5, 2.5), Vector2(5, 5)), friend)
	var f := _world_to_map(rts.get("focus") as Vector3)
	draw_rect(Rect2(f - Vector2(14, 10), Vector2(28, 20)), Color(1, 1, 1, 0.8), false, 1.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)), UITheme.C_BORDER, false, 2.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var fog := _fog()
		if fog == null: return
		var org: Vector2 = fog.get_script().get("MAP_ORIGIN"); var sz: float = fog.get_script().get("MAP_SIZE")
		var p := (e as InputEventMouseButton).position / SIZE * sz + org
		var r := main.get("rts_ctl") as Node
		var fc := r.get("focus") as Vector3
		r.set("focus", Vector3(p.x, fc.y, p.y)); accept_event()
