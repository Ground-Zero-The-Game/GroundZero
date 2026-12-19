extends Node3D
# War-torn street clutter (A-C): Synty props the demo city does not use (intact vehicles, barricades,
# junk piles, dumpsters, camps) scattered over street-level ground from the data table below, so
# blocks look different from each other. Placement is seeded: the same world every run. Props keep
# their own colliders (solid) and are batched like the rest (world/batch.gd), then hidden at distance.
# The navigation mesh is baked after this, so zombies path around what is placed here.
const Batch := preload("res://world/batch.gd")
const P := "res://Assets/Synty/PolygonApocalypse/Prefabs/"
const HALF := 220.0                  # scatter area: the town and its edge, in metres from the origin
const KEEP_CLEAR := 24.0            # nothing within this distance of the player start (the test walks and aims around it)
const SEED := 20261219
# cat: group name; dir: prefab folder; items: prefab names; n: how many to place; r: room it needs (m);
# wall: "near" = only within `wall` metres of a wall and turned parallel to it, "any" = anywhere on the street.
const TABLE := [
	{"cat": "vehicle", "dir": "Vehicles/", "items": ["SM_Veh_Ambulance_01", "SM_Veh_Army_Truck_01", "SM_Veh_Buggy_01", "SM_Veh_Camper_01", "SM_Veh_Car_Medium_01",
		"SM_Veh_Caravan_01", "SM_Veh_GolfCart_01", "SM_Veh_HotRod_01", "SM_Veh_IceCream_01", "SM_Veh_Muscle_01", "SM_Veh_NewsVan_01", "SM_Veh_Ute_01", "SM_Veh_Prison_Bus_01"],
	 "n": 34, "r": 3.0, "wall": "any"},
	{"cat": "bike", "dir": "Vehicles/", "items": ["SM_Veh_Moped_01", "SM_Veh_Motorbike_01", "SM_Veh_Motorbike_Apoco_01"], "n": 12, "r": 1.2, "wall": "near"},
	{"cat": "barricade", "dir": "Props/", "items": ["SM_Prop_Barricade_01", "SM_Prop_Barricade_02", "SM_Prop_Barricade_03", "SM_Prop_Barricade_04", "SM_Prop_Barricade_05",
		"SM_Prop_Barricade_06", "SM_Prop_Barricade_07", "SM_Prop_Barricade_08", "SM_Prop_Barricade_09", "SM_Prop_Barricade_10", "SM_Prop_Barricade_Concrete_01",
		"SM_Prop_Barricade_Corrugated_01", "SM_Prop_Barricade_DiamondPlate_01", "SM_Prop_Barricade_Metal_01", "SM_Prop_Barricade_Pallet_01", "SM_Prop_Barricade_Wired_01",
		"SM_Prop_Barricade_Wired_02", "SM_Prop_Barrier_Rubble_01"],
	 "n": 44, "r": 1.8, "wall": "any"},
	{"cat": "junk", "dir": "Props/", "items": ["SM_Prop_JunkPile_01", "SM_Prop_Dumpster_01", "SM_Prop_Dumpster_02", "SM_Prop_DustBin_01", "SM_Prop_Cart_01",
		"SM_Prop_Crate_Open_01", "SM_Prop_Crate_Open_02", "SM_Prop_BarrelStack_01", "SM_Prop_BarrelStack_02", "SM_Prop_Barrel_Old_01", "SM_Prop_Barrel_Warning_01",
		"SM_Prop_BurnPile_01", "SM_Prop_BurnPile_02", "SM_Prop_Gas_Table_01", "SM_Prop_Car_Wrecked_Wheel_01", "SM_Prop_Car_Wrecked_Wheel_03"],
	 "n": 70, "r": 1.2, "wall": "near"},
	{"cat": "cones", "dir": "Props/", "items": ["SM_Prop_Cone_01", "SM_Prop_Cone_01", "SM_Prop_Barrel_Coloured_01", "SM_Prop_Barrel_Warning_01"], "n": 30, "r": 0.5, "wall": "any"},
]
# A camp: a fire with chairs and supplies around it, placed near a wall.
const CAMPS := 9
const CAMP := [["SM_Prop_FirePit_01", Vector2(0, 0)], ["SM_Prop_Camp_Chair_01", Vector2(1.5, 0.4)], ["SM_Prop_Camp_Chair_01", Vector2(-1.3, 1.0)],
	["SM_Prop_Camp_Chair_01", Vector2(0.2, -1.6)], ["SM_Prop_Crate_01", Vector2(2.4, -1.4)], ["SM_Prop_Barrel_01", Vector2(-2.3, -1.0)]]

