extends Node
# Palette thumbnails: one small SubViewport renders each art key once, cached in memory and on disk (user://editor_thumbs5/).
# Not used headless. Ask with request(key); `ready_key(key, tex)` fires when a picture exists.
signal ready_key(key: String, tex: Texture2D)
const Palette := preload("res://editor/palette.gd")
const SIZE := 128
const DIR := "user://editor_thumbs6"      # bump when the framing changes: old pictures are then ignored
var cache: Dictionary = {}
var _queue: Array[String] = []
var _busy: bool = false
var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)
	_vp = SubViewport.new(); _vp.size = Vector2i(SIZE, SIZE); _vp.own_world_3d = true; _vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_vp)
	_cam = Camera3D.new(); _vp.add_child(_cam); _holder = Node3D.new(); _vp.add_child(_holder)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, -30, 0); _vp.add_child(l)
	var e := WorldEnvironment.new(); var env := Environment.new(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.7, 0.7); e.environment = env; _vp.add_child(e)

func forget(key: String) -> void:           # a template was saved again: drop its picture so it is redrawn
	cache.erase(key); _queue.erase(key)
	var f := "%s/%s.png" % [DIR, key]
	if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

# A template's picture: every object at its offset, framed together.
func _template_node(key: String) -> Node3D:
	var root := Node3D.new()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://editor/templates/%s.json" % key.trim_prefix("tpl.")))
	if not (d is Dictionary): return root
	for o: Dictionary in ((d as Dictionary).get("objects", []) as Array):
		var art := str(o.get("art", ""))
		if art.begins_with("wr.") or art.begins_with("zone.") or art.begins_with("route.") or str(o.get("kind", "")) in ["road", "region", "zone", "route"]: continue
		var n := Palette.make_node(art, true); var off := o["off"] as Array
		n.position = Vector3(off[0], off[1], off[2]); n.rotation.y = float(o.get("yaw", 0.0)); n.scale = Vector3.ONE * float(o.get("scale", 1.0)); root.add_child(n)
	return root

# Camera direction per kind: kit buildings low (facades); templates from their own angle and height, so two flat yards do not look the same.
func _view_dir(key: String) -> Vector3:
	if key.begins_with("kitbld."): return Vector3(0.45, 0.4, 1).normalized()
	if key.begins_with("tpl."):
		var h := absi(key.hash())
		return Vector3(0, 0.55 + 0.15 * (h / 8 % 3), 1).rotated(Vector3.UP, (h % 5 - 2) * 0.35).normalized()      # front-ish: a building seen from behind reads as a box
	return Vector3(1, 0.8, 1).normalized()

# Crop to what was drawn and scale it up, so every template picture fills the same box whatever its footprint.
static func _fill(img: Image) -> Image:
	var used := img.get_used_rect()
	if used.size.x < 2 or used.size.y < 2: return img
	var cut := img.get_region(used)
	var k := float(SIZE - 4) / maxf(used.size.x, used.size.y)
	cut.resize(maxi(1, int(used.size.x * k)), maxi(1, int(used.size.y * k)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create(SIZE, SIZE, false, cut.get_format())
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), (Vector2i(SIZE, SIZE) - cut.get_size()) / 2)
	return out

func drop_queue() -> void: _queue.clear()

func request(key: String) -> void:
	if DisplayServer.get_name() == "headless": return
	if cache.has(key): ready_key.emit(key, cache[key]); return
	var f := "%s/%s.png" % [DIR, key]
	if FileAccess.file_exists(f):
		var img := Image.load_from_file(f)
		if img: cache[key] = ImageTexture.create_from_image(img); ready_key.emit(key, cache[key]); return
	if not _queue.has(key): _queue.append(key)
	if not _busy: _run()

func _run() -> void:
	_busy = true
	while not _queue.is_empty():
		var key: String = _queue.pop_front()
		var n := _template_node(key) if key.begins_with("tpl.") else Palette.make_node(key, true); _holder.add_child(n)
		var box := AABB()
		for m in n.find_children("*", "MeshInstance3D", true, false): box = box.merge((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()) if box.size != Vector3.ZERO else (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		var r := maxf(box.size.length() * 0.5, 0.3)
		_cam.global_position = box.get_center() + _view_dir(key) * r * 1.7; _cam.look_at(box.get_center())
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		n.queue_free()
		if img and key.begins_with("tpl."): img = _fill(img)
		if img: img.save_png("%s/%s.png" % [DIR, key]); cache[key] = ImageTexture.create_from_image(img); ready_key.emit(key, cache[key])
	_busy = false
