# Weapons, locked list (Weapons thread, Dec 30)
One table for the Steam build: 4 guns + 4 melee, their numbers, ammo and sounds. The numbers live in `godot/weapons/<name>.tres` and `godot/weapons/ammo.tres`; this page only lists them (it is not read by the game). Zombie max HP is 3. Details and extras: `docs/locked-weapons.md`. Key 1 rifle, 2 the melee weapon on the back (gear-screen melee slot), 3 pistol, 4 shotgun, 5 bolt rifle. There is NO auto-switch (an empty gun dry-clicks, then reloads or does nothing without boxes).

| Slot | Weapon | Ammo (box = rounds, start boxes, loot weight, scrap value) | Dmg | Mag | Reload | Interval | Range / reach | Sounds (files in `godot/weapons/audio/`) |
|---|---|---|---|---|---|---|---|---|
| 1 | Rifle | ammo_762: 30 rounds, 0 start, weight 1.0, value 14 | 1.0 | 30 | 3.0 s | 0.11 s auto | 150 m | shot: rifle_body + rifle_thump + rifle_mech + rifle_tail; suppressed: rifle_suppressed; reload: ak_mag_out, ak_mag_in, ak_rack; dry_click |
| 3 | Pistol | ammo_pistol: 15 rounds, 1 start box, weight 1.2, value 8 | 0.7 | 15 | 1.8 s | 0.14 s semi | 80 m | shot: pistol_body + rifle_thump + rifle_mech + pistol_tail; suppressed: pistol_suppressed; reload: pistol_mag_out, pistol_mag_in, pistol_rack; dry_click |
| 4 | Shotgun | ammo_shotgun: 8 shells, 0 start, weight 0.8, value 10 | 0.45 x 8 pellets | 6 | 0.55 s per shell | 0.95 s semi | 45 m | shot: shotgun_body + shotgun_thump + shotgun_tail; reload: shotgun_shell_load per shell, shotgun_pump; dry_click |
| 5 | Bolt rifle | ammo_762 (shared with the rifle) | 3.0 | 5 | 3.4 s | 1.1 s semi | 300 m | shot: rifle_body + shotgun_thump + rifle_mech + rifle_tail; suppressed: rifle_suppressed; reload: ak_mag_out, ak_mag_in; dry_click |
| 2 | Crowbar (starting kit) | none | 1.6 | | | 0.6 s | 1.4 m, 1 target, stamina 0.22, knockback 3.0 | swing: swing_heavy_1; hit: body_hit_1, metal_hit_1 |
| 2 | Fire axe | none | 3.0 | | | 1.0 s | 1.5 m, 2 targets, stamina 0.45, knockback 4.0 | swing: swing_heavy_1; hit: body_hit_1 |
| 2 | Machete | none | 1.5 | | | 0.55 s | 1.4 m, 1 target, stamina 0.2, knockback 2.5 | swing: swing_blade; hit: body_hit_2 |
| 2 | Bat | none | 1.4 | | | 0.7 s | 1.5 m, 1 target, stamina 0.3, knockback 5.0 | swing: swing_heavy_2; hit: body_hit_5, wood_hit_1 |

Melee files are in `godot/weapons/audio/melee/` (Sonniss bundles, see `docs/audio-sources.md`). There are no gun, shell or casing recordings in the Sonniss bundles: gun sounds are the layers above, and `docs/missing-assets.md` lists that gap. Ammo loot is scaled by `loot_scale` 0.35 in `ammo.tres`, zombies drop none, creative mode has unlimited ammo, and the start kit is 1 box of pistol ammo and the crowbar.
