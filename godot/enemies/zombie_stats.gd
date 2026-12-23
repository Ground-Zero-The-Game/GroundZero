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
@export var knockdown: float = 2.2      # damage within a moment (a shotgun blast) that throws it on its back
@export var knock_time: float = 1.6     # seconds it lies there before getting up
@export var heavy_hit: float = 1.0      # damage in one hit that staggers (longer clip, longer stop) instead of a flinch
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
# Behaviour. Distances in metres, times in seconds.
@export var sight_range: float = 28.0
@export var sight_fov: float = 130.0     # degrees, the cone in front it can see in
@export var feel_range: float = 3.5      # this close it notices you whichever way it faces
@export var alert_radius: float = 9.0    # a zombie that spots prey stirs up the others this close
@export var search_look: float = 2.5     # gets to the last known spot, looks around this long, then gives up
@export var search_travel: float = 25.0  # but never walks to a spot for longer than this
@export var noise_memory: float = 4.0    # a louder noise heard in this many seconds beats a quieter new one
@export var wander_radius: float = 6.0
@export var wander_pause: Vector2 = Vector2(2.0, 7.0)    # stands this long (min, max) between strolls
@export var wander_pace: float = 0.55    # share of its speed when just strolling
@export var max_attackers: int = 3          # at most this many zombies attack one target at once (the rest queue just outside reach)
@export var climb_after: float = 0.5        # seconds stuck against a barrier before a hunter tries to hop or climb it
@export var vault_max: float = 1.2          # barriers up to this high (m) it hops over; up to climb_max it climbs; taller stops it
@export var climb_max: float = 2.3
@export var pile_min: int = 4             # this many zombies stuck at a barrier too tall for one start a pile
@export var pile_steps: int = 2           # the first this-many (lowest id) of them stand as steps
@export var pile_step: float = 0.9        # each step adds this much (m) to what the others can climb
@export var pile_hold: float = 6.0        # seconds a step holds
# Infection (docs/design-zombie-looks.md section 4): a zombie hit on a person (not the player yet: immune until the user decides) infects them with infect_chance.
# After a random infection_min_s..infection_max_s they turn (dead or alive) and rise as a zombie in their own outfit, with the zombify layer on.
@export var infect_chance: float = 1.0
@export var infection_min_s: float = 120.0
@export var infection_max_s: float = 300.0
# Dead people rise (design section 3): chance by cause of death, and the delay before the body gets up (random between the two numbers).
# Causes: bite (a zombie killed them) always, shot some, melee some; a head shot, fire or an explosion never. A bitten body follows the infection timer instead.
@export var rise_chance: Dictionary = {"bite": 1.0, "shot": 0.35, "melee": 0.5, "head": 0.0, "fire": 0.0, "explosion": 0.0}
@export var rise_delay_range: Vector2 = Vector2(20.0, 90.0)
@export var rise_delay: float = 2.5             # seconds a victim lies collapsed before the zombie gets up
# Zombify layer: a tint over any outfit (index = level: 0 fresh, 1 rotted, 2 burnt) and a blood tint; per-zombie amounts are rolled between the two numbers.
@export var zombify_tints: Array[Color] = [Color(0.72, 0.78, 0.68, 0.3), Color(0.5, 0.46, 0.2, 0.6), Color(0.07, 0.06, 0.05, 0.85)]
@export var zombify_blood: Color = Color(0.55, 0.02, 0.02, 0.85)
@export var zombify_default: float = 0.0        # chance a spawned crowd zombie gets the layer too (0 = only converted people, until the look is approved)
# (zombie max_hp is 3, so the numbers are small)
# Blasts (Atmosphere.blaster.blasted): per kind, zombies within the blast radius take `dmg` (full at the centre, none at the edge), are shoved `knock` m/s away (5 or more knocks
# them down), and with `burn` set alight for burn_secs: they run about in a panic (panic_pace x speed), take burn_dps a second and go dark (burnt zombify level).
@export var blast_kinds: Dictionary = {"napalm": {"dmg": 0.5, "knock": 2.5, "burn": true}, "explosion": {"dmg": 6.0, "knock": 9.0, "burn": false}}
@export var burn_secs: float = 7.0
@export var burn_dps: float = 0.6      # max_hp is 3: a burning zombie lasts about 5 s
@export var panic_pace: float = 1.5
@export var big_hit_clips: bool = true       # heavy torso hits use the Actions zombie_hit_* clips (QA OK, docs/shots/review/zombie-hit-reactions.png); the stagger is the clip length / 1.4
@export var surge_speed: float = 3.0         # m/s a zombie runs while its horde is surging at the player (runner_speed is 3.6)
@export var keep_off: float = 1.0            # a zombie never stands closer (centre to centre, m) to its prey
@export var hit_stagger_max: float = 0.9     # a big hit reaction never holds a zombie out of moving and attacking longer than this (s)
@export var hit_pose_share: float = 0.3      # share of the zombie hunch kept while a big hit reaction plays
# The signal map (enemies/signal_grid.gd): when a zombie picks a stroll, with chance signal_pull it heads toward the loudest recent noise within signal_reach.
@export var signal_pull: float = 0.35
@export var signal_reach: float = 150.0
@export var signal_min: float = 20.0         # a cell quieter than this is ignored (a door is 10, a gunshot 60+)
@export var signal_halflife: float = 60.0
@export var attack_windup: float = 0.45  # arms go back this long before the hit lands (time to step away)
@export var runner_chance: float = 0.08
@export var runner_speed: float = 3.6         # Run_F's planted-foot speed is 2.6 m/s: 3.6 plays it at 1.4x (4.4 was 1.7x, a frantic cadence)
@export var walk_clip_speed: float = 1.45  # ground speed the Walk_F clip is made for
@export var run_clip_speed: float = 2.6
# Posture and gait (radians; (min, max) pairs are rolled once per zombie).
@export var hunch: Vector2 = Vector2(0.3, 0.65)
@export var lean: float = 0.22           # up to this far to either side
@export var head_roll: float = 0.4       # up to this far to either side
@export var head_pitch: Vector2 = Vector2(-0.25, 0.3)
@export var lurch: float = 0.16          # trunk rock per step
@export var gait_uneven: float = 0.4     # 0 = even steps; higher = one quick step, one slow drag
# Hit springs (radians per point of damage, capped by hit_kick_max). Head snaps back, torso doubles over, arm flails, leg stumbles.
@export var kick_head: float = 0.5
@export var kick_trunk: float = 0.18
@export var kick_arm: float = 0.9
@export var kick_dip: float = 0.12       # metres the hips drop on a leg hit
@export var hit_kick_max: float = 1.2
# Distance tiers (metres from the player; zombies outside the camera view count as tier 3). Near: everything every frame.
# Further out: animation and posture at a lower rate, movement at half or a quarter rate, sight checks less often.
@export var lod_dist: PackedFloat32Array = PackedFloat32Array([12.0, 30.0, 60.0])      # tier 0 under 8 m, tier 1 under 22, tier 2 under 45, tier 3 beyond (or off screen)
@export var anim_hz: PackedFloat32Array = PackedFloat32Array([0.0, 30.0, 20.0, 8.0])   # animation + posture rate per tier (0 = every frame)
@export var anim_full: int = 16          # only the nearest this-many zombies animate at full rate, however close the rest are
@export var solid_max: int = 40          # only the nearest this-many zombies collide with each other (a crowd of 80 would make physics blow up)
@export var crowd_push: float = 0.9      # speed (m/s) a crowded zombie is steered away from neighbours when it is not solid
@export var shadow_max: int = 10         # at most this many (nearest) zombies cast a shadow
@export var shadow_range: float = 20.0   # only zombies this close cast a shadow
# Genes (brain step 2). Each zombie rolls its genes at spawn from the horde's population record (mean and spread per
# gene; the whole population can drift later), always inside gene_caps. Genes scale the numbers above, never replace them.
@export var gene_caps: Dictionary = {"speed": Vector2(0.7, 1.6), "size": Vector2(0.95, 1.5), "strength": Vector2(0.6, 2.0),
	"sight": Vector2(0.6, 1.6), "hearing": Vector2(0.6, 1.6), "night": Vector2(0.5, 1.6)}
