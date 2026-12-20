extends Resource
# How hard a survivor is to recruit (backlog S1: recruiting is earned, never a menu click). One .tres (rts/recruit.tres); code reads it.
@export var talk_range: float = 3.0           # metres from the survivor to talk
@export var hold_seconds: float = 1.6         # hold the interact key this long for one conversation
@export var trust_per_talk: float = 14.0      # trust a conversation earns (times the survivor's wariness)
@export var talk_cooldown: float = 25.0       # seconds before this survivor will listen again
@export var trust_to_join: float = 60.0       # trust needed before they will come with you
@export var need_item: String = "beans"       # what they are short of (an item id, ui/items.gd)
@export var need_count: int = 2               # how many; handing it over is a gift
@export var gift_trust: float = 35.0          # trust a gift earns (times wariness)
@export var wariness_min: float = 0.6         # each survivor rolls a wariness between these: low means harder to win over
@export var wariness_max: float = 1.0
@export var decay_per_minute: float = 4.0     # trust fades if you leave them alone
@export var wander_radius: float = 8.0        # survivors stroll this far from where they were found (0 = stand still)
@export var spawn_count: int = 4              # survivors placed in survival mode
@export var spawn_min_dist: float = 40.0      # how far from the player the first ones stand
@export var spawn_max_dist: float = 110.0
