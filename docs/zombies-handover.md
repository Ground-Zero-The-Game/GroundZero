# Zombies split: handover from Spawning to Behaviour (Dec 20)
**Spawning (spawn rules, density, tiers, horde rendering, crowd perf) owns:** `sim/*`, `enemies/horde.gd`, `enemies/population.gd` (off), `enemies/city_zombie.gd` look keys, the crowd shader, `ui/gfx.gd` zombie numbers.
**Behaviour (brain, senses, attacks, specials, animation hooks) owns:** `enemies/zombie.gd` (state machine, senses, attacks, hit reactions), `zombie_pose.gd`, `limb_cut.gd`, `gore.gd`, voices, specials data.

## State of things Behaviour inherits (all on main, smoke green)
- Brain: noise table + last known spot (`Horde.noise`), genes (speed/size/strength/sight/hearing/night), light/night sight, `visibility_mult` / `noise_mult` on targets. No flanking (user's rule). Brain step 4 (grid/flow field) not done.
- Specials: brute, sprinter, climber, screamer wear the boss art (`mutant_art`); data in `zombie.tres` `mutants` (hp, resist, alert, genes, tint). Special crowd records keep their kind through promotion (`Records.special`, `Horde.force_mutant`/`no_roll`). Not built: spitter, special sounds/attacks/clips (`docs/missing-assets.md`).
- Fog: sight is capped at 1.3x `fog_visibility` in `_can_see`.
- Run cadence: `runner_speed` 3.6, `run_clip_speed` 2.6 (Animation's measured value), run playback clamped 0.5-1.6x.
- Idle pool is built once (`Zombie._pool_cache`) and zombies use a slim clip library (`KEEP_CLIPS`): add the clip prefix there if a new zombie clip is not found.
- Heights: `height_min/max` 1.73-1.88 in `zombie.tres`; `native_height()` normalises every model; the smoke measures every regular variant.
- Open from before: boss props/attacks, gore polish (blood-mask shader, stump caps, wall decals), the crowd's walk is a shader swing (VAT is a Spawning/Animation item).
## Contracts between the two
- Crowd records promote to actors with `Sim._promote` (sets `height`, special kind, `rec` meta); actors demote back (hp/pos written to the record). Do not rely on a zombie node existing for a record.
- `Zombie.apply_tier(rank, d, in_view, d_interest)` is called by `Horde` (Spawning) every 0.2 s; `lod` 0-3 drives animation rate and AI rate in `zombie.gd`.
- `Zombie.take_hit(damage, dir, knockback, source, pos)` and `Horde.noise(id, pos, source)` are the public hooks.
