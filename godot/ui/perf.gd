extends CanvasLayer
# F3: performance overlay. FPS, frame time, zombie count and tiers, and where the time goes
# (script/animation process, physics, navigation, GPU render, draw calls, triangles). Averaged over half a second.
var label: Label
var _acc := 0.0
var _n := 0
var _sum := {}
var _vp: RID
var _cur_worst: float = 0.0               # slowest frame in the current half second
var _buckets := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])      # ten half-seconds = the last 5 s
var _bi: int = 0

func _ready() -> void:
	layer = 100
	label = Label.new(); label.position = Vector2(8, 96); label.visible = false
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7)); label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	_vp = get_viewport().get_viewport_rid()

func set_shown(on: bool) -> void:
	label.visible = on; RenderingServer.viewport_set_measure_render_time(_vp, on)
func is_shown() -> bool: return label.visible

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F3:
		set_shown(not label.visible)

func _process(dt: float) -> void:
	if not label.visible: return
	_acc += dt; _n += 1; _cur_worst = maxf(_cur_worst, dt)
	for k: String in ["proc", "phys", "nav", "gpu", "cpu", "calls", "tris"]: _sum[k] = (_sum.get(k, 0.0) as float) + _read(k)
	if _acc < 0.5: return
	var main := get_parent()
	var alive := 0; var tier := [0, 0, 0, 0]
	for z: Node in (main.get("zombies") as Array):
		if is_instance_valid(z) and not (z.get("dead") as bool): alive += 1; tier[z.get("lod") as int] += 1
	var f := 1.0 / float(_n)
	var horde := get_tree().get_first_node_in_group("horde")
	var noises := (horde.get("noises_per_s") as float) if horde else 0.0
	var hms := (horde.get("stat_ms") as float) if horde else 0.0
	label.text = "FPS %d   frame %.1f ms\nzombies %d alive (tiers %d/%d/%d/%d)\nprocess (scripts, animation) %.1f ms\nphysics %.1f ms   navigation %.1f ms\nrender: cpu %.1f ms  gpu %.1f ms\ndraw calls %d   triangles %dk\nnoises/s %.1f   horde tick %.2f ms   darkness %.1f   lights %d" % [
		Engine.get_frames_per_second(), _acc * 1000.0 * f, alive, tier[0], tier[1], tier[2], tier[3],
		(_sum["proc"] as float) * f * 1000.0, (_sum["phys"] as float) * f * 1000.0, (_sum["nav"] as float) * f * 1000.0,
		(_sum["cpu"] as float) * f, (_sum["gpu"] as float) * f, int((_sum["calls"] as float) * f), int((_sum["tris"] as float) * f / 1000.0), noises, hms, (horde.call("darkness") as float) if horde else 0.0, (horde.call("light_count") as int) if horde else 0]
	_buckets[_bi] = _cur_worst; _bi = (_bi + 1) % 10; _cur_worst = 0.0
	var worst := 0.0
	for b in _buckets: worst = maxf(worst, b)
	label.text += "\nworst frame in the last 5 s: %.0f ms" % (worst * 1000.0)
	_acc = 0.0; _n = 0; _sum.clear()

func _read(k: String) -> float:
	match k:
		"proc": return Performance.get_monitor(Performance.TIME_PROCESS)
		"phys": return Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		"nav": return Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS)
		"gpu": return RenderingServer.viewport_get_measured_render_time_gpu(_vp)
		"cpu": return RenderingServer.viewport_get_measured_render_time_cpu(_vp)
		"calls": return Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_: return Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
