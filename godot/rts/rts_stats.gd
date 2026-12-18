extends Resource
# RTS tuning numbers (rts/rts.tres). Code reads these; nothing here is hard-wired in the scripts.
@export var spacing: float = 1.8              # metres between units in a formation
@export var attack_range: float = 22.0        # an attack order closes to this distance
@export var ambush_range: float = 20.0        # an ambush opens fire when an enemy comes this close
@export var chase_range: float = 30.0         # aggressive stance pursues targets up to this far
@export var post_slack: float = 2.5           # how far a unit may drift from its post before it walks back
@export var double_click_ms: int = 350
