# Locked weapon set for the Steam page (Weapons thread, Dec 20)
Numbers live in `godot/weapons/*.tres` (one file per weapon) and `weapons/ammo.tres`; this page only lists them. Zombie max HP is 3 (`enemies/zombie.tres`).

## Guns (number keys 1, 3, 4, 5; `loadout.tres` launch_guns)
| Gun | Ammo | Damage | Magazine | Reload | Shot interval | Pellets | Range | Fire |
|---|---|---|---|---|---|---|---|---|
| Rifle | ammo_762 | 1.0 | 30 | 3.0 s | 0.11 | 1 | 150.0 | auto |
| Pistol | ammo_pistol | 0.7 | 15 | 1.8 s | 0.14 | 1 | 80.0 | semi |
| Shotgun | ammo_shotgun | 0.45 | 6 | 0.55 s per shell | 0.95 | 8 | 45.0 | semi |
| Bolt rifle | ammo_762 | 3.0 | 5 | 3.4 s | 1.1 | 1 | 300.0 | semi |

## Melee (key 2 draws the first melee weapon in the inventory; `loadout.tres` launch_melee)
| Weapon | Damage | Swing cooldown | Reach (m) | Targets | Stamina per swing | Knockback | Noise |
|---|---|---|---|---|---|---|---|
| Crowbar | 1.6 | 0.6 s | 1.4 | 1 | 0.22 | 3.0 | melee |
| Fire axe | 3.0 | 1.0 s | 1.5 | 2 | 0.45 | 4.0 | melee |
| Machete | 1.5 | 0.55 s | 1.4 | 1 | 0.2 | 2.5 | melee |
| Bat | 1.4 | 0.7 s | 1.5 | 1 | 0.3 | 5.0 | melee |

The crowbar is in the starting kit and hangs on the character's back. Knife, SMG, revolver, cleaver, baton, hammer, metal bar and pipe wrench stay as data (inventory and creative only).

## Ammo scarcity (`weapons/ammo.tres`)
One row per ammo type (box size, start boxes, loot weight, trade value in scrap, zombies drop none) and one `loot_scale` (0.35) for all ammo loot. Start kit: 1 box of pistol ammo, nothing else. Player guns reload from inventory boxes; squad and NPC guns are unlimited; creative is unlimited.
