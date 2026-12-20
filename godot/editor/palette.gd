extends RefCounted
# Palette data and art keys for the editor. Art key "prop.<name>" -> Apocalypse Props/SM_Prop_<name>.tscn, "bld.<name>" -> Buildings/SM_Bld_<name>.tscn.
# (Moves into core/art.gd when World's note fixes the key vocabulary.) Markers (spawn, loot) are plain coloured boxes, no art.
const BASE := "res://Assets/Synty/PolygonApocalypse/Prefabs/"
# World-sim zones and routes (docs/world-sim.md): painted as polygons / polylines, same object model as roads and biome regions.
const ZONES := {"zone.density_low": Color(0.4, 0.8, 0.4), "zone.density_high": Color(0.9, 0.3, 0.2), "zone.turf": Color(0.3, 0.5, 0.95), "zone.safe": Color(0.9, 0.9, 0.9), "route.scout": Color(1.0, 0.8, 0.1)}
const MARKERS := {"spawn.lone_npc": Color(0.6, 0.9, 0.95), "spawn.player": Color(0.3, 0.9, 0.3), "spawn.zombie": Color(0.9, 0.2, 0.2), "spawn.survivor": Color(0.3, 0.6, 0.95), "loot.crate": Color(0.95, 0.7, 0.2), "loot.cabinet": Color(0.8, 0.5, 0.2), "slot.window_planks": Color(0.6, 0.45, 0.25), "slot.door_barricade": Color(0.5, 0.35, 0.2), "slot.sandbag_line": Color(0.75, 0.68, 0.45), "note.pin": Color(1.0, 0.25, 0.85)}      # note.pin: a note for Claude, text in extra.text
# World regions ("wr.<name>"): a whole pack map or biome chunk placed, moved and rotated as ONE unit on the world grid (docs/map-editor.md, M4).
# Data only: footprint size in metres (x, z), colour and, later, the scene to stream in when the region is near. The editor draws a flat plate + label, never the full scene.
const REGION_GRID := 128.0
const REGIONS := {
	"wr.city": {"size": [660.0, 660.0], "color": Color(0.5, 0.5, 0.6), "scene": "city"},
	"wr.town": {"size": [384.0, 384.0], "color": Color(0.75, 0.6, 0.45), "scene": "synty/town-godot Demo.tscn"},      # sizes of the pack maps below are GUESSES until measured (docs/missing-assets.md)
	"wr.prison": {"size": [256.0, 256.0], "color": Color(0.55, 0.55, 0.55), "scene": "synty/prison-map-fbx"},
	"wr.police": {"size": [128.0, 128.0], "color": Color(0.35, 0.45, 0.7), "scene": "synty/police-station-fbx"},
	"wr.woodland": {"size": [512.0, 512.0], "color": Color(0.25, 0.5, 0.3), "scene": "synty/woodland-map-fbx"},
	"wr.construction": {"size": [256.0, 256.0], "color": Color(0.9, 0.75, 0.2), "scene": "synty/construction-fbx"},
	"wr.nightclubs": {"size": [192.0, 192.0], "color": Color(0.7, 0.3, 0.8), "scene": "synty/nightclubs-fbx"},
	"wr.office": {"size": [256.0, 256.0], "color": Color(0.5, 0.6, 0.8), "scene": "synty/office-fbx"},
	"wr.warehouse": {"size": [256.0, 256.0], "color": Color(0.45, 0.5, 0.35), "scene": "synty/military-warehouse-fbx"},
	"wr.apocalypse": {"size": [660.0, 660.0], "color": Color(0.6, 0.5, 0.45), "scene": "apocalypse-godot Demo scenes"},
	"wr.blank_256": {"size": [256.0, 256.0], "color": Color(0.4, 0.6, 0.4)},
	"wr.blank_512": {"size": [512.0, 512.0], "color": Color(0.4, 0.5, 0.6)},
	"wr.forest_256": {"size": [256.0, 256.0], "color": Color(0.2, 0.5, 0.25)},
	"wr.alpine_512": {"size": [512.0, 512.0], "color": Color(0.8, 0.85, 0.9)},
}
static var _cache: Dictionary = {}

