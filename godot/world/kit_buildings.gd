extends RefCounted
# Placeable BUILDING prefabs generated from the kit packs (Police Station, Prison): each one is a Node3D with solid walls, a roof, interior props, and data on its
# root for the systems that make buildings useful:
#   meta "doors":      [{pos, face}]            entrances (local space)
#   meta "loot_spots": [{pos, tag}]             where containers/loot go (tags: desk, shelf, evidence, locker, bunk)
#   meta "footprint":  Vector2                  (x, z) metres, centred on the node origin
# build(id) returns the node (call anywhere; no scene tree needed). list() feeds the editor palette: {id, title, category, tags, footprint, kit}.
# The editor places them with art "kitbld.<name>"; map_world.spawn_object calls build().
const KitRegion := preload("res://world/kit_region.gd")

const DEFS := {
	"kitbld.police_station_small": {"title": "Police station (small)", "category": "Buildings/Police", "kit": "police", "tags": ["police", "enterable", "lootable"], "footprint": Vector2(20, 12)},
	"kitbld.police_station_large": {"title": "Police station (large)", "category": "Buildings/Police", "kit": "police", "tags": ["police", "enterable", "lootable"], "footprint": Vector2(40, 20)},
	"kitbld.police_cell_block": {"title": "Police cell block", "category": "Buildings/Police", "kit": "police", "tags": ["police", "cells", "enterable"], "footprint": Vector2(30, 10)},
	"kitbld.police_garage": {"title": "Police car park", "category": "Buildings/Police", "kit": "police", "tags": ["police", "garage", "vehicles"], "footprint": Vector2(40, 30)},
	"kitbld.prison_block": {"title": "Prison cell block", "category": "Buildings/Prison", "kit": "prison", "tags": ["prison", "cells", "enterable", "lootable"], "footprint": Vector2(40, 12)},
}

static func list() -> Array:
	var out: Array = []
	for id: String in DEFS:
		var d: Dictionary = (DEFS[id] as Dictionary).duplicate(); d["id"] = id; out.append(d)
	return out

static func available(id: String) -> bool:
	return DEFS.has(id) and DirAccess.open((KitRegion.PACK[(DEFS[id] as Dictionary)["kit"]] as String) + "FBX") != null

static func build(id: String) -> Node3D:
	if not available(id): return null
	var d: Dictionary = DEFS[id]
	var ctx := KitRegion.new_ctx(d["kit"] as String)
	var root := ctx["root"] as Node3D
	var loot: Array = []; var doors: Array = []
	match id:
		"kitbld.police_station_small": _station(ctx, 20.0, 12.0, loot, doors, false)
		"kitbld.police_station_large": _station(ctx, 40.0, 20.0, loot, doors, true)
		"kitbld.police_cell_block": _cell_block(ctx, 30.0, 10.0, loot, doors)
		"kitbld.police_garage": _garage(ctx, 40.0, 30.0, loot, doors)
		"kitbld.prison_block": KitRegion.slab(ctx, Vector3(0, 0.03, 0), Vector3(39.4, 0.06, 11.4), "floor", false); KitRegion.hall(ctx, Vector3.ZERO, 40.0, 12.0, true); doors.append({"pos": Vector3(0, 0, 6.0), "face": Vector3(0, 0, 1)}); loot.append({"pos": Vector3(-16, 0, -4), "tag": "bunk"}); loot.append({"pos": Vector3(0, 0, -4), "tag": "bunk"}); loot.append({"pos": Vector3(16, 0, -4), "tag": "bunk"})
	root.set_meta("doors", doors); root.set_meta("loot_spots", loot); root.set_meta("footprint", d["footprint"]); root.set_meta("art_key", id)
	return root

# --- Police station: 2.5 m wall pieces (windows and solid), entrance bay on the south side, flat roof with a parapet, desks, chairs, computers, shelves ---
static func _station(ctx: Dictionary, w: float, d: float, loot: Array, doors: Array, big: bool) -> void:
	var x0 := -w * 0.5; var z0 := -d * 0.5; var h := 3.0
	for i in int(w / 2.5):
		var x := x0 + 2.5 * (i + 0.5)
		KitRegion.piece(ctx, "SM_Bld_Wall_Window_Large_01" if i % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x, 0, z0), PI, "wall")
		KitRegion.piece(ctx, "SM_Bld_Wall_Door_01" if absf(x) < 3.0 else ("SM_Bld_Wall_Window_Large_01" if i % 2 == 0 else "SM_Bld_Wall_Cell_01"), Vector3(x, 0, z0 + d), 0.0, "wall")      # double door in the middle of the south wall
	doors.append({"pos": Vector3(0, 0, z0 + d + 1.2), "face": Vector3(0, 0, 1)})
	for j in int(d / 2.5):
		var z := z0 + 2.5 * (j + 0.5)
		KitRegion.piece(ctx, "SM_Bld_Wall_Window_Large_01" if j % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x0, 0, z), -PI / 2.0, "wall")
		KitRegion.piece(ctx, "SM_Bld_Wall_Window_Large_01" if j % 2 == 0 else "SM_Bld_Wall_Cell_01", Vector3(x0 + w, 0, z), PI / 2.0, "wall")
	KitRegion.slab(ctx, Vector3(0, h + 0.15, 0), Vector3(w, 0.3, d), "roof")
	for i in int(w / 2.5):
		KitRegion.piece(ctx, "SM_Bld_Roof_Edge_01", Vector3(x0 + 2.5 * (i + 0.5), h + 0.3, z0 - 0.1), 0.0, "wall", false)
		KitRegion.piece(ctx, "SM_Bld_Roof_Edge_01", Vector3(x0 + 2.5 * (i + 0.5), h + 0.3, z0 + d + 0.1), PI, "wall", false)
	KitRegion.slab(ctx, Vector3(0, 0.03, 0), Vector3(w - 0.6, 0.06, d - 0.6), "floor", false)                # the floor, so the inside is not the outside ground
	var rows := 2 if big else 1; var per := int((w - 6.0) / 5.0)
	for r in rows:
		for i in per:
			var p := Vector3(x0 + 4.0 + i * 5.0, 0, z0 + 3.0 + r * 5.0)
			KitRegion.piece(ctx, "SM_Prop_Desk_0%d" % (1 + (i + r) % 3), p, 0.0, "prop")
			KitRegion.piece(ctx, "SM_Prop_Chair_0%d" % (1 + (i + r) % 4), p + Vector3(0, 0, 1.2), PI, "prop", false)
			if i % 2 == 0: KitRegion.piece(ctx, "SM_Prop_Computer_01", p + Vector3(0, 0.75, 0), 0.0, "prop", false)
			loot.append({"pos": p + Vector3(0, 0, 0.6), "tag": "desk"})
	for i in int(w / 8.0):
		var sp := Vector3(x0 + 3.0 + i * 8.0, 0, z0 + 0.5)
		if KitRegion.piece(ctx, "SM_Prop_Shelf_01", sp, 0.0, "prop") != null: loot.append({"pos": sp + Vector3(0, 0, 0.6), "tag": "shelf"})
	loot.append({"pos": Vector3(0, 0, z0 + d - 1.5), "tag": "evidence"})

