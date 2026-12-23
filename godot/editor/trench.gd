extends RefCounted
# Trench carving (docs/design-procedural-barricades.md). Pure data on the terrain objects' heights: lowers every height sample near the path
# by `depth` metres (flat floor `floor_half` wide, smooth banks `bank` wide). The terrain object (World's terrain_cell.gd) then redraws and re-collides.
const LB := preload("res://editor/line_build.gd")
const TBrush := preload("res://editor/terrain_brush.gd")

# Lowers the terrain cells under `path` (smoothed Vector2 points). Applies to the map straight away and returns the undo commands
# (["set", id, "extra", old_extra, new_extra]) for the caller to group with the line object. Cells that do not exist are skipped: no terrain, no carve.
static func carve(ed: Node, path: Array, pf: Dictionary) -> Array:
	var cmds: Array = []
	if path.size() < 2: return cmds
	var depth := float(pf.get("depth", 1.2)); var half := float(pf.get("floor_half", 0.75)); var bank := float(pf.get("bank", 1.0)); var reach := half + bank + 0.5
	var done: Dictionary = {}
	for pt: Vector2 in path:
		var id: int = ed.terrain_cell_at(pt.x, pt.y)
		if id > 0 and not done.has(id): done[id] = true
	for id: int in done:
		var o: Dictionary = ed.map.objects[id]; var ex: Dictionary = o["extra"]; var old := ex.duplicate(true)
		if not old.has("heights"): old["heights"] = TBrush.to_array(TBrush.heights_of(ex))
		var sz := float(ex.get("size", 128.0)); var res := float(ex.get("res", 1.0)); var n := TBrush.grid_n(sz, res)
		var h := TBrush.heights_of(ex); var cp: Vector3 = ed.map.pos_of(id); var ox := cp.x - sz * 0.5; var oz := cp.z - sz * 0.5
		var changed := false
		for k in path.size() - 1:
			var a: Vector2 = path[k]; var b: Vector2 = path[k + 1]
			var c0 := clampi(floori((minf(a.x, b.x) - reach - ox) / res), 0, n - 1); var c1 := clampi(ceili((maxf(a.x, b.x) + reach - ox) / res), 0, n - 1)
			var r0 := clampi(floori((minf(a.y, b.y) - reach - oz) / res), 0, n - 1); var r1 := clampi(ceili((maxf(a.y, b.y) + reach - oz) / res), 0, n - 1)
			for r in range(r0, r1 + 1):
				for c in range(c0, c1 + 1):
					var p := Vector2(ox + c * res, oz + r * res)
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var t := 1.0 - smoothstep(half, half + bank, d)          # 1 on the floor, 0 past the bank
					if t <= 0.0: continue
					var target := (old["heights"] as Array)[r * n + c] as float - depth * t
					if target < h[r * n + c] - 0.001: h[r * n + c] = target; changed = true
		if not changed: continue
		var nx := ex.duplicate(true); nx["heights"] = TBrush.to_array(h)
		ed.map.set_field(id, "extra", nx); cmds.append(["set", id, "extra", old, nx])
	return cmds

# Ground height for the lining: the terrain cell's own height data where there is a cell (so it follows the carve exactly), else the ray fallback.
static func ground_fn(ed: Node, near_y: float) -> Callable:
	var fb: Callable = preload("res://editor/line_tool.gd").ground_fn(ed, near_y)
	return func(x: float, z: float) -> float:
		var id: int = ed.terrain_cell_at(x, z)
		if id == 0: return fb.call(x, z)
		var ex: Dictionary = ed.map.objects[id]["extra"]; var cp: Vector3 = ed.map.pos_of(id); var sz := float(ex.get("size", 128.0))
		return cp.y + TBrush.height_at(TBrush.heights_of(ex), sz, float(ex.get("res", 1.0)), x - (cp.x - sz * 0.5), z - (cp.z - sz * 0.5))
