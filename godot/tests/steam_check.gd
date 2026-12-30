extends SceneTree
# Store build check, run against the pack exported with the "Steam" preset (see .github/workflows/godot-windows.yml):
#   godot --headless --main-pack game.pck -s res://tests/steam_check.gd      -> "STEAM OK" or "STEAM FAIL: ..."
# The preset's custom feature "steam" must be on and the developer-only items must be hidden.
func _initialize() -> void:
	var fails: Array[String] = []
	if not OS.has_feature("steam"): fails.append("the pack does not carry the custom feature 'steam'")
	var mu = load("res://ui/menu.gd").new(); root.add_child(mu)
	var pm = load("res://ui/pause.gd").new(); root.add_child(pm)
	for i in 4: await process_frame
	if mu._dev == null or mu._dev.visible: fails.append("the Developer menu entry is visible")
	var tabs = pm.tabs as TabContainer
	var found := false
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Debug":
			found = true
			if not tabs.is_tab_hidden(i): fails.append("the Debug settings tab is visible")
	if not found: fails.append("no Debug tab to check")
	print("STEAM OK" if fails.is_empty() else "STEAM FAIL: " + "; ".join(PackedStringArray(fails)))
	quit(0 if fails.is_empty() else 1)
