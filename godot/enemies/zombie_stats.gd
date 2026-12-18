extends "res://core/character_stats.gd"
# Zombie numbers on top of the shared character stats: where it can be hit and how much each place hurts.
# zone_mult: zone -> damage multiplier ("arm" and "leg" cover both sides).
@export var zone_mult: Dictionary = {"head": 4.0, "torso": 1.0, "arm": 0.5, "leg": 0.6}
# zone_parts: one capsule per row, [zone, bone, tip bone ("" = use reach), radius, reach].
# The capsule runs from the bone to the tip bone (or bone + reach, in the model's rest space) and follows the bone.
@export var zone_parts: Array = []
# Reactions. stagger: zone kind -> seconds the zombie stops after a hit there. knockback: shove in m/s per point of damage.
@export var stagger: Dictionary = {"head": 0.6, "torso": 0.45, "arm": 0.25, "leg": 0.5}
@export var knockback: float = 2.5
@export var arm_break: float = 1.0      # damage to one arm before it hangs and stops reaching
@export var leg_break: float = 1.2      # damage to one leg before the zombie drops and crawls
@export var limp_slow: float = 0.5      # share of speed lost as a leg nears leg_break
@export var crawl_speed: float = 0.45
@export var crawl_reach: float = 1.2    # a crawler lies ahead of its feet: added to attack_range
# Dismemberment. sever: zone kind -> damage to that limb before it comes off. sever_bone: where it is cut
# (the bone and everything below it goes; "_L"/"_R" is added for arms and legs).
@export var sever: Dictionary = {"arm": 1.5, "leg": 1.8}
@export var sever_bone: Dictionary = {"arm": "Elbow", "leg": "LowerLeg", "head": "Head"}
@export var head_pop: float = 0.6       # chance a killing headshot takes the head off
# Gore. gore: 0 = none, 1 = normal amount of blood per point of damage. Pool sizes are radii in metres.
@export var gore: float = 1.0
@export var pool_hit: float = 0.14      # per point of damage, under a zombie that was hit hard
@export var pool_sever: float = 0.3
@export var pool_death: float = 0.65
