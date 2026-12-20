extends RefCounted
# Hit and death reactions as data: which clip plays for a hit by body part, side and weight, and which death clip follows a killing shot.
# Used by the player and the squad now; zombies can switch to the same tables (enemies/zombie.gd `_react` and `die` hold the same rules in code).
# kind: "head" | "torso" | "arm_l" | "arm_r" | "leg_l" | "leg_r" (what a hit zone is called in enemies/zombie.gd).
# side: where the shot came from, as the clips name it: F front, B behind, L left, R right.
const HIT := {
	# part: [light clip, heavy clip] — {S} is replaced by the side letter, {Z} by L or R for limbs
	"head":  ["Hit_Head_{S}_React", "Hit_{S}_Stagger"],
	"torso": ["Hit_{S}_React", "Hit_{S}_Stagger"],
	"arm":   ["Hit_Shoulder_{Z}_React", "Hit_{Z}_Stagger"],
	"leg":   ["Hit_{S}_React", "Hit_{S}_Stagger"],
}
static var HEAVY_DAMAGE := 12.0       # a hit this big staggers, a smaller one flinches
static var SPEED := 1.4               # hit clips play fast: a flinch, not a performance
# Death clips by where the killing shot came from. Weights pick between variants; "Rifle_Death" is the player's own (Mixamo).
const DEATH := {
	"F": [["Death_B_01", 3.0], ["Death_Stomach_F", 2.0], ["Death_Spine_B", 1.0]],       # shot from the front: falls backwards
	"B": [["Death_F_01", 4.0], ["Death_Spine_B", 1.0]],
	"L": [["Death_R_01", 1.0]],
	"R": [["Death_L_01", 1.0]],
}
const DEATH_HEAD := {"F": "Death_Head_F", "L": "Death_Head_L", "R": "Death_Head_R"}       # a head shot has its own falls (none from behind: the normal one)

# The side letter of a shot travelling along `dir` (world space) at a body whose facing basis is `basis` (-Z forward).
static func side_of(basis: Basis, dir: Vector3) -> String:
	dir.y = 0.0
	if dir.length() < 0.01: return "F"
	dir = dir.normalized()
	var f := (-basis.z).dot(dir); var r := basis.x.dot(dir)
	if absf(f) >= absf(r): return "B" if f > 0.0 else "F"      # travelling along our facing: it hit us from behind
	return "L" if r > 0.0 else "R"

static func hit_clip(zone: String, side: String, damage: float) -> String:
	var kind := zone.get_slice("_", 0)
	var row: Array = HIT.get(kind, HIT["torso"])
	var s: String = row[1 if damage >= HEAVY_DAMAGE else 0]
	var z := zone.get_slice("_", 1).to_upper() if zone.contains("_") else side
	if z != "L" and z != "R": z = "R"
	return s.replace("{S}", side).replace("{Z}", z)

# `roll` is a random number 0..1 (passed in so tests are deterministic).
static func death_clip(side: String, zone: String, roll: float) -> String:
	if zone.begins_with("head") and DEATH_HEAD.has(side): return DEATH_HEAD[side]
	var list: Array = DEATH.get(side, DEATH["F"])
	var total := 0.0
	for e: Array in list: total += e[1] as float
	var at := roll * total
	for e: Array in list:
		at -= e[1] as float
		if at <= 0.0: return e[0] as String
	return (list[0] as Array)[0] as String
