extends RefCounted
# Zombie records: plain data in arrays (struct-of-arrays), id-indexed, no nodes. Everything that is far away is only this.
# Modes: 0 idle (stands), 1 wander (walks the street lanes), 2 horde (walks to a target), 3 chase (heard something: walks to its spot).
const IDLE := 0
const WANDER := 1
const HORDE := 2
const CHASE := 3
var count: int = 0                      # live records
var top: int = 0                        # high-water mark of used ids
var alive := PackedByteArray()
var x := PackedFloat32Array()
var y := PackedFloat32Array()
var z := PackedFloat32Array()
var vx := PackedFloat32Array()          # current velocity (m/s), for smooth drawing between ticks
var vz := PackedFloat32Array()
var yaw := PackedFloat32Array()
var tx := PackedFloat32Array()          # where it is walking to
var tz := PackedFloat32Array()
var hp := PackedFloat32Array()
var mode := PackedByteArray()
var variant := PackedByteArray()        # which look (index into the sim's key list)
var zone := PackedInt32Array()
var node := PackedInt32Array()          # street node it is at / heading for (-1 none)
var seed_ := PackedInt32Array()         # per-record random state: deterministic and cheap
var t_next := PackedFloat32Array()      # earliest time the record wants to decide something again
var actor := PackedInt64Array()         # instance id of its zombie actor while one exists, else 0
var horde := PackedInt32Array()         # id of the horde (sim/zombie_sim.gd hordes) this record belongs to, 0 = none
var go_at := PackedFloat32Array()       # a record that heard something starts moving at this time (arrivals are spread out, not lockstep)
var special := PackedByteArray()        # 0 = regular, else 1 + index into the stats' mutant kinds (a brute stays a brute whenever it is promoted)
var height := PackedFloat32Array()      # its standing height in metres (picked once when it is made)
var _free := PackedInt32Array()

func _grow(n: int) -> void:
	alive.resize(n); x.resize(n); y.resize(n); z.resize(n); vx.resize(n); vz.resize(n); yaw.resize(n); tx.resize(n); tz.resize(n); hp.resize(n)
	mode.resize(n); variant.resize(n); zone.resize(n); node.resize(n); seed_.resize(n); t_next.resize(n); actor.resize(n); height.resize(n); special.resize(n); go_at.resize(n); horde.resize(n)

func add(px: float, py: float, pz: float, zone_id: int, node_id: int, var_i: int, hp_v: float, seed_v: int) -> int:
	var id: int
	if not _free.is_empty():
		id = _free[_free.size() - 1]; _free.resize(_free.size() - 1)
	else:
		id = top; top += 1
		if top > alive.size(): _grow(maxi(64, alive.size() * 2))
	alive[id] = 1; x[id] = px; y[id] = py; z[id] = pz; vx[id] = 0.0; vz[id] = 0.0; yaw[id] = fmod(float(seed_v & 1023) * 0.00614, TAU)
	tx[id] = px; tz[id] = pz; hp[id] = hp_v; mode[id] = IDLE; variant[id] = var_i; zone[id] = zone_id; node[id] = node_id
	seed_[id] = seed_v; t_next[id] = 0.0; actor[id] = 0; height[id] = 1.8; special[id] = 0; go_at[id] = 0.0; horde[id] = 0
	count += 1
	return id

func kill(id: int) -> void:
	if alive[id] == 0: return
	alive[id] = 0; actor[id] = 0; count -= 1
	_free.append(id)

# Cheap deterministic random in [0,1) from a record's own seed (xorshift); advances the seed.
func rnd(id: int) -> float:
	var s := seed_[id]
	s = s ^ (s << 13 & 0x7FFFFFFF); s = s ^ (s >> 17); s = s ^ (s << 5 & 0x7FFFFFFF)
	s = (s & 0x7FFFFFFF) | 1
	seed_[id] = s
	return float(s & 0xFFFFFF) / 16777216.0
