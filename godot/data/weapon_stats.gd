extends Resource
# Weapon numbers and hold points. One .tres per weapon; models are looked up by art key.
@export var art_key: String = "gun.rifle"
@export var damage: float = 1.0
@export var fire_interval: float = 0.11
@export var max_range: float = 150.0
@export var mag_size: int = 30
@export var reload_time: float = 3.0
@export var recoil_kick: float = 0.035      # metres the gun jumps back per shot
@export var recoil_pitch: float = 0.004     # radians the aim climbs per shot and keeps
@export var recoil_punch: float = 0.014     # radians the camera snaps up per shot, then settles
@export var recoil_side: float = 0.006      # random sideways camera snap per shot
@export var suppressed: bool = false
@export var shot_sound: AudioStream
@export var suppressed_sound: AudioStream
@export var reload_sound: AudioStream
@export var eject: Vector3 = Vector3(0.03, 0.06, -0.08)        # where casings leave the gun
# Hold points in gun space (forward = -Z, up = +Y), metres.
@export var grip: Vector3 = Vector3(0.035, -0.04, 0.07)        # right wrist
@export var support: Vector3 = Vector3(-0.07, 0.005, -0.33)    # left wrist, under the handguard
@export var magazine: Vector3 = Vector3(-0.05, -0.16, -0.2)    # left wrist while reloading
@export var muzzle: Vector3 = Vector3(0.0, 0.09, -0.74)
@export var sight_height: float = 0.155
# Gun position relative to the eye for each stance.
@export var hold_hip: Vector3 = Vector3(0.16, -0.29, -0.24)
@export var hold_aim: Vector3 = Vector3(0.09, -0.2, -0.24)
@export var hold_fp_hip: Vector3 = Vector3(0.12, -0.2, -0.24)
@export var hold_fp_aim: Vector3 = Vector3(0.0, -0.155, -0.32)