@export var height_min: float = 1.73              # metres: every regular adult zombie is 5'8" to 6'2" (the player and squad are in the same range); only mutants and bosses scale up from here via their size gene
@export var height_max: float = 1.88
@export var gene_spread: float = 0.12              # standard deviation around the population mean
@export var mutant_chance: float = 0.005           # about 1 in 200
@export var mutant_max_alive: int = 3
# Mutant kinds: gene values (inside the caps), a tint colour (placeholder until the Boss pack models), forced runner.
# Specials (rare): optional keys: height = standing height in m (boss models are scaled to it, 1.73-1.88 like everyone), scream = seconds it screams (Actions "zombie_scream") the first time it sights prey,
# burst = radius (m) of the gore pool when it dies and burst_noise = the sound-table noise that bursting makes (blobber).
# Specials (rare): speed/size/strength/sight/hearing/night are genes; hp = health multiplier, resist = how much of a flinch it ignores (0..1),
# alert = how much farther its sighting moan carries (screamer = whole street), tint = look of a mutant without boss art.
@export var mutants: Dictionary = {
	"brute": {"hp": 4.0, "resist": 0.8, "alert": 1.0, "height": 1.88, "scream": 1.4, "speed": 0.8, "size": 1.0, "strength": 2.0, "sight": 1.0, "hearing": 1.0, "night": 1.0, "tint": Color(0.7, 0.1, 0.1, 0.35), "runner": false},
	"sprinter": {"hp": 0.6, "resist": 0.0, "alert": 1.0, "speed": 1.6, "size": 1.0, "strength": 0.8, "sight": 1.2, "hearing": 1.2, "night": 1.2, "tint": Color(0.9, 0.8, 0.1, 0.35), "runner": true},
	"climber": {"hp": 1.6, "resist": 0.3, "alert": 1.0, "speed": 1.1, "size": 1.0, "strength": 1.0, "sight": 1.0, "hearing": 1.0, "night": 1.0, "tint": Color(0.2, 0.7, 0.2, 0.35), "runner": false},
	"blobber": {"hp": 2.5, "resist": 0.5, "alert": 1.0, "height": 1.8, "burst": 1.6, "burst_noise": "glass", "speed": 0.6, "size": 1.0, "strength": 1.0, "sight": 0.9, "hearing": 1.0, "night": 1.0, "tint": Color(0.5, 0.6, 0.2, 0.35), "runner": false},
	"screamer": {"hp": 0.8, "resist": 0.0, "alert": 3.0, "scream": 2.8, "speed": 0.9, "size": 1.0, "strength": 0.7, "sight": 1.2, "hearing": 1.6, "night": 1.0, "tint": Color(0.6, 0.2, 0.8, 0.35), "runner": false}}
