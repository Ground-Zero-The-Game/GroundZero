extends Node3D
# Zombie gore: flying chunks and severed limb pieces. One shared node (group "gore"), plain meshes moved by
# hand (no physics bodies, no particle systems), capped, so many zombies stay cheap.
# Art keys: "gore.chunk" (Synty gore chunks), "gore.limb" (placeholder capsule for a severed piece).
const SRC := "res://enemies/gore_src/SM_GoreChunk_0%d.fbx"
const MAX_BITS := 160
const MAX_POOLS := 40
const GRAVITY := 14.0

class Pool:
	var node: MeshInstance3D
	var radius: float
	var age: float = 0.0
	var life: float = 45.0

class Bit:
	var node: MeshInstance3D
	var vel: Vector3
	var spin: Vector3
	var life: float
	var age: float = 0.0
	var floor_y: float
	var lie: bool = false        # a limb: lies flat once it lands
	var kind: String = ""        # which gib (decides how it lies)
	var rest: bool = false
	var size: float = 1.0

var _chunks: Array[Mesh] = []
var _blood: StandardMaterial3D
var _skin: StandardMaterial3D
var _disc: CylinderMesh
var bits: Array[Bit] = []
var pools: Array[Pool] = []

# The shared gore node, made under `host` the first time anyone asks.
static func of(host: Node) -> Node:
	var g := host.get_tree().get_first_node_in_group("gore")
	if g == null:
		g = (load("res://enemies/gore.gd") as GDScript).new(); host.add_child(g)
	return g

func _init() -> void:
	add_to_group("gore")
	for i in range(1, 5):
		var s := (load(SRC % i) as PackedScene).instantiate()
		_chunks.append((s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh); s.free()
	_blood = StandardMaterial3D.new(); _blood.albedo_color = Color(0.42, 0.03, 0.03); _blood.roughness = 0.5
	_disc = CylinderMesh.new(); _disc.top_radius = 1.0; _disc.bottom_radius = 1.0; _disc.height = 0.01
	_disc.radial_segments = 10; _disc.rings = 0
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.26, 0.015, 0.015); pm.roughness = 0.35; _disc.material = pm
	_skin = StandardMaterial3D.new(); _skin.albedo_color = Color(0.62, 0.55, 0.5)

func _add(mesh: Mesh, mat: Material, pos: Vector3, vel: Vector3, life: float, size: float, floor_y: float) -> Bit:
	if bits.size() >= MAX_BITS:
		(bits.pop_front() as Bit).node.queue_free()
	var b := Bit.new(); b.node = MeshInstance3D.new(); b.node.mesh = mesh; b.node.material_override = mat
	b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b.node); b.node.global_position = pos; b.node.scale = Vector3.ONE * size
	b.vel = vel; b.life = life; b.size = size; b.floor_y = floor_y
	b.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	bits.append(b); set_process(true)
	return b

# n gore chunks thrown from pos, mostly along dir.
func chunks(pos: Vector3, dir: Vector3, n: int, speed: float, size: float, floor_y: float, life: float = 7.0) -> void:
	for i in n:
		var v := dir * speed * randf_range(0.4, 1.0) + Vector3(randf_range(-1, 1), randf_range(0.3, 1.6), randf_range(-1, 1)) * speed * 0.45
		_add(_chunks[randi() % _chunks.size()], _blood, pos, v, life * randf_range(0.7, 1.3), size * randf_range(0.6, 1.3), floor_y)

# Severed pieces use the City Zombies gib meshes (SM_Gib_*: forearm with hand, calf with foot, head), loaded once and
# shared; if the pack is missing they fall back to a plain capsule so a cut limb always shows something.
const GIB_DIR := "res://CityZombies/FBX/"
const GIBS := {"arm": ["SM_Gib_LowerArm_01"], "leg": ["SM_Gib_LowerLeg_01"], "head": ["SM_Gib_Head_Male_01", "SM_Gib_Head_Female_01"]}
var _gib_mesh := {}                    # name -> Mesh or null (not found)
var _gib_mat: StandardMaterial3D

