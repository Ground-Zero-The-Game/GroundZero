extends RefCounted
# A building job (backlog I4): the squad works through ONE building, ONE room at a time.
#   stack: everyone gathers at a staging spot outside the first room
#   per room: all walk in together (attack-move: they stop and fight if a zombie shows), call the room clear,
#             then for loot / barricade ONE unit works while the others guard, and the job moves to the next room
# Orders handed to units carry this job's id; a unit given any other order drops out of the job. While a unit has an enemy
# in sight the job waits (combat pauses it) and carries on afterwards.
# Containers and window/door slots are PLACEHOLDERS (spots round the room centre) until World provides real ones (I3, M3).
const Cmd := preload("res://rts/command.gd")
const STAGE_BACK := 3.5             # metres short of the first room the squad stacks up
const ARRIVE := 8.0                 # seconds a leg may take before the job carries on without stragglers

var ctl: Node
var main: Node
var id: int = 0
var building: String = ""
var kind: StringName = &"clear"     # clear | loot | barricade | outpost (= barricade, then the radio table)
var units: Array[Node3D] = []
var rooms: Array[Vector3] = []      # visiting order, nearest next
var room_data: Array[Dictionary] = []   # World's sweep rows for those rooms ({idx, tag, containers: [ids]}), empty on a map without them
var room_order: Array[Vector3] = [] # rooms cleared so far, in the order they were cleared (smoke reads this)
var searched: Array[Vector3] = []   # containers opened and searched
var slot_stage: Dictionary = {}     # window/door slot spot -> 0 empty, 1 half planked, 2 fully planked
var done: bool = false
var dropped: Array[String] = []     # why a unit left the job (the smoke check prints this when a job ends early)
var _clock: float = 0.0
var _i: int = 0                     # which room
var _phase: StringName = &"stage"
var _t: float = 0.0
var _work: Array[Dictionary] = []   # the current room's jobs for its worker: {kind, pos}
var _worker: Node3D = null
var _spent: bool = false

func start(c: Node, m: Node, job_id: int, bname: String, k: StringName, us: Array[Node3D], room_list: Array[Vector3]) -> void:
	ctl = c; main = m; id = job_id; building = bname; kind = k; units = us; rooms = room_list
	if rooms.is_empty() or units.is_empty(): done = true; return
	var mid := Vector3.ZERO
	for u in units: mid += u.global_position
	mid /= units.size()
	var dir := rooms[0] - mid; dir.y = 0.0
	var stage_at := rooms[0] - (dir.normalized() if dir.length() > 0.1 else Vector3.BACK) * STAGE_BACK
	_go_all(stage_at, Cmd.FORMATIONS[1])                       # column: the stack at the door
	_phase = &"stage"; _t = 0.0

func _alive(u: Variant) -> bool: return u != null and is_instance_valid(u) and not (u.get("dead") as bool)

func _tag(c: Dictionary) -> Dictionary:
	c["job"] = id
	return c

# Everyone walks to a formation spread around `at`, with eyes open.
func _go_all(at: Vector3, formation: StringName) -> void:
	var nav: Node = main.get("level").get("nav")
	var face := at - units[0].global_position
	var spots := Cmd.formation(at, units.size(), face, 1.3, formation)
	var left: Array = units.duplicate()
	for s in spots:
		var best: Node3D = null; var bd := 1e18
		for u: Node3D in left:
			var d := u.global_position.distance_squared_to(s)
			if d < bd: bd = d; best = u
		left.erase(best)
		var spot: Vector3 = ctl.get("preview").call("_walkable", at, s, [] as Array[Dictionary]) if nav != null else s
		best.call("order", _tag(Cmd.attack_move(spot)))

func _each_idle() -> bool:
	for u in units: if _alive(u) and not (u.get("cmd") as Dictionary).is_empty(): return false
	return true

func _enemy_in_sight() -> bool:
	for u in units:
		if _alive(u) and u.get("tgt") != null and _alive(u.get("tgt")) and not (u.get("hold_fire") as bool): return true
	return false

# Called every frame; returns true when the job has ended.
func tick(dt: float) -> bool:
	if done: return true
	_clock += dt
	var alive: Array[Node3D] = []
	for u in units:
		if not _alive(u): dropped.append("%s dead at %.1f s" % [u.get("unit_name") if is_instance_valid(u) else "freed", _clock]); continue
		var c := u.get("cmd") as Dictionary
		if not c.is_empty() and c.get("job", -1) != id: dropped.append("%s ordered %s at %.1f s" % [u.get("unit_name"), c.get("type", "?"), _clock]); continue          # given another order: out of the job
		alive.append(u)
	units = alive
	if units.is_empty(): done = true; return true
	if _enemy_in_sight(): return false                                 # combat pauses the job; the units fight meanwhile
	_t += dt
	match _phase:
		&"stage":
			if _each_idle() or _t > ARRIVE * 2.0: _enter_room()
		&"enter":
			if _each_idle() or _t > ARRIVE * 2.0: _clear_room()
		&"clear":
			if _each_idle(): _after_clear()
		&"work":
			if not _alive(_worker) or (_worker.get("cmd") as Dictionary).is_empty(): _next_work()       # the guards hold; only the worker's queue matters
	return done

