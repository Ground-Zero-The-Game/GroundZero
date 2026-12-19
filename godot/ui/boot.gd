extends Node
# First scene of the game (project main scene). Mounts a downloaded patch if there is one, then starts the game.
# Nothing here may touch patched files before Patch.boot() has run, so it only preloads ui/patch.gd (stable).
const Patch := preload("res://ui/patch.gd")

func _ready() -> void:
	var base := "dev"
	if FileAccess.file_exists("res://version.txt"): base = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	var ver := Patch.boot(base)
	if ver != "": print("GZ patch mounted: ", ver, " over ", base)
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")
