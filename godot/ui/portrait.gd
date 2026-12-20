extends TextureRect
# Face portrait of any character (squad cards, dialogue, inventory). A small SubViewport that shares the game's 3D world
# and looks at the target's head; it only renders when asked (UPDATE_ONCE), so it costs one 96x96 render per refresh.
# Use:  var p := Portrait.make(unit); card.add_child(p)        (Portrait = preload("res://ui/portrait.gd"))
#       p.refresh()    after the outfit or health changes; it also refreshes itself every `interval` seconds while visible.
#       p.set_target(other_unit)
# The target needs `global_transform` only; its forward is -Z. `head_height` is metres above its feet (people ~1.62).
var target: Node3D
var head_height: float = 1.62
var interval: float = 2.0
var _vp: SubViewport
var _cam: Camera3D
var _t: float = 0.0

const FOG_LAYER := 1 << 19           # visual layer 20: the RTS fog quad lives on it; portrait cameras do not draw it

static func make(who: Node3D, px: int = 96, head_h: float = 1.62, every: float = 2.0) -> TextureRect:
	var p := (load("res://ui/portrait.gd") as GDScript).new() as TextureRect
	p.set("head_height", head_h); p.set("interval", every); p.call("_build", px); p.call("set_target", who)
	return p

func _build(px: int) -> void:
	custom_minimum_size = Vector2(px, px); expand_mode = TextureRect.EXPAND_IGNORE_SIZE; stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_vp = SubViewport.new(); _vp.size = Vector2i(px, px); _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED; _vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; _vp.handle_input_locally = false; _vp.gui_disable_input = true
	_cam = Camera3D.new(); _cam.fov = 28.0; _cam.near = 0.05; _cam.far = 30.0; _cam.cull_mask = 0xFFFFF & ~FOG_LAYER; _vp.add_child(_cam); add_child(_vp)
	texture = _vp.get_texture()

func set_target(who: Node3D) -> void:
	target = who; refresh()

func refresh() -> void:
	if target == null or not is_instance_valid(target) or not is_inside_tree(): return
	var head := target.global_position + Vector3(0, head_height, 0)
	var fwd := -target.global_transform.basis.z.normalized()
	# the camera shares the game world: if a wall stands in front of the face (a unit in a doorway or beside a building) the card
	# showed plaster. Try the front, then each side, and take the first side with 0.9 m clear (else the front, shortened).
	var space := target.get_world_3d().direct_space_state
	var best := fwd; var best_d := 0.0
	for dir: Vector3 in [fwd, fwd.rotated(Vector3.UP, 0.7), fwd.rotated(Vector3.UP, -0.7), fwd.rotated(Vector3.UP, 1.4), fwd.rotated(Vector3.UP, -1.4)]:
		var q := PhysicsRayQueryParameters3D.create(head, head + dir * 0.9, 1); q.exclude = [target.get_rid()] if target is CollisionObject3D else []
		var h := space.intersect_ray(q)
		var d := 0.9 if h.is_empty() else head.distance_to(h.position as Vector3)
		if d > best_d: best_d = d; best = dir
		if d >= 0.9: break
	_cam.global_position = head + best * maxf(best_d - 0.1, 0.35) + Vector3(0, 0.03, 0)
	_cam.look_at(head, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_t += dt
	if _t >= interval: _t = 0.0; refresh()