func _enter_room() -> void:
	_phase = &"enter"; _t = 0.0
	_go_all(rooms[_i], Cmd.FORMATIONS[3])                              # spread round the room, weapons up

func _clear_room() -> void:
	_phase = &"clear"; _t = 0.0
	var cs: Object = main.get("level").get("containers")
	for u in units:                                                    # "clear!": a pause, a door-style reach, in place
		if cs != null:                                             # a closed door in reach swings open; a barricaded one is broken
			var did: int = cs.call("nearest_door", u.global_position, 2.0)
			if did >= 0:
				var ds: String = cs.call("door_state", did)
				if ds == "closed": cs.call("open_door", did, u.global_position)
				elif ds == "locked": cs.call("break_door", did)
		u.call("order", _tag(Cmd.work("open_door")))

func _after_clear() -> void:
	room_order.append(rooms[_i])
	var st: Dictionary = ctl.get("building_state").get(building, {"cleared": false, "looted": false, "barricaded": false, "rooms": []})
	st.rooms = (st.rooms as Array) + [rooms[_i]]
	ctl.get("building_state")[building] = st
	if kind == &"clear": _finish_room(); return
	_worker = units[_i % units.size()]                                 # one unit works, the rest guard
	_work = _room_jobs(rooms[_i])
	_phase = &"work"; _t = 0.0
	for u in units:
		if u != _worker: u.call("order", _tag(Cmd.hold()))
	_next_work()

# Containers are World's real furniture when the room has sweep data (stand spot on the navmesh, the container's id); window and door
# slots are still placeholder spots round the room centre (the Map Editor owns the slot data).
func _room_jobs(room: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nav: Node = main.get("level").get("nav")
	var real := _i < room_data.size() and main.get("level").get("containers") != null
	if real and kind != &"clear":
		var cs: Object = main.get("level").get("containers")
		for cid: int in (room_data[_i].containers as Array):
			if cs.call("state_of", cid) != "closed": continue
			out.append({"kind": "container", "pos": (cs.call("stand_of", cid) as Dictionary).spot, "id": cid})
	for k in 0 if real else 2:
		var a := TAU * (k * 0.5 + 0.13 * _i)
		var spot := room + Vector3(cos(a), 0, sin(a)) * 1.6
		if nav != null: spot = nav.call("snap", spot)
		if kind != &"clear": out.append({"kind": "container", "pos": spot})
	if kind == &"barricade" or kind == &"outpost":
		for k in 2:
			var a2 := TAU * (k * 0.5 + 0.25 + 0.13 * _i)
			var slot := room + Vector3(cos(a2), 0, sin(a2)) * 2.0
			if nav != null: slot = nav.call("snap", slot)
			out.append({"kind": "slot", "pos": slot, "stage": 0})
	return out

func _next_work() -> void:
	if _work.is_empty(): _finish_room(); return
	var w: Dictionary = _work[0]
	if not _alive(_worker): _finish_room(); return
	_t = 0.0
	if w.kind == "container":
		# walk there, open, rummage, close
		_worker.call("order", _tag(Cmd.attack_move(w.pos as Vector3)))
		_worker.call("order", _tag(_q(Cmd.work("open_door"))))
		_worker.call("order", _tag(_q(Cmd.work(["loot_low", "loot_mid", "loot_high"][searched.size() % 3]))))
		_worker.call("order", _tag(_q(Cmd.work("open_door"))))
		_work.pop_front()
		searched.append(w.pos as Vector3)
		ctl.call("container_searched", _worker, w.pos as Vector3, building, w.get("id", -1) as int)
	else:
		var stage: int = slot_stage.get(w.pos, 0)
		if stage == 0: _worker.call("order", _tag(Cmd.attack_move(w.pos as Vector3)))
		_worker.call("order", _tag(_q(Cmd.work("hammer"))))
		stage += 1
		slot_stage[w.pos] = stage
		ctl.call("slot_planked", w.pos as Vector3, stage)
		if stage >= 2: _work.pop_front()

func _q(c: Dictionary) -> Dictionary:
	c["queued"] = true
	return c

func _finish_room() -> void:
	var sw: Object = main.get("level").get("sweep")
	if sw != null and _i < room_data.size(): sw.call("set_cleared", building, room_data[_i].idx as int, true)
	_i += 1
	if _i >= rooms.size():
		var st: Dictionary = ctl.get("building_state").get(building, {"cleared": false, "looted": false, "barricaded": false, "rooms": []})
		st.cleared = true
		if kind != &"clear": st.looted = true
		if kind == &"barricade" or kind == &"outpost": st.barricaded = true
		ctl.get("building_state")[building] = st
		if kind == &"outpost": ctl.call("establish_outpost", building, rooms[0])
		for u in units: u.call("order", Cmd.stop())
		done = true; return
	_enter_room()
