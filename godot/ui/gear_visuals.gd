extends RefCounted
# Worn gear on the 3D character (gear screen figure and the live player). Data + one apply function.
# Synty characters share one skeleton and the prefab carries every body mesh (only one visible): an OUTFIT is "show a different body",
# which brings that body's own trousers and boots. Attachments (helmets, packs, armour plates) are static meshes modelled in character axes
# around the bone's origin: put under a BoneAttachment3D on the named bone, rotated back by the bone's rest rotation. Items name what they look like here; items missing from VISUALS show nothing.
# Pants and boots have no separate meshes in the packs (docs/missing-assets.md): they are stored but only the outfit body shows legs.
const AP := "res://Assets/Synty/PolygonApocalypse/Prefabs/Characters/Attachments/SM_Chr_Attach_"
const DEFAULT_BODY := "SM_Chr_Soldier_Male_01"
const VISUALS := {
	# head
	"helmet": {"attach": [["Head", "Soldier_Male_Helmet_01"]]},
	"riot_helmet": {"attach": [["Head", "RiotCop_Male_Helmet_01"]]},
	"gasmask": {"attach": [["Head", "GasMask_01"]]},
	# armour: shoulder plates for now (no vest mesh in the packs)
	"vest": {"attach": [["Shoulder_L", "Armour_Shoulder_Metal_L_01", {"in": 0.10, "down": 0.08, "scale": 0.7}], ["Shoulder_R", "Armour_Shoulder_Metal_R_01", {"in": 0.10, "down": 0.08, "scale": 0.7}]],
		"boxes": [["Spine_03", Vector3(0.34, 0.30, 0.20), Vector3(0, 0.0, 0.06), Color(0.2, 0.24, 0.16)]]},      # placeholder chest panel until a vest mesh arrives (docs/missing-assets.md)
	"riot_armour": {"attach": [["Shoulder_L", "Armour_Shoulder_Metal_L_02"], ["Shoulder_R", "Armour_Shoulder_Metal_R_02"], ["UpperLeg_L", "Armour_Thigh_Metal_L_01"], ["UpperLeg_R", "Armour_Thigh_Metal_R_01"]]},
	# pack
	"backpack": {"attach": [["Spine_03", "Backpack_01"]]},
	"big_backpack": {"attach": [["Spine_03", "Backpack_Large_01"]]},
	# outfits: show another body
	"jacket": {"body": "SM_Chr_Hunter_Male_01"},
	"sheriff_outfit": {"body": "SM_Chr_Sheriff_Male_01"},
	"wanderer_coat": {"body": "SM_Chr_Wanderer_Male_01"},
	"biker_outfit": {"body": "SM_Chr_Biker_Male_01"},
}
const TAG := "gear_attach"
const HEAD_BONES := ["Head"]

static func _skeleton(figure: Node) -> Skeleton3D:
	return figure.find_child("Skeleton3D", true, false) as Skeleton3D

# Shows `equipment` (slot -> item id) on `figure` (the character visual: a node containing a Skeleton3D). Cheap enough to call on any equip change.
static func apply(figure: Node, equipment: Dictionary) -> void:
	var sk := _skeleton(figure)
	if sk == null: return
	for c in sk.get_children():
		if c.has_meta(TAG): sk.remove_child(c); c.queue_free()
	var body := DEFAULT_BODY
	for slot: String in equipment:
		var v: Dictionary = VISUALS.get(equipment[slot] as String, {})
		if v.has("body"): body = v["body"] as String
	for c in sk.get_children():                                    # exactly one body mesh visible
		if c is MeshInstance3D and (c.name as String).begins_with("SM_Chr_"): (c as MeshInstance3D).visible = (c.name == body)
	for slot: String in equipment:
		var v: Dictionary = VISUALS.get(equipment[slot] as String, {})
		for pair: Array in (v.get("attach", []) as Array):
			var bone := sk.find_bone(pair[0] as String)
			var path := AP + (pair[1] as String) + ".tscn"
			if bone < 0 or not ResourceLoader.exists(path): continue
			var ba := BoneAttachment3D.new(); ba.bone_name = pair[0] as String; ba.set_meta(TAG, true)
			ba.set_meta("head", (pair[0] as String) in HEAD_BONES)
			sk.add_child(ba)
			var holder := Node3D.new()                              # attachment meshes are modelled in character axes: undo the bone's own rest rotation (spine bones point sideways)
			holder.transform = Transform3D(sk.get_bone_global_rest(bone).basis.inverse(), Vector3.ZERO)
			var inst := (load(path) as PackedScene).instantiate() as Node3D
			if pair.size() > 2:                                     # optional fit: "in" toward the body centre, "down", "scale" (metres, skeleton axes)
				var fit: Dictionary = pair[2]
				var side := signf(sk.get_bone_global_rest(bone).origin.x)
				inst.position = Vector3(-side * float(fit.get("in", 0.0)), -float(fit.get("down", 0.0)), 0.0)
				inst.scale = Vector3.ONE * float(fit.get("scale", 1.0))
			ba.add_child(holder); holder.add_child(inst)
		for bx: Array in (v.get("boxes", []) as Array):
			var bb := sk.find_bone(bx[0] as String)
			if bb < 0: continue
			var ba2 := BoneAttachment3D.new(); ba2.bone_name = bx[0] as String; ba2.set_meta(TAG, true); ba2.set_meta("head", false)
			sk.add_child(ba2)
			var h2 := Node3D.new(); h2.transform = Transform3D(sk.get_bone_global_rest(bb).basis.inverse(), Vector3.ZERO); ba2.add_child(h2)
			var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx[1] as Vector3; mi.mesh = bm; mi.position = bx[2] as Vector3
			var mat := StandardMaterial3D.new(); mat.albedo_color = bx[3] as Color; mat.roughness = 1.0; mi.material_override = mat
			h2.add_child(mi)

# First person: the camera sits in the head, so head gear is hidden then.
static func set_first_person(figure: Node, fp: bool) -> void:
	var sk := _skeleton(figure)
	if sk == null: return
	for c in sk.get_children():
		if c.has_meta(TAG) and c.get_meta("head", false): (c as Node3D).visible = not fp
