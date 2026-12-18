extends RefCounted
# Slot + weight limited item store (player, crates, containers, later colonists). Pure data, no UI.
# slots: Array of {"id": String, "n": int}. equipment: slot name -> item id. `changed` fires after any change.
const Items := preload("res://ui/items.gd")
signal changed
var slots: Array[Dictionary] = []
var max_slots: int = 12
var max_weight: float = 30.0           # kg; 0 = unlimited (crates)
var equipment: Dictionary = {}

func weight() -> float:
	var w := 0.0
	for s in slots: w += (Items.def(s["id"] as String)["weight"] as float) * (s["n"] as int)
	for k: String in equipment: w += Items.def(equipment[k] as String)["weight"] as float
	return w

func count(id: String) -> int:
	var c := 0
	for s in slots:
		if s["id"] == id: c += s["n"] as int
	return c

# Adds up to n; returns how many did NOT fit (slots, stack size or weight).
func add(id: String, n: int = 1) -> int:
	var d := Items.def(id); var stack := d["stack"] as int; var left := n
	while left > 0:
		if max_weight > 0.0 and weight() + (d["weight"] as float) > max_weight + 0.001: break
		var slot: Dictionary = {}
		for s in slots:
			if s["id"] == id and (s["n"] as int) < stack: slot = s; break
		if slot.is_empty():
			if slots.size() >= max_slots: break
			slot = {"id": id, "n": 0}; slots.append(slot)
		slot["n"] = (slot["n"] as int) + 1; left -= 1
	if left != n: changed.emit()
	return left

# Removes up to n from slot index i; returns how many were removed.
func remove_at(i: int, n: int = 1) -> int:
	if i < 0 or i >= slots.size(): return 0
	var got := mini(n, slots[i]["n"] as int)
	slots[i]["n"] = (slots[i]["n"] as int) - got
	if (slots[i]["n"] as int) <= 0: slots.remove_at(i)
	changed.emit(); return got

# Moves slot i (all or n) into `to`; returns how many moved.
func move_to(i: int, to: RefCounted, n: int = 1 << 30) -> int:
	if i < 0 or i >= slots.size(): return 0
	var id := slots[i]["id"] as String; var want := mini(n, slots[i]["n"] as int)
	var left := to.call("add", id, want) as int
	var moved := want - left
	if moved > 0: remove_at(i, moved)
	return moved

func equip(i: int) -> bool:
	if i < 0 or i >= slots.size(): return false
	var id := slots[i]["id"] as String; var slot := Items.def(id)["equip"] as String
	if slot == "": return false
	var old := equipment.get(slot, "") as String
	remove_at(i, 1); equipment[slot] = id
	if old != "": add(old, 1)
	changed.emit(); return true

func unequip(slot: String) -> bool:
	if not equipment.has(slot): return false
	var id := equipment[slot] as String
	if add(id, 1) > 0: return false          # no room
	equipment.erase(slot); changed.emit(); return true
