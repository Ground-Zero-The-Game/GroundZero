extends RefCounted
# Which clip plays in which situation, as data. The player reads this; to change a look, change a row here.
# loop rows: "clip" plays (speed scaled by ground speed / "ref" m/s when "ref" is set).
# one-shot rows: "clip" plays once from "from" seconds for at most "max_s" seconds, at "speed", then locomotion resumes.
const T := {
	"idle":      {"clips": ["Rifle_Idle", "Rifle_Idle_1"], "loops": [3, 1]},        # variants alternate: 3 loops of the first, 1 of the second
	"crouch_idle": {"clip": "Idle_Crouching"},
	"fidget":    {"clip": "Rifle_Rubbing_Eyes", "after_s": 10.0, "after_s_hurt": 4.0, "hurt_below": 0.35, "speed": 1.0, "max_s": 1.8, "from": 0.0},
	"walk":      {"clip": "Walk_With_Rifle", "ref": 2.14},
	"run":       {"clip": "Rifle_Run", "ref": 3.64},
	"crouch_walk": {"clip": "Rifle_Crouch_Walk", "ref": 0.51, "max_scale": 2.0},
	"aim_walk":  {"clip": "Shoot_Rifle", "ref": 1.76},
	"start_run": {"clip": "Rifle_Start_Run", "speed": 1.0, "max_s": 0.9, "from": 0.0},
	"hit":       {"clip": "Rifle_Shielding_Face", "speed": 2.0, "max_s": 1.2, "from": 0.0},
	"holster":   {"clip": "Put_Back_Rifle", "speed": 3.0, "max_s": 0.25, "from": 0.0},     # first half of a weapon switch
	"draw":      {"clip": "Grab_Rifle_From_Back", "speed": 3.0, "max_s": 0.25, "from": 2.0},  # second half of a weapon switch
	"death":     {"clip": "Rifle_Death"},
}

# Clips whose authored arm pose wins: while one plays, arm_ik.gd does not pull the hands onto the gun (the gun follows the clip's right hand instead).
# "in"/"out": seconds to blend from the code pose to the clip's hands and back. Authored in Blender (see synty/blender-pack/README.md).
const KEEP_HANDS := {
	"Rifle_Aim":    {"in": 0.12, "out": 0.15},
	"Rifle_Reload": {"in": 0.15, "out": 0.20},
}
# Authored clips the game uses in place of the code versions when they exist in polygon_anims.res (falls back to code when absent):
#   Rifle_Aim (standing, aiming, third person)   Rifle_Reload (while the weapon reloads, third person)   Rifle_Recoil (added on top after each shot)
const AIM_CLIP := "Rifle_Aim"
const RELOAD_CLIP := "Rifle_Reload"
const RECOIL_CLIP := "Rifle_Recoil"

