extends RefCounted
# Objectives / quest tracker data (stub for the backlog Q-items). Pure data, saved with the game; the HUD draws it.
# An objective: {"id": String, "title": String, "desc": String, "done": bool, "goal": int (0 = no counter), "have": int}.
# Other threads: main.hud_ui.objectives.add("scav", "Find a weapon", "Search the houses", 3); .progress("scav", 1); .complete("scav").
signal changed
var list: Array[Dictionary] = []

func add(id: String, title: String, desc: String = "", goal: int = 0) -> void:
	for o in list:
		if o["id"] == id: return
	list.append({"id": id, "title": title, "desc": desc, "done": false, "goal": goal, "have": 0}); changed.emit()

func progress(id: String, n: int = 1) -> void:
	for o in list:
		if o["id"] == id and not (o["done"] as bool):
			o["have"] = (o["have"] as int) + n
			if (o["goal"] as int) > 0 and (o["have"] as int) >= (o["goal"] as int): o["done"] = true
			changed.emit(); return

func complete(id: String) -> void:
	for o in list:
		if o["id"] == id and not (o["done"] as bool): o["done"] = true; changed.emit(); return

func active() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o in list:
		if not (o["done"] as bool): out.append(o)
	return out

func to_data() -> Array: return list.duplicate(true)

func from_data(a: Array) -> void:
	list.clear()
	for o: Variant in a:
		if typeof(o) == TYPE_DICTIONARY: list.append({"id": str(o.get("id", "")), "title": str(o.get("title", "")), "desc": str(o.get("desc", "")), "done": bool(o.get("done", false)), "goal": int(o.get("goal", 0)), "have": int(o.get("have", 0))})
	changed.emit()
