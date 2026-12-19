extends RefCounted
# Undo / redo. Every edit is a command on the map, so tools stay small and tests can drive them.
# Commands: ["add", obj], ["remove", obj], ["set", id, field, old, new]. A group is ["group", [cmds]] (one undo step).
var map: RefCounted
var undo_stack: Array = []
var redo_stack: Array = []

func _init(m: RefCounted) -> void: map = m

func add(obj: Dictionary) -> int:
	var id: int = map.call("add", obj)
	_push(["add", map.call("get_obj", id).duplicate(true)]); return id
func remove(id: int) -> void:
	var o: Dictionary = map.call("remove", id)
	if not o.is_empty(): _push(["remove", o])
func set_field(id: int, field: String, value: Variant) -> void:
	var old: Variant = map.call("set_field", id, field, value)
	_push(["set", id, field, old, value])
func group(cmds: Array) -> void: _push(["group", cmds])

func _push(c: Array) -> void: undo_stack.append(c); redo_stack.clear()

func _apply(c: Array, back: bool) -> void:
	match c[0]:
		"add":
			if back: map.call("remove", int((c[1] as Dictionary)["id"]))
			else: map.call("add", c[1])
		"remove":
			if back: map.call("add", c[1])
			else: map.call("remove", int((c[1] as Dictionary)["id"]))
		"set": map.call("set_field", c[1], c[2], c[3] if back else c[4])
		"group":
			var l: Array = c[1]
			if back: l = l.duplicate(); l.reverse()
			for s: Array in l: _apply(s, back)

func undo() -> bool:
	if undo_stack.is_empty(): return false
	var c: Array = undo_stack.pop_back(); _apply(c, true); redo_stack.append(c); return true
func redo() -> bool:
	if redo_stack.is_empty(): return false
	var c: Array = redo_stack.pop_back(); _apply(c, false); undo_stack.append(c); return true