# --- cell block: a hall split into 5 m cells by wall pieces, a bench in each, cell doors on the south side ---
static func _cell_block(ctx: Dictionary, w: float, d: float, loot: Array, doors: Array) -> void:
	var x0 := -w * 0.5; var z0 := -d * 0.5
	for i in int(w / 2.5):
		var x := x0 + 2.5 * (i + 0.5)
		KitRegion.piece(ctx, "SM_Bld_Wall_Cell_01", Vector3(x, 0, z0), PI, "wall")
		if absf(x) < 1.3: doors.append({"pos": Vector3(0, 0, z0 + d + 1.0), "face": Vector3(0, 0, 1)}); continue          # a doorway gap in the south wall
		KitRegion.piece(ctx, "SM_Bld_Wall_Window_Cell_01" if i % 3 == 1 else "SM_Bld_Wall_Cell_01", Vector3(x, 0, z0 + d), 0.0, "wall")
	for j in int(d / 2.5):
		KitRegion.piece(ctx, "SM_Bld_Wall_Cell_01", Vector3(x0, 0, z0 + 2.5 * (j + 0.5)), -PI / 2.0, "wall")
		KitRegion.piece(ctx, "SM_Bld_Wall_Cell_01", Vector3(x0 + w, 0, z0 + 2.5 * (j + 0.5)), PI / 2.0, "wall")
	KitRegion.slab(ctx, Vector3(0, 3.15, 0), Vector3(w, 0.3, d), "roof")
	KitRegion.slab(ctx, Vector3(0, 0.03, 0), Vector3(w - 0.6, 0.06, d - 0.6), "floor", false)
	for i in int(w / 5.0) + 1:                                      # cell partitions every 5 m, across the back half of the hall
		for j in int(d * 0.5 / 2.5): KitRegion.piece(ctx, "SM_Bld_Wall_Cell_01", Vector3(x0 + i * 5.0, 0, z0 + 2.5 * (j + 0.5)), PI / 2.0, "wall")
	for i in int(w / 5.0):
		KitRegion.piece(ctx, "SM_Prop_Bench_01", Vector3(x0 + 2.5 + i * 5.0, 0, z0 + 1.0), 0.0, "prop")
		loot.append({"pos": Vector3(x0 + 2.5 + i * 5.0, 0, z0 + 2.0), "tag": "bunk"})

# --- car park: a fenced yard, a gate, parking lines and parked cars ---
static func _garage(ctx: Dictionary, w: float, d: float, loot: Array, doors: Array) -> void:
	for i in int(w / 2.5):
		var x := -w * 0.5 + 2.5 * (i + 0.5)
		KitRegion.piece(ctx, "SM_Bld_Fence_01", Vector3(x, 0, -d * 0.5), 0.0, "fence")
		if absf(x) > 2.6: KitRegion.piece(ctx, "SM_Bld_Fence_01", Vector3(x, 0, d * 0.5), 0.0, "fence")
	KitRegion.piece(ctx, "SM_Bld_Fence_Gate_01", Vector3(0, 0, d * 0.5), 0.0, "fence", false)
	for j in int(d / 2.5):
		KitRegion.piece(ctx, "SM_Bld_Fence_01", Vector3(-w * 0.5, 0, -d * 0.5 + 2.5 * (j + 0.5)), PI / 2.0, "fence")
		KitRegion.piece(ctx, "SM_Bld_Fence_01", Vector3(w * 0.5, 0, -d * 0.5 + 2.5 * (j + 0.5)), PI / 2.0, "fence")
	for i in 3:
		KitRegion.slab(ctx, Vector3(-10.0 + i * 10.0, 0.03, -5.0), Vector3(10.0, 0.04, 10.0), "road", false)
		KitRegion.piece(ctx, "SM_Veh_Car_01", Vector3(-10.0 + i * 10.0, 0, -5.0), PI / 2.0, "prop")
		loot.append({"pos": Vector3(-10.0 + i * 10.0, 0, -5.0), "tag": "vehicle"})
	doors.append({"pos": Vector3(0, 0, d * 0.5 + 1.0), "face": Vector3(0, 0, 1)})
