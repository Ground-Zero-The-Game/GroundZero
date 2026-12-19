extends RefCounted
# Vault and climb shortcuts for the navigation mesh. Low barriers (barricades, fences, low walls, cars)
# are not on the mesh, so paths go round them; this puts a NavigationLink3D across each one that is worth
# it, tagged with the height class of player/vault.gd (CLASSES): "vault" up to 1.25 m, "climb" up to 2.1 m.
# Layers: WALK 1 (the mesh), VAULT 2, CLIMB 4. Vault links are on layer 2, so the default path mask
# (WALK|VAULT = 3) uses them; climb links are on layer 4: ask with mask 7 to include them.
const Vault := preload("res://player/vault.gd")
const LAYER_WALK := 1
const LAYER_VAULT := 2
const LAYER_CLIMB := 4
const FRAGMENTS := ["Barricade", "Barrier", "Fence", "Wall", "Sandbag", "Roadblock", "Car_Wrecked", "SM_Veh_", "Crate_Wall", "Planter"]
const MIN_LONG := 1.8         # shorter than this: walk round it
const SPACING := 4.0          # one link per this much barrier length
const MAX_LINKS := 700
const DETOUR := 3.0           # keep a link only if the walk round is this many times longer than hopping across

# Returns [{a, b, cls}] (and adds NavigationLink3D nodes under `into`).
static func build(nav: Node, into: Node3D, groups: Array[Node]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var vault_h := Vault.CLASSES.vault.max_h as float; var climb_h := Vault.CLASSES.climb.max_h as float
	for root in groups:
		for n in root.get_children():
			if out.size() >= MAX_LINKS: return out
			var nm := String(n.name)
			var hit := false
			for f: String in FRAGMENTS:
				if nm.contains(f): hit = true; break
			if not hit or not (n is Node3D): continue
			var box := _aabb(n as Node3D)
			if box.size == Vector3.ZERO: continue
			var h := box.size.y
			if h < Vault.MIN_H or h > climb_h: continue
			var cls := "vault" if h <= vault_h else "climb"
			var thick_max := Vault.CLASSES[cls].max_thick as float
			var long_axis := Vector3.RIGHT if box.size.x >= box.size.z else Vector3.BACK
			var thin_axis := Vector3.BACK if box.size.x >= box.size.z else Vector3.RIGHT
			var longl := maxf(box.size.x, box.size.z); var thin := minf(box.size.x, box.size.z)
			if longl < MIN_LONG or thin > thick_max: continue
			var c := box.get_center()
			var count := clampi(int(longl / SPACING) + 1, 1, 3)
			for i in count:
				var along := (float(i) - (count - 1) * 0.5) * minf(SPACING, longl / count)
				var mid := c + long_axis * along
				var a: Vector3 = nav.call("snap", mid + thin_axis * (thin * 0.5 + 0.7))
				var b: Vector3 = nav.call("snap", mid - thin_axis * (thin * 0.5 + 0.7))
				if Vector2(a.x, a.z).distance_to(Vector2(mid.x, mid.z) + Vector2(thin_axis.x, thin_axis.z) * (thin * 0.5 + 0.7)) > 0.9: continue     # not on the mesh
				if Vector2(b.x, b.z).distance_to(Vector2(mid.x, mid.z) - Vector2(thin_axis.x, thin_axis.z) * (thin * 0.5 + 0.7)) > 0.9: continue
				if absf(a.y - b.y) > 0.8: continue
				var around := _walk_len(nav, a, b)
				if around >= 0.0 and around < a.distance_to(b) * DETOUR: continue                  # easy to walk round: no link
				var link := NavigationLink3D.new()
				link.bidirectional = true; link.navigation_layers = LAYER_VAULT if cls == "vault" else LAYER_CLIMB
				link.start_position = a; link.end_position = b; link.enter_cost = 1.0; link.travel_cost = 1.5
				link.set_meta("vault_class", cls)
				into.add_child(link)
				out.append({"a": a, "b": b, "cls": cls})
	return out

static func _walk_len(nav: Node, a: Vector3, b: Vector3) -> float:
	var p := nav.call("path", a, b, LAYER_WALK) as PackedVector3Array     # the mesh only: how far is it round?
	var l := 0.0
	for i in range(1, p.size()): l += p[i].distance_to(p[i - 1])
	if p.size() < 2 or p[p.size() - 1].distance_to(b) > 1.5: return -1.0      # no way round at all
	return l

static func _aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back(); stack.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var b := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			if first: box = b; first = false
			else: box = box.merge(b)
	return box
