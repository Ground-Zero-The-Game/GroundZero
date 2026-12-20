extends Node
# Fog of war for the RTS view only (backlog R1). A low-res reveal mask (1 texel per `fog_cell` metres, 2 channels:
# R = seen right now, G = explored earlier) is stamped by each unit's sight circle and read by rts/fog.gdshader.
# Enemies outside the seen area are hidden. The first-person and third-person views are not fogged.
# Not done yet: line of sight against buildings, sight shrinking at night, towers and binoculars (all data on top of this).
const MAP_ORIGIN := Vector2(-330.0, -330.0)
const MAP_SIZE := 660.0
const SHADER := preload("res://rts/fog.gdshader")

var ctl: Node
var main: Node
var on: bool = false
var cell: float = 2.0
var w: int = 330
var vis: PackedByteArray = PackedByteArray()        # seen now (0..255, soft edge)
var expl: PackedByteArray = PackedByteArray()       # explored (0 or 255), kept
var _img: Image
var _tex: ImageTexture
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _t: float = 0.0
var _clock: float = 0.0
var _last_cells: Dictionary = {}

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m
	cell = ctl.get("stats").get("fog_cell") as float
	w = int(MAP_SIZE / cell)
	vis.resize(w * w); expl.resize(w * w)
	_img = Image.create_empty(w, w, false, Image.FORMAT_RGB8)
	_tex = ImageTexture.create_from_image(_img)
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	_mat.set_shader_parameter("mask", _tex); _mat.set_shader_parameter("map_size", MAP_SIZE); _mat.set_shader_parameter("map_origin", MAP_ORIGIN)
	_quad = MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2, 2); _quad.mesh = qm
	_quad.material_override = _mat; _quad.extra_cull_margin = 16384.0; _quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.layers = 1 << 19; _quad.visible = false

# fog_cell changed in rts.tres: rebuild the mask grid at the new resolution (what was explored is forgotten).
func reconfigure() -> void:
	var nc := ctl.get("stats").get("fog_cell") as float
	if is_equal_approx(nc, cell): return
	cell = nc; w = int(MAP_SIZE / cell)
	vis.resize(w * w); expl.resize(w * w); vis.fill(0); expl.fill(0)
	_img = Image.create_empty(w, w, false, Image.FORMAT_RGB8)
	_tex = ImageTexture.create_from_image(_img); _mat.set_shader_parameter("mask", _tex)
	_last_cells.clear(); _lit.clear()                             # indices of the old grid are meaningless now
	if on: update_mask()

func attach(cam: Camera3D) -> void:
	if _quad.get_parent() == null: cam.add_child(_quad)

func enter() -> void:
	on = true; _quad.visible = true; _clock = 0.0; _last_cells.clear()
	update_mask()

func leave() -> void:
	on = false; _quad.visible = false
	_show_hidden()                                              # give back only what the fog hid (other systems hide sleeping zombies themselves)

func _process(dt: float) -> void:
	if not on: return
	_t += dt; _mat.set_shader_parameter("t", _t)
	_hide_enemies()                                       # every frame: a zombie that wakes or spawns out of sight must not flash on screen for a tick
	_clock -= dt
	if _clock > 0.0: return
	_clock = 0.15
	var moved := false                                    # rebuild only when somebody changed cell
	for u: Node3D in ctl.call("live_units"):
		var c := _cell_of(u.global_position)
		if _last_cells.get(u, Vector2i(-9999, 0)) != c: moved = true; _last_cells[u] = c
	if moved: update_mask()

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf((p.x - MAP_ORIGIN.x) / cell)), int(floorf((p.z - MAP_ORIGIN.y) / cell)))

# Incremental: only the cells that were lit last time are cleared and only the cells in sight now are stamped, and only those
# pixels are rewritten (a full 330x330 rebuild cost ~5 ms per call in GDScript).
var _lit: PackedInt32Array = PackedInt32Array()      # cell indices stamped as visible by the last update

func update_mask() -> void:
	for i in _lit:                                   # clear last time's sight (explored memory stays)
		vis[i] = 0
		_img.set_pixel(i % w, i / w, Color8(0, expl[i], 0, 0))
	_lit.clear()
	var r: float = ctl.get("stats").get("sight_radius") as float
	var f: float = ctl.get("stats").get("sight_feather") as float
	var rc := int(ceilf(r / cell))
	var cell_vis := {}                               # cell index -> strongest sight value this update
	for u: Node3D in ctl.call("live_units"):
		var c := _cell_of(u.global_position)
		for dz in range(-rc, rc + 1):
			var z := c.y + dz
			if z < 0 or z >= w: continue
			for dx in range(-rc, rc + 1):
				var x := c.x + dx
				if x < 0 or x >= w: continue
				var d := Vector2(dx, dz).length() * cell
				if d > r: continue
				var v := int(clampf((r - d) / f, 0.0, 1.0) * 255.0)
				var i := z * w + x
				if v > (cell_vis.get(i, 0) as int): cell_vis[i] = v
	for i: int in cell_vis:
		var v: int = cell_vis[i]
		vis[i] = v
		if v > 128: expl[i] = 255
		_lit.append(i)
		_img.set_pixel(i % w, i / w, Color8(v, expl[i], 0, 0))
	_tex.update(_img)

# 0..1: how much of this spot is in sight right now; and whether it has ever been seen.
func seen_at(p: Vector3) -> float:
	var c := _cell_of(p)
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= w: return 0.0
	return vis[c.y * w + c.x] / 255.0

func explored_at(p: Vector3) -> bool:
	var c := _cell_of(p)
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < w and expl[c.y * w + c.x] > 0

var _hidden: Dictionary = {}          # zombies this fog hid (and so must show again); nothing else is touched

# The fog only ever hides, and gives back what it hid. It used to write `visible = seen` on every zombie each frame, which fought the
# population and horde tiers (they hide sleeping zombies): zombies blinked in and out and sleepers were shown on leaving the view.
func _hide_enemies() -> void:
	for z in main.get("zombies"):
		if not is_instance_valid(z): continue
		if seen_at(z.global_position) > 0.5:
			if _hidden.has(z): z.visible = true; _hidden.erase(z)
		elif z.visible:
			z.visible = false; _hidden[z] = true

func _show_hidden() -> void:
	for z in _hidden: if is_instance_valid(z): z.visible = true
	_hidden.clear()
