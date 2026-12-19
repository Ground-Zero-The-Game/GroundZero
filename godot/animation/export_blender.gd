extends SceneTree
# Builds the Blender pack: the player's body + skeleton, every gun in weapons/loadout.tres as a separate model attached to the right
# hand at the in-game grip, empties for the support hand / muzzle / magazine, and all baked clips as animations.
#   godot --headless --path godot -s res://animation/export_blender.gd   (writes ../synty/blender-pack/ground_zero_player.glb)
const Art := preload("res://core/art.gd")
const ArmIK := preload("res://animation/arm_ik.gd")
const Weapon := preload("res://weapons/weapon.gd")
const OUT := "res://../synty/blender-pack/ground_zero_player.glb"
const BODY := "chr.mil.soldier_male_01"

func _init() -> void:
	var root3 := Node3D.new(); root3.name = "GroundZeroPlayer"
	var body: Node3D = Art.visual(BODY); body.name = "Body"
	root.add_child(root3); root3.add_child(body)
	var sk := body.find_child("Skeleton3D", true, false) as Skeleton3D
	# the prefab's own (empty) animation player goes; ours carries every baked clip, with the in-game bone names
	for n in body.find_children("*", "AnimationPlayer", true, false): n.get_parent().remove_child(n); n.queue_free()
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; body.add_child(ap)
	ap.add_animation_library("", load(Art.ANIMS) as AnimationLibrary)
	# the hand-to-gun relation the arm IK uses (arm_ik.gd): hand basis = grip basis * ref_hand
	var ik := ArmIK.new(); sk.add_child(ik)
	await process_frame
	var ref_r: Basis = ik._ref_hand["R"]
	sk.remove_child(ik); ik.queue_free()
	var lo = load("res://weapons/loadout.tres")
	var wpn := Weapon.new(); root.add_child(wpn)       # the real weapon node: its markers (grip, support, muzzle) are the in-game ones
	var info: Array = []
	for g in lo.guns:
		var gname := String(g.display_name).replace(" ", "_")
		var att := BoneAttachment3D.new(); att.name = "HandR_" + gname; att.bone_name = "Hand_R"; sk.add_child(att)
		var gun := Node3D.new(); gun.name = "Gun_" + gname; att.add_child(att.owner if false else gun)
		wpn.setup(g)
		var hand_in_gun := Transform3D(wpn.grip.transform.basis * ref_r, g.grip)       # the hand sits at the grip marker, turned by ref_hand (checked equal to the game, 0 cm / 0 deg)
		gun.transform = hand_in_gun.affine_inverse()
		var vis: Node3D = Art.visual(g.art_key); vis.name = "Model"; vis.rotation.y = PI; gun.add_child(vis)
		for part in g.hide_parts:
			for n in vis.find_children("*" + part + "*", "Node3D", true, false): n.get_parent().remove_child(n); n.queue_free()
		for pair in [["Support", wpn.support.transform], ["Muzzle", wpn.muzzle.transform], ["Grip", wpn.grip.transform], ["Magazine", Transform3D(wpn.support.transform.basis, g.magazine)]]:
			var e := Node3D.new(); e.name = "%s_%s" % [pair[0], gname]; e.transform = pair[1]; gun.add_child(e)
		info.append(gname)
	# hidden nodes would need the KHR_node_visibility extension, which older Blender versions refuse: drop them instead
	for n in root3.find_children("*", "Node3D", true, false):
		if not (n as Node3D).visible and n.get_parent() != null: n.get_parent().remove_child(n); n.queue_free()
	for n in root3.find_children("*", "Node", true, false): n.owner = root3
	wpn.queue_free()
	var abs_out := ProjectSettings.globalize_path(OUT).simplify_path() if false else (OS.get_environment("PACK_OUT") if OS.get_environment("PACK_OUT") != "" else "/tmp/ground_zero_player.glb")
	var doc := GLTFDocument.new(); var state := GLTFState.new()
	var err := doc.append_from_scene(root3, state)
	if err == OK: err = doc.write_to_filesystem(state, abs_out)
	print("EXPORT ", err, " ", abs_out, " guns ", info, " clips ", (load(Art.ANIMS) as AnimationLibrary).get_animation_list().size())
	quit()
