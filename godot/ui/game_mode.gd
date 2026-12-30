extends RefCounted
# Shared game-mode flags (backlog C1). Any thread: `const GameMode := preload("res://ui/game_mode.gd")` then `if GameMode.creative: ...`.
#   GameMode.creative        true after "Creative mode" was started from the main menu: UNLIMITED AMMO (weapon.gd skips the decrement),
#                            every gun in the inventory, extra squads. Saved with the game.
#   GameMode.extra_squads    how many extra squads of 4 the start screen asked for.
# RTS: define `spawn_extra_squads(n: int)` on rts.gd to spawn the teams your way; apply() calls it when it exists, else a basic fallback below.
const Items := preload("res://ui/items.gd")
static var creative: bool = false
static var extra_squads: int = 0
static var survival: bool = false      # true after "Survival" from the menu: you start ALONE (rts_ctl.start_alone), recruiting is earned (rts/recruit.gd)

# True in the store (Steam) build: the export preset sets the custom feature "steam" (GZ_STEAM=1 to try it). Hides developer-only items.
static func store_build() -> bool:
	return OS.has_feature("steam") or OS.get_environment("GZ_STEAM") == "1"

static func reset() -> void:
	creative = false; extra_squads = 0; survival = false

static func apply_survival(main: Node) -> void:
	var rts: Node = main.get("rts_ctl")
	if rts != null and rts.has_method("start_alone"): rts.call("start_alone")

# Starts creative mode in the running game: all guns + ammo into the inventory, then the teams.
static func apply(main: Node) -> void:
	var inv: RefCounted = main.get("player_inv")
	inv.set("base_weight", 0.0); inv.set("base_slots", 40); inv.call("refresh_caps")                        # carry everything
	for id: String in Items.TABLE:
		if (Items.def(id)["cat"] as String) in ["weapon", "ammo"] and (inv.call("count", id) as int) == 0: inv.call("add", id, 1 if (Items.def(id)["cat"] as String) == "weapon" else 5)
	var rts: Node = main.get("rts_ctl")
	if extra_squads > 0 and rts != null:
		if rts.has_method("spawn_extra_squads"): rts.call("spawn_extra_squads", extra_squads)
		else: _fallback_squads(main, rts, extra_squads)
	(main.get("hud_ui") as Node).call("toast", "Creative mode: unlimited ammo, all guns, %d extra squad%s" % [extra_squads, "" if extra_squads == 1 else "s"], 5.0)

static func _fallback_squads(main: Node, rts: Node, n: int) -> void:
	var Unit := load("res://rts/unit.gd") as GDScript
	var consts := (rts.get_script() as GDScript).get_script_constant_map()
	var names: Array = consts.get("NAMES", ["A", "B", "C", "D"]); var keys: Array = consts.get("KEYS", ["chr.squad.0", "chr.squad.1", "chr.squad.2", "chr.squad.3"])
	var around := (main.get("player") as Node3D).global_position
	var gun := load("res://weapons/rifle.tres") as Resource
	var spots: Array[Vector3] = main.get("level").call("spawn_spots", around, 4 * n, 6.0, 16.0, 0.6, 1.6)
	for i in 4 * n:
		var u := Unit.new() as Node3D; main.add_child(u)
		u.global_position = spots[i] if i < spots.size() else around + Vector3(3.0 + i * 1.2, 0.0, 3.0)
		u.call("setup_unit", main, keys[i % 4], "%s %d" % [names[i % 4], i / 4 + 2], gun, 80.0)
		(rts.get("units") as Array).append(u); (main.get("squad") as Array).append(u)
		u.tree_exiting.connect(func() -> void: (rts.get("units") as Array).erase(u))
