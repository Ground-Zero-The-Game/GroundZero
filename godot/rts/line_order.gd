extends Node
# Drag-to-build order (docs/design-procedural-barricades.md, "Drawing feel"): ONE continuous drag; the structure appears as a ghost under the
# cursor as you drag (exact bags, exact cost), release confirms, right-click/Esc cancels. The path is smoothed as it is drawn, and a new drag
# that starts near the end of the previous line carries on from there. The shape comes from rts/line_gen.gd (the shared generator).
const LineGen := preload("res://rts/line_gen.gd")
const STEP := 0.35                    # metres of mouse travel between path points
const JOIN_RADIUS := 3.0              # a drag starting this near the end of the last line extends it

var ctl: Node
var main: Node
var active: bool = false              # a drag is in progress
var pts: PackedVector3Array = PackedVector3Array()
var courses: int = 2
var result: Dictionary = {}
var last_end: Variant = null          # end of the last confirmed line (a Vector3) or null
var _ghost: MultiMeshInstance3D
var _mat: StandardMaterial3D

func setup(c: Node, m: Node) -> void:
	ctl = c; main = m
	_mat = StandardMaterial3D.new(); _mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.3, 0.8, 0.4, 0.45); _mat.no_depth_test = false

func begin(p: Vector3) -> void:
	active = true
	pts = PackedVector3Array()
	if last_end != null and Vector2(p.x - (last_end as Vector3).x, p.z - (last_end as Vector3).z).length() <= JOIN_RADIUS: pts.append(last_end as Vector3)    # extend the old line
	pts.append(p); result = {}; _regen()

func update(p: Vector3) -> void:
	if not active: return
	var last := pts[pts.size() - 1]
	if Vector2(p.x - last.x, p.z - last.z).length() < STEP: return
	pts.append(p); _regen()

func set_courses(n: int) -> void:
	courses = clampi(n, 1, 4)
	if active: _regen()

func _regen() -> void:
	if pts.size() < 2: result = {}; _show(false); return
	result = LineGen.generate(pts, &"sandbag_wall", {"courses": courses})
	_show(true)

func have_sandbags() -> int:
	var inv: Object = main.get("player_inv")
	return inv.call("count", "sandbag") as int if inv != null else 0

func affordable() -> bool: return result.is_empty() or (result.cost.sandbag as int) <= have_sandbags()

func _show(on: bool) -> void:
	if _ghost == null:
		_ghost = MultiMeshInstance3D.new(); _ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ghost.material_override = _mat
		_ghost.multimesh = MultiMesh.new(); _ghost.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		main.add_child(_ghost)
	_ghost.visible = on
	if not on: return
	var bags: Array = result.bags
	var mm := _ghost.multimesh
	mm.instance_count = 0
	mm.mesh = LineGen.bag_mesh(0)
	mm.instance_count = bags.size()
	for i in bags.size(): mm.set_instance_transform(i, bags[i] as Transform3D)
	_mat.albedo_color = Color(0.3, 0.8, 0.4, 0.45) if affordable() else Color(0.95, 0.65, 0.2, 0.45)

# Release: returns {path, courses, result} for the builders, or {} when the line is too short to build anything.
func confirm() -> Dictionary:
	var out := {}
	if active and not result.is_empty() and (result.count as int) > 0:
		out = {"path": pts.duplicate(), "courses": courses, "result": result}
		last_end = pts[pts.size() - 1]
	cancel()
	return out

func cancel() -> void:
	active = false; pts = PackedVector3Array()
	if _ghost != null: _ghost.visible = false

# Text beside the cursor: how many bags, what it costs, what you have.
func draw(c: Control, mouse: Vector2) -> void:
	if not active or result.is_empty(): return
	var have := have_sandbags(); var need: int = result.cost.sandbag
	var txt := "Sandbag wall x%d courses: %d bags, %.1f m  |  cost %d sandbags (have %d)%s" % [courses, need, result.length, need, have, "  LINE CAPPED" if result.capped else ""]
	c.draw_string(ThemeDB.fallback_font, mouse + Vector2(18, -14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 0.95, 0.55) if need <= have else Color(0.98, 0.7, 0.3))
