# Ground Zero (Godot): architecture

The Godot 4.6 project is `godot/`. Licensed Synty files stay in `synty/` (private) and are linked in as `godot/Assets` (git-ignored; CI copies them, locally run `ln -s ../synty/apocalypse-godot/Assets godot/Assets`).

## Folders

| Path | What |
|---|---|
| `godot/main.tscn`, `main.gd` | The level: loads the city, spawns player and zombies, HUD, Tab RTS view, shared effects (tracer, shot sound). |
| `godot/scripts/art.gd` | Art keys -> scenes. Every model is created through `Art.visual(key)`, which also strips the physics bodies Synty prefabs ship with. |
| `godot/scripts/actor.gd` | Base for anything that walks: capsule, model, `AnimationPlayer`, arm IK, gravity. |
| `godot/scripts/player.gd` | Input, movement, third/first person camera, aiming. |
| `godot/scripts/weapon.gd` | A held gun: hand targets, muzzle, hitscan, ammo, recoil and reload motion. |
| `godot/scripts/arm_ik.gd` | `SkeletonModifier3D`: runs after the animation; spine lean and twist, two-bone IK for both hands, finger curl, head hide for first person. |
| `godot/scripts/zombie.gd`, `squad.gd` | Zombie behaviour; squad member (kept for the RTS view, not spawned yet). |
| `godot/data/*.gd`, `*.tres` | Stats as Resources: `weapon_stats.gd` + `rifle.tres`, `character_stats.gd` + `player.tres`, `zombie.tres`. |
| `godot/anim/synty/*.fbx` | Clips taken from the Synty ANIMATION packs (`synty/_source-zips/`). |
| `godot/anim/polygon_anims.res` | The baked `AnimationLibrary` the game plays. Rebuild with `godot --headless --path godot -s res://tools/bake_anims.gd`. |
| `godot/tests/smoke.gd` | Headless test; CI runs it before every export. |

## Rules

1. **Typed GDScript.** Declare types; scripts reference each other with `preload` constants.
2. **Numbers live in `.tres` data**, not in code: speeds, damage, hold points on the gun.
3. **Models by art key** (`scripts/art.gd`). Never load a Synty path anywhere else.
4. **Small scripts, one job each.** The player does not know how the gun works; the gun does not know who holds it.
5. **Animation:** clips come from the baked library; hands are placed on the weapon by IK, so a new gun only needs new hold points in its `.tres`.
6. **Every push must pass the smoke test** (`godot --headless --path godot -s res://tests/smoke.gd` prints `SMOKE OK`). It checks: no drift without input, walking and stopping, hands on the gun, firing, zombies die.
7. **Synty files are never published.** Builds go to the private Actions artifact and the private itch.io draft only.

## Not done yet

- Player, weapon and zombie are still built in code, not saved as their own `.tscn` scenes.
- No gun-specific animation clips (aim, fire and reload are procedural: IK, recoil kick, a reload motion).
- Zombies reuse the human walk with a hunch and raised arms; they need a real zombie set.
