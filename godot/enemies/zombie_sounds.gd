extends Resource
# The zombie sound table (data). One row per stable sound key. A row:
#   files    list of res:// paths; one is picked at random
#   db       volume in dB
#   pitch    Vector2(min, max) random pitch
#   range    metres it can be heard; further away nothing plays (no cost for far zombies)
#   cooldown seconds before the same zombie may play the same key again
# Keys: idle, moan, alert, runner, chase, attack, hit, death, knockdown, getup, step_shuffle, step_run,
# player.pain, player.death (for the player thread to play with ZombieVoice.of(main).say(key, pos)).
@export var voice_cap: int = 16
@export var sounds: Dictionary = {}
