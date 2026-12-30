extends Resource
const SoundLayer := preload("res://weapons/sound_layer.gd")
const Attachment := preload("res://weapons/attachment.gd")
# Weapon numbers and hold points. One .tres per weapon; models are looked up by art key.
@export var display_name: String = "Rifle"
@export var weapon_class: String = "rifle"   # melee, pistol, rifle, shotgun, sniper: picks the icon on the RTS squad bar
@export var art_key: String = "gun.rifle"
@export var hide_parts: PackedStringArray = PackedStringArray()   # parts of the model to hide (names containing these)
@export var automatic: bool = true          # false: one shot per trigger pull
@export var pellets: int = 1                # projectiles per shot (a shotgun fires several)
@export var spread: float = 0.0             # degrees: how far each projectile can stray from the aim
@export var reload_per_round: bool = false  # loads one round per reload_time, and firing interrupts it (pump shotgun)
@export var casing_scale: float = 0.75
@export var casing_color: Color = Color(0.75, 0.6, 0.25)
@export var damage: float = 1.0
@export var fire_interval: float = 0.11
@export var max_range: float = 150.0
@export var ammo_type: String = ""            # inventory item id of the ammo box it uses (weapons/ammo.tres); empty = needs none
@export var mag_size: int = 30
@export var reload_time: float = 3.0
# Recoil (see recoil.gd). Angles in the pattern are degrees; the rest are radians and metres.
@export var recoil_pattern: PackedVector2Array = PackedVector2Array()   # per shot of a burst: (climb up, drift left) in degrees
@export var recoil_loop: int = 1            # how many entries at the end of the pattern repeat in a long burst
@export var recoil_jitter: float = 0.05     # random degrees added to every step
@export var recoil_max_climb: float = 7.0   # degrees: the aim never climbs further than this
@export var recoil_reset_time: float = 0.3  # seconds without firing before the pattern starts over
@export var recoil_recover_delay: float = 0.16   # seconds after the last shot before the aim comes back down
@export var recoil_recover_speed: float = 7.0    # how fast it comes back (higher = snappier)
@export var recoil_aim_mult: float = 0.6    # recoil multiplier while aiming down sights
@export var recoil_crouch_mult: float = 0.8 # and while crouched (both stack)
@export var recoil_pitch: float = 0.004     # radians of climb per shot when there is no pattern
@export var recoil_punch: float = 0.011     # radians the camera snaps up per shot, then springs back
@export var recoil_side: float = 0.004      # random sideways camera snap per shot
@export var recoil_punch_speed: float = 34.0     # camera spring: stiffness and damping (1 = no bounce)
@export var recoil_punch_damp: float = 0.75
@export var recoil_kick: float = 0.03       # metres the gun jumps back per shot
@export var recoil_tip: float = 0.035       # radians the muzzle tips up per shot
@export var recoil_roll: float = 0.03       # random roll per shot
@export var recoil_gun_speed: float = 30.0  # gun spring: stiffness and damping (below 1 = a little bounce as it settles)
@export var recoil_gun_damp: float = 0.6
# Effects
# Melee (weapon_class = "melee"): a swing instead of a shot. The swing pose is data: it blends from the ready pose to
# the wind-up, then fast to the strike pose (the hit lands there), then back. Poses are offsets in gun space.
@export var melee_reach: float = 1.4            # metres from the eye to the far end of the hit area
@export var melee_radius: float = 0.5           # radius of the hit area (a sphere in front of the swing)
@export var melee_arc: float = 60.0             # degrees either side of the aim a target may be
@export var melee_targets: int = 1
@export var melee_knockback: float = 3.0       # extra shove (m/s) on the enemy hit, away from the swing (on top of the damage knockback in zombie.tres)
@export var melee_stamina: float = 0.2          # share of the stamina pool (0..1) one swing costs; no swing when there is less
@export var melee_regen: float = 0.25           # stamina pool refilled per second while not swinging              # how many enemies one swing can hit (an axe cleaves)
@export var swing_time: float = 0.45            # seconds for the whole swing
@export var swing_hit_at: float = 0.55          # fraction of the swing where the blow lands
@export var swing_pitch: float = 1.0            # pitch of the whoosh (a heavier weapon is lower)
@export var swing_layers: Array[SoundLayer] = []     # whoosh when the swing starts (empty = the synthesised one in fx.gd)
@export var hit_layers: Array[SoundLayer] = []       # the blow landing on an enemy (empty = the synthesised thud)
@export var holster_pos: Vector3 = Vector3(0.0, 0.0, 0.27)     # where it hangs on the back (Spine_03 bone space) while not in hand
@export var holster_rot: Vector3 = Vector3(0.0, 0.0, 0.8)        # and how it is turned there (radians)
@export var holster_scale: Vector3 = Vector3.ONE
@export var length: float = 0.0                         # the model's real length in metres along its long axis (measured from the mesh; carry placement reads it)
@export_enum("back_long", "back", "belt") var carry_zone: String = "back"      # where it is carried: back_long = diagonal across the back, angled low so the tip stays inside the body (bat, axe, crowbar, bar); back = hangs lower on the back (machete, baton, wrench); belt = a sheath or loop at the hip (knife, cleaver, hammer)
@export var holster_bone: String = "Spine_03"            # the bone the carried copy hangs on (UpperLeg_R for a sidearm on the thigh)
@export var holster_show: bool = false                   # guns: show a copy on the body while it is not in hand (rifle on the back, pistol on the thigh)                # size of the back copy (1 = real size)
@export var swing_cam_wind: Vector3 = Vector3(2.0, -1.5, -2.0)   # first person: camera pitch, yaw, roll (degrees) at the wind-up of a swing
@export var swing_cam_hit: Vector3 = Vector3(-3.5, 1.5, 2.5)     # and at the moment the blow lands
@export var swing_cam_scale: float = 1.0                         # heavier weapons shake the view more
@export var noise_id: String = "melee"          # what zombies hear (enemies/sound_table.tres); "" = silent
@export var ready_rot: Vector3 = Vector3.ZERO   # how the weapon is carried (blade up and forward)
@export var swing_wind_pos: Vector3 = Vector3.ZERO
@export var swing_wind_rot: Vector3 = Vector3.ZERO
@export var swing_hit_pos: Vector3 = Vector3.ZERO
@export var swing_hit_rot: Vector3 = Vector3.ZERO
@export var tracer_chance: float = 0.25    # share of rounds that are bright tracers (the rest leave a faint streak)
@export var flash_size: float = 1.0         # muzzle flash scale (1 = rifle)
@export var smoke_heat_min: float = 5.0     # shots in quick succession before the barrel smokes afterwards
@export var smoke_heat_max: float = 14.0    # the barrel cannot get hotter than this many shots
@export var smoke_cool: float = 5.0         # shots of heat lost per second
@export var flash_light: float = 0.0        # brightness of the light the flash throws
@export var flash_range: float = 4.0
@export var suppressor: Attachment          # the muzzle attachment T fits and removes (none = this gun cannot take one)
@export var suppressed: bool = false        # starts with it fitted
# Sound: layers are sound_layer.gd resources. Reload sounds play when the reload reaches each time (0..1).
@export var shot_layers: Array[SoundLayer] = []
@export var suppressed_layers: Array[SoundLayer] = []
@export var draw_sound: SoundLayer                 # played when this gun is raised after a switch
@export var dry_sound: SoundLayer                 # trigger pulled on an empty gun
@export var dry_reload_delay: float = 0.4         # seconds after the dry click before the reload starts by itself
@export var reload_sounds: Array[SoundLayer] = []
@export var reload_sound_times: PackedFloat32Array = PackedFloat32Array()
@export var reload_style: String = "mag"          # code reload motion (placeholder until authored clips): "mag" box magazine, "pump" shell by shell then a pump, "bolt" bolt-action cycle
@export var reload_rack_time: float = 0.84        # when the bolt is racked (the gun jolts)
@export var eject: Vector3 = Vector3(0.03, 0.06, -0.08)        # where casings leave the gun
# Hold points in gun space (forward = -Z, up = +Y), metres.
@export var grip: Vector3 = Vector3(0.035, -0.04, 0.07)        # right wrist
@export var support: Vector3 = Vector3(-0.06, 0.03, -0.33)    # left wrist, under the handguard
@export var magazine: Vector3 = Vector3(-0.05, -0.16, -0.2)    # left wrist while reloading
@export var muzzle: Vector3 = Vector3(0.0, 0.09, -0.74)
@export var sight_height: float = 0.155
# Gun position relative to the eye for each stance.
@export var hold_hip: Vector3 = Vector3(0.16, -0.29, -0.24)
@export var hold_aim: Vector3 = Vector3(0.09, -0.2, -0.24)
@export var grip_fp_shift: Vector3 = Vector3.ZERO       # first person, aiming down the sights: moves the firing hand down and back, out of the view (its fingers poked up beside the gun)
@export var support_fp_shift: Vector3 = Vector3.ZERO    # first person, aiming down the sights: same for the support hand
@export var hold_low: Vector3 = Vector3(0.17, -0.36, -0.3)          # third person low-ready (idle, walking, running): muzzle down, gun across the body
@export var hold_low_rot: Vector3 = Vector3(-0.38, 0.12, 0.0)
@export var carry_pitch_low: float = -18.0                              # muzzle pitch (degrees, world) in low-ready: level or down, never up
@export var carry_pitch_sprint: float = -22.0                          # same while sprinting
@export var hold_sprint: Vector3 = Vector3(-0.02, -0.4, -0.34)          # sprint carry: gun across the chest
@export var hold_sprint_rot: Vector3 = Vector3(-0.2, 0.7, 0.0)    # muzzle up and to the left
@export var hold_fp_hip: Vector3 = Vector3(0.04, -0.2, -0.43)
@export var hold_fp_hip_rot: Vector3 = Vector3.ZERO     # extra turn on top of the automatic aim convergence
@export var hold_fp_move_in: float = 0.14        # first person, walking/sprinting: how far the gun comes in toward the body (the lean moves the left shoulder away; too far in and the right hand cannot reach)
@export var hold_fp_aim: Vector3 = Vector3(0.0, -0.15, -0.38)