# Light and night (brain step 3). Sight range is multiplied by sight_day by day and by sight_night * the zombie's night gene in the
# dark (a lit target is seen as if it were lighter: up to lit_sight). Lights that make noise lure idle zombies at night.
@export var sight_day: float = 1.0
@export var sight_night: float = 0.4
@export var lit_sight: float = 1.0               # sight multiplier for a fully lit target, whatever the darkness
@export var light_lure_chance: float = 0.15      # per horde tick, per lure light that has been noisy lately, at full darkness
@export var light_lure_radius: float = 30.0
# Mutants wear a boss model (art keys chr.zombie.boss.*; they replace the zombie's own look). Missing entry = tinted normal zombie.
@export var mutant_art: Dictionary = {"brute": "chr.zombie.boss.brute", "blobber": "chr.zombie.boss.blobber", "climber": "chr.zombie.boss.slobber", "sprinter": "chr.zombie.boss.wretch"}
# Street population (enemies/population.gd): zombies stream in and out around the player. All counts and radii here, one data file.
@export var pop_enabled: bool = false     # replaced by the world sim (sim/zombie_sim.gd); kept for flat levels without a zone table
@export var pop_cap: int = 50                 # most zombies alive at once (set by the graphics preset: Low 25 / Medium 50 / High 90)
@export var pop_ring_min: float = 30.0        # never spawn closer than this to the player...
@export var pop_ring_share: float = 0.9       # ...nor further than this share of the fog end (they appear inside the fog, so no pop-in)
@export var pop_despawn_share: float = 1.15   # a street zombie further than this share of the fog end (and not hunting) is removed
@export var pop_cell: float = 48.0            # metres: density is rolled per cell of this size, so some streets are crowded and some are not
@export var pop_density: Vector2 = Vector2(0.15, 1.0)    # density multiplier range per cell
@export var pop_local_max: int = 10           # zombies within 25 m of a spawn point at density 1: more than this scaled by density stops spawning
@export var pop_group_chance: float = 0.35    # chance a spawn is a standing group
@export var pop_group_size: Vector2i = Vector2i(3, 6)
@export var pop_wander_chance: float = 0.5    # of single spawns, the share that wander (the rest stand)
@export var pop_tick: float = 0.35            # seconds between population decisions (one group per tick at most)
@export var pop_start_delay: float = 3.0
# Melee and other non-gun hits (take_hit): knockback above this knocks the zombie down.
@export var melee_knockdown: float = 5.0
# World sim (sim/zombie_sim.gd): zombies are data records first (docs/world-sim.md); actors exist only near the player.
@export var sim_enabled: bool = true
@export var sim_per_zone: int = 120             # zombies per 64 m zone at density 1 (world/zones.gd sets the density per zone)
@export var sim_near: float = 38.0             # records within this many metres of the player/camera become real zombie actors...
@export var sim_near_max: int = 40             # ...at most this many at once (nearest first)
@export var sim_demote_factor: float = 1.3     # an actor is written back to its record beyond near x this
@export var sim_tick_near: float = 0.5         # seconds between ticks of a zone within the fog
@export var sim_tick_far: float = 5.0          # ...and of a zone beyond it
@export var sim_budget_ms: float = 1.5         # per-frame budget of the whole sim (tick + promotion + render updates)
@export var sim_idle_share: float = 0.35       # share of records that stand still (the rest wander along the streets)
# Breathing room (the player must have safe spots): the crowd is thinned around him, never respawned in his face.
@export var sim_safe_start: float = 60.0         # metres around the start spot with no crowd zombies at all
@export var sim_start_calm_s: float = 150.0      # seconds after the start with a thin crowd around the player (cap sim_cap_calm)
@export var sim_cap_radius: float = 60.0         # at most sim_cap_near crowd zombies (records + actors) within this many metres of the player
@export var sim_cap_near: int = 20
@export var sim_cap_calm: int = 6                # the cap while calm (after the start, or after he killed several)
@export var sim_calm_kills: int = 3              # this many kills within sim_calm_window seconds start a calm spell
@export var sim_calm_window: float = 20.0
@export var sim_calm_s: float = 40.0
@export var sim_min_near: float = 45.0         # while calm (the start, after a fight) no crowd zombie stays or is promoted within this many metres of the player
# Hordes (the snowball, docs/design-horde-snowball.md): a few small balls roam the streets as ONE record; one that senses the player locks on, runs
# together as a surge, and every idle crowd zombie near its path joins and takes its target. Far from the player a horde is only numbers.
@export var horde_count: int = 5                 # roaming balls at the start (Medium); sim presets could scale it
@export var horde_start: Vector2i = Vector2i(8, 15)
@export var horde_lock_enabled: bool = true     # false: roaming hordes never lock on (the smoke runs with this off, a dedicated check forces a lock itself)
@export var horde_pickup: float = 14.0           # metres from the horde's path within which an idle zombie joins
@export var horde_max: int = 150                 # members per horde
@export var horde_sense: float = 55.0            # the player this close to a roaming horde makes it lock on (not while the start calm lasts)
@export var horde_lose_s: float = 20.0           # seconds beyond 2.5x the sense range before it gives up and disbands
@export var horde_roam_speed: float = 1.0
@export var horde_surge_window: float = 1.5      # members start the surge within this many seconds of each other
@export var sim_noise_max: int = 40             # most crowd records one noise can rouse (the nearest thousand do not all come)
@export var sim_recycle_min: float = 110.0       # crowd zombies pushed out of the bubble reappear at least this far away (and beyond the fog)
@export var sim_draw_share: float = 1.0        # draw crowd instances out to this share of the fog end
