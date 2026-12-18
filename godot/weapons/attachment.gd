extends Resource
# Something fitted to a gun (a suppressor, later scopes and grips). All it changes is listed here as
# numbers, so a new attachment is a new .tres, not new code.
@export var id: String = "suppressor"
@export var slot: String = "muzzle"         # one attachment per slot; "muzzle" parts sit on the end of the barrel
@export var art_key: String = "att.suppressor"
@export var length: float = 0.0             # metres it adds to the barrel (the muzzle point moves this far forward)
@export var suppresses: bool = false        # the gun plays its suppressed sound layers
@export var flash_mult: float = 1.0         # muzzle flash size
@export var light_mult: float = 1.0         # how much the flash lights up the surroundings
@export var smoke_mult: float = 1.0
@export var sparks: bool = true             # burning grains thrown from the muzzle
@export var recoil_mult: float = 1.0