func _gib(kind: String) -> Mesh:
	var names := GIBS.get(kind, []) as Array
	if names.is_empty(): return null
	var n := names[randi() % names.size()] as String
	if not _gib_mesh.has(n):
		var m: Mesh = null
		var path := GIB_DIR + n + ".fbx"
		if ResourceLoader.exists(path):
			var src := (load(path) as PackedScene).instantiate()
			var found := src.find_children("*", "MeshInstance3D", true, false)
			if not found.is_empty(): m = (found[0] as MeshInstance3D).mesh
			src.free()
		_gib_mesh[n] = m
	return _gib_mesh[n] as Mesh

# A severed piece that tumbles away and lies where it lands. kind: "arm", "leg" or "head"; scale follows the zombie's size gene.
func limb(pos: Vector3, vel: Vector3, length: float, radius: float, floor_y: float, kind: String = "", size: float = 1.0) -> void:
	var g := _gib(kind)
	if g != null:
		if _gib_mat == null: _gib_mat = (load("res://enemies/city_zombie.gd") as GDScript).call("_material", "PolygonZombie_Texture_01_A.png") as StandardMaterial3D
		var b := _add(g, _gib_mat, pos, vel, 30.0, size, floor_y)
		b.lie = true; b.kind = kind
		b.floor_y = floor_y + (0.05 if kind == "leg" else (0.08 if kind == "arm" else 0.13)) * size       # lies on its side: its half-thickness above the ground
		return
	var m := CapsuleMesh.new(); m.radius = radius; m.height = length; m.radial_segments = 6; m.rings = 2
	var b := _add(m, _skin, pos, vel, 25.0, 1.0, floor_y)
	b.lie = true; b.floor_y = floor_y + radius

# Blood out of a bullet hit: more and faster with more damage, thrown on along the shot.
func spray(pos: Vector3, dir: Vector3, dmg: float, floor_y: float) -> void:
	chunks(pos, dir, clampi(roundi(1.0 + dmg * 2.0), 2, 8), 2.0 + minf(dmg, 4.0), 0.22 + 0.06 * minf(dmg, 4.0), floor_y, 3.5)

# A blood pool on the ground that spreads to `radius` (a flat disc; the oldest goes when there are too many).
func pool(pos: Vector3, radius: float) -> void:
	if pools.size() >= MAX_POOLS:
		(pools.pop_front() as Pool).node.queue_free()
	var p := Pool.new(); p.radius = radius; p.node = MeshInstance3D.new(); p.node.mesh = _disc
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p.node); p.node.global_position = pos + Vector3(0, randf_range(0.012, 0.03), 0)   # each a little higher: no flicker where they overlap
	p.node.scale = Vector3(0.05, 1.0, 0.05)
	pools.append(p); set_process(true)

func _process(dt: float) -> void:
	if bits.is_empty() and pools.is_empty(): set_process(false); return
	var j := pools.size() - 1
	while j >= 0:
		var p := pools[j]; p.age += dt
		if p.age >= p.life:
			p.node.queue_free(); pools.remove_at(j)
		elif p.age < 2.5 or p.life - p.age < 2.0:
			var r := p.radius * minf(1.0 - pow(1.0 - minf(p.age / 2.5, 1.0), 2.0), (p.life - p.age) / 2.0)
			p.node.scale = Vector3(maxf(r, 0.01), 1.0, maxf(r, 0.01))
		j -= 1
	var i := bits.size() - 1
	while i >= 0:
		var b := bits[i]; b.age += dt
		if b.age >= b.life:
			b.node.queue_free(); bits.remove_at(i); i -= 1; continue
		if not b.rest:
			b.vel.y -= GRAVITY * dt
			b.node.position += b.vel * dt
			b.node.rotation += b.spin * dt
			if b.node.position.y <= b.floor_y and b.vel.y < 0.0:
				b.node.position.y = b.floor_y; b.rest = true
				if b.lie:
					match b.kind:
						"leg": b.node.rotation = Vector3(0.0, b.node.rotation.y, PI / 2)      # a long Y mesh lies along the ground
						"arm", "head": b.node.rotation = Vector3(0.0, b.node.rotation.y, 0.0)
						_: b.node.rotation = Vector3(PI / 2, b.node.rotation.y, 0.0)
		if b.life - b.age < 0.5: b.node.scale = Vector3.ONE * b.size * (b.life - b.age) * 2.0
		i -= 1