static func list(kind: String) -> Array:   # sorted art keys of a kind: "prop" or "bld"
	var key := "list." + kind
	if _cache.has(key): return _cache[key]
	var dir := "Props/" if kind == "prop" else "Buildings/"
	var pre := "SM_Prop_" if kind == "prop" else "SM_Bld_"
	var out: Array = []
	for f0 in DirAccess.get_files_at(BASE + dir):
		var f := f0.trim_suffix(".remap")                 # an exported build lists scenes as "<name>.tscn.remap"
		if f.ends_with(".tscn") and f.begins_with(pre): out.append(f.trim_suffix(".tscn"))       # Synty prefab names (SM_Prop_Crate_01): World's art catalog resolves them, so the game spawns them too
	out.sort(); _cache[key] = out; return out

static func kind_of(art: String) -> String:
	if REGIONS.has(art) or art.begins_with("wr."): return "world_region"
	if art.begins_with("zone."): return "zone"
	if art.begins_with("route."): return "route"
	if MARKERS.has(art): return art.get_slice(".", 0)
	return "building" if (art.begins_with("bld.") or art.begins_with("SM_Bld_")) else "prop"

static func scene_path(art: String) -> String:
	if art.begins_with("SM_Prop_"): return BASE + "Props/" + art + ".tscn"
	if art.begins_with("SM_Bld_"): return BASE + "Buildings/" + art + ".tscn"
	if art.begins_with("SM_Veh_"): return BASE + "Vehicles/" + art + ".tscn"
	if art.begins_with("prop."): return BASE + "Props/SM_Prop_" + art.trim_prefix("prop.") + ".tscn"
	if art.begins_with("bld."): return BASE + "Buildings/SM_Bld_" + art.trim_prefix("bld.") + ".tscn"
	return ""

# One node for an art key: the Synty scene (physics stripped) or, for markers and anything missing, a coloured box.
static func make_node(art: String, with_art: bool = true, solid: bool = false) -> Node3D:
	if art.begins_with("wr."): return _region_plate(art)
	var p := scene_path(art)
	if with_art and p != "" and ResourceLoader.exists(p):
		var n := (load(p) as PackedScene).instantiate() as Node3D
		if not solid: _strip(n)
		return n
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.6, 1.0, 0.6) if MARKERS.has(art) else Vector3(1, 1, 1)
	var mat := StandardMaterial3D.new(); mat.albedo_color = MARKERS.get(art, Color(0.6, 0.6, 0.65)); b.material = mat
	m.mesh = b; m.position.y = 0.5; var root := Node3D.new(); root.add_child(m); return root

static func _strip(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D: c.queue_free()
		else: _strip(c)

static func region_size(art: String) -> Vector2:
	var sz := (REGIONS.get(art, {"size": [256.0, 256.0]}) as Dictionary)["size"] as Array
	return Vector2(sz[0], sz[1])

# One flat box and one label: two draw calls per region, however large the pack map is.
static func _region_plate(art: String) -> Node3D:
	var sz := region_size(art); var root := Node3D.new()
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(sz.x, 0.4, sz.y)
	var mat := StandardMaterial3D.new(); mat.albedo_color = ((REGIONS.get(art, {}) as Dictionary).get("color", Color(0.5, 0.5, 0.5)) as Color); mat.albedo_color.a = 0.45
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; b.material = mat
	m.mesh = b; m.position.y = 0.2; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(m)
	var l := Label3D.new(); l.text = art.trim_prefix("wr."); l.font_size = 256; l.pixel_size = 0.05; l.rotation.x = -PI / 2.0; l.position.y = 0.6; l.no_depth_test = true; root.add_child(l)
	return root

# Zones, regions, routes and markers have no model: their thumbnail is a small colour swatch (cached, no rendering, works headless).
static func swatch_color(art: String) -> Color:
	if ZONES.has(art): return ZONES[art]
	if MARKERS.has(art): return MARKERS[art]
	if REGIONS.has(art): return (REGIONS[art] as Dictionary)["color"]
	return Color(0, 0, 0, 0)
static func swatch(art: String) -> Texture2D:
	var key := "sw." + art
	if _cache.has(key): return _cache[key]
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8); img.fill(Color(0.1, 0.1, 0.1))
	img.fill_rect(Rect2i(3, 3, 42, 42), swatch_color(art))
	if art.begins_with("zone.") or art.begins_with("route."): img.fill_rect(Rect2i(14, 14, 20, 20), Color(0.1, 0.1, 0.1, 0.35))      # hollow centre: an area, not a thing
	var t := ImageTexture.create_from_image(img); _cache[key] = t; return t
