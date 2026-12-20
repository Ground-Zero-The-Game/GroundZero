extends RefCounted
# Art name -> PackedScene. Names are Synty prefab names (SM_Prop_Barricade_03, SM_Bld_House_01) or core/art.gd keys (prop.crate).
# The prefab folders are indexed once, lazily, by file name; the first hit wins (Apocalypse, then Town, then Military).
const Art := preload("res://core/art.gd")
const ROOTS := ["res://Assets/Synty/PolygonApocalypse/Prefabs", "res://Assets/Synty/PolygonTown/Prefabs", "res://Assets/PolygonTown/Prefabs", "res://Assets/Synty/PolygonMilitary/Prefabs"]
static var _index := {}
static var _built := false

static func scene(art: String) -> PackedScene:
	if Art.KEYS.has(art): return Art.scene(art)
	if not _built: _build()
	var path: String = _index.get(art, "")
	return load(path) as PackedScene if path != "" else null

static func has(art: String) -> bool:
	if Art.KEYS.has(art): return true
	if not _built: _build()
	return _index.has(art)

static func names() -> Array:
	if not _built: _build()
	return _index.keys()

static func _build() -> void:
	_built = true
	for r: String in ROOTS: _walk(r)

static func _walk(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".tscn"):
			var k := f.get_basename()
			if not _index.has(k): _index[k] = dir + "/" + f
	for sub in d.get_directories(): _walk(dir + "/" + sub)
