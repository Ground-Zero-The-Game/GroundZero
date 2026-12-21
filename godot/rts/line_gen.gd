extends RefCounted
# The one place the RTS side reaches the line generator: the Map Editor/Sandbags thread's editor/line_build.gd when it exists on main,
# otherwise our stand-in rts/line_stub.gd (same API: generate / smooth / bag_mesh). See docs/design-procedural-barricades.md.
const REAL := "res://editor/line_build.gd"
const Stub := preload("res://rts/line_stub.gd")

static var _impl: GDScript

static func impl() -> GDScript:
	if _impl != null: return _impl
	_impl = Stub
	if ResourceLoader.exists(REAL):                                   # use the real generator only if it offers the whole API
		var r := load(REAL) as GDScript
		if r != null:
			var names := {}
			for m: Dictionary in r.get_script_method_list(): names[m.name] = true
			if names.has("generate") and names.has("smooth") and names.has("bag_mesh"): _impl = r
	return _impl

static func generate(path: PackedVector3Array, profile: StringName, opts: Dictionary) -> Dictionary: return impl().call("generate", path, profile, opts)
static func smooth(path: PackedVector3Array, strength: float = 0.5) -> PackedVector3Array: return impl().call("smooth", path, strength)
static func bag_mesh(variant: int = 0) -> Mesh: return impl().call("bag_mesh", variant)
