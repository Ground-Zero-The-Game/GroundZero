# Clip names for builders and for zombies (Animation, Dec 21)

Call `Actions.play(actor, key)` (`godot/animation/actions.gd`): it plays the clip on the actor's `anim` and returns how many seconds it lasts. A key with no clip in the library falls back to a stand-in, so it is always safe to call.

**Builders (sandbags, planks, stakes; RTS builder job):**
| key | clips | use |
|---|---|---|
| `pickup` | Farm_Pick_Fruit, _2, _3 | bend down and lift the sandbag |
| `carry_idle` / `carry_walk` | Farm_Holding_Idle, Farm_Box_Idle / Farm_Holding_Walk, Farm_Wheelbarrow_Walk (loops) | stand / walk with the load; scale walking by speed / the clip's `speed` meta |
| `place` | Farm_Plant_A_Plant, Farm_Plant_Tree, Farm_Dig_And_Plant_Seeds | crouch and set it down / stack |
| `put_down` | Farm_Wheelbarrow_Dump | tip out a barrow of material |
| `repair` | Farm_Dig_And_Plant_Seeds | pack earth around a stake |
| `hammer` | Melee_Standing_Melee_Attack_Downward (axe pack overhead blow) | nail a plank |
Turning while carrying: roles `carry_turn` (Farm_Box_Turn, Farm_Holding_Turn_*) via `ClipTable.class_clips(names, "carry_turn", "farm")`.

**Zombies (Zombies thread calls these):** `zombie_scream` (Zombie_Scream), `zombie_bite` (Zombie_Biting, _2), `zombie_neck_bite` (Zombie_Neck_Bite), `zombie_crawl` (Zombie_Crawl, loops), `zombie_crawl_run` (Zombie_Running_Crawl, loops). The zombie library slice already keeps every `Zombie_*` clip. Walk, run, idle, attack and death variants are already in `enemies/zombie.gd`.