var placed: Array[Dictionary] = []       # {cat, art (prefab name), pos}
var _level: Node
var _taken: Array[Vector3] = []          # x, z, radius of everything placed, to keep gaps
var _cache := {}

func build(level: Node) -> int:
	_level = level
	var rng := RandomNumberGenerator.new(); rng.seed = SEED
	var holder := Node3D.new(); holder.name = "Props"; add_child(holder)
	for row: Dictionary in TABLE:
		var items: Array = (row["items"] as Array).filter(func(n: String) -> bool: return _scene(row["dir"] as String, n) != null)
		if items.is_empty(): continue
		for i in (row["n"] as int):
			var spot := _find(rng, row["r"] as float, row["wall"] as String)
			if spot.is_empty(): continue
			var name_: String = items[rng.randi() % items.size()]
			_put(holder, row["cat"] as String, row["dir"] as String, name_, spot["pos"] as Vector3, (spot["yaw"] as float) + (PI if rng.randf() < 0.5 else 0.0), rng)
	for i in CAMPS:
		var spot := _find(rng, 3.4, "near")
		if spot.is_empty(): continue
		var yaw := rng.randf() * TAU
		for c: Array in CAMP:
			var o := (c[1] as Vector2).rotated(yaw)
			var pos := (spot["pos"] as Vector3) + Vector3(o.x, 0.0, o.y)
			var g: Variant = _level.call("ground_at", pos.x, pos.z)
			if g != null: _put(holder, "camp", "Props/", c[0] as String, g as Vector3, rng.randf() * TAU, rng)
	Batch.run(holder, holder)
	return placed.size()

func _scene(dir: String, name_: String) -> PackedScene:
	var k := dir + name_
	if not _cache.has(k): _cache[k] = load(P + dir + name_ + ".tscn") if ResourceLoader.exists(P + dir + name_ + ".tscn") else null
	return _cache[k] as PackedScene

func _put(holder: Node3D, cat: String, dir: String, name_: String, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var n := _scene(dir, name_).instantiate() as Node3D
	holder.add_child(n); n.global_position = pos; n.rotation.y = yaw
	placed.append({"cat": cat, "art": name_, "pos": pos})

# A free street spot: open ground, room for `r`, far from the start and from what is placed, and (for
# "near") beside a wall. Returns {pos, yaw} (yaw runs along the wall) or {}.
func _find(rng: RandomNumberGenerator, r: float, wall: String) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = (_level as Node3D).get_world_3d().direct_space_state
	for t in 60:
		var x := rng.randf_range(-HALF, HALF); var z := rng.randf_range(-HALF, HALF)
		if Vector2(x, z).length() < KEEP_CLEAR: continue
		var s: Variant = _level.call("open_spot", x, z, r)
		if s == null: continue
		var pos := s as Vector3
		if pos.y < -0.5: continue
		var ok := true
		for q in _taken:
			if Vector2(q.x - pos.x, q.y - pos.z).length() < q.z + r: ok = false; break
		if not ok: continue
		var yaw := rng.randf() * TAU; var wall_d := 99.0
		for k in 8:     # nearest wall within 6 m, by eight rays at chest height
			var a := TAU * k / 8.0; var d := Vector3(cos(a), 0.0, sin(a))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), pos + Vector3(0, 1.0, 0) + d * 6.0, 1))
			if not hit.is_empty():
				var dd := (hit.position as Vector3).distance_to(pos + Vector3(0, 1.0, 0))
				if dd < wall_d: wall_d = dd; yaw = atan2(-d.x, -d.z) + PI * 0.5       # parallel to the wall
		if wall == "near" and wall_d > 6.0: continue
		_taken.append(Vector3(pos.x, pos.z, r))
		return {"pos": pos, "yaw": yaw}
	return {}
