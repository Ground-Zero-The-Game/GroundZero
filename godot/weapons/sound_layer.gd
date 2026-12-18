extends Resource
# One layer of a gun sound. A shot is several layers played together (crack, low thump, action, tail),
# each with its own loudness and a little random pitch, so no two shots sound the same.
@export var stream: AudioStream
@export var volume_db: float = 0.0
@export var pitch: float = 1.0
@export var pitch_var: float = 0.04     # each play picks a pitch within +- this fraction
@export var volume_var: float = 0.8     # and a loudness within +- this many dB
@export var delay: float = 0.0          # seconds after the shot
@export var far: bool = true            # also heard from other people's guns at a distance (false = close detail only)
