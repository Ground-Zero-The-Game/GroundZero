# Zombie horde: how thousands stay cheap (staged plan)

Owner: Zombies thread. Goal (user, Dec 18): 80 zombies at 120+ FPS, and a World War Z style swarm of thousands on screen later, on a low-to-mid PC. Look of the near zombies must not change.

## What I measured (Dec 18, this container, no real GPU)

- Headless CPU (scripts + physics + animation) with the horde manager: 30 / 50 / 80 hunting zombies cost about 5 / 6 / 8 ms per frame in total, the manager tick 0.5 ms at 80. Before the manager it was linear but with O(n^2) loops and a pile-up physics cost.
- Rendering is the big cost. In software GL, 30 zombies near the camera added about 130 ms/frame; of that, drawing the skinned meshes about 50%, skeleton and animation updates about 20%, shadow passes about 20%. A real GPU is far faster, but the proportions are the same: **a skinned, animated, shadowed zombie costs a draw call per mesh per pass plus a skeleton update every frame. That cannot reach thousands.** We need zombies that are not skeletons.
- Each Synty zombie is about 2.6-3.1k triangles, 2-3 meshes, one material set. Cheap in triangles, costly in per-instance work.

## Honest targets for a low-to-mid PC (my estimates, to be checked at each stage)

| Tier | What it is | Count on screen | Cost driver |
|---|---|---|---|
| Near | real zombie: skeleton, IK, hit zones, gore, collisions | 30-40 (hard cap, 60 at most) | CPU per zombie |
| Mid | MultiMesh, animation baked into a texture (vertex animation), no physics, simple steering | 300-600 | vertex shader work, few draw calls |
| Far | very low-poly (150-300 tris) or billboard impostor, no animation (a shader wobble), moved by a shared flow field | 2,000-5,000 | one draw call per model variant, CPU steering in packed arrays |

If a stage misses these numbers I will say so with the measured numbers instead of guessing. Shadows only for near zombies. All three tiers use the same art keys (`chr.zombie.0..3`), only the look function differs.

## Stages (each ships on its own, each keeps `SMOKE OK`)

0. **Done (Dec 19): street population + take_hit.** `enemies/population.gd` (spawn/despawn around the player inside the fog, density per cell, groups, per-preset cap), zombies sleep beyond the fog (no AI, animation, physics, not drawn) unless the player, the RTS view or a squad member is within it, `Zombie.take_hit(damage, dir, knockback, source, pos)` for melee.
1. **Done (bfdc718): the horde manager.** `enemies/horde.gd`: ranks zombies by distance, hands each its tier (animation rate, shadows, solid or not), spatial grid, crowd push so non-solid zombies spread out, merged alerts, one gunshot listener. No zombie scans the others any more.
2. **Pool and cap the near tier.** Keep a pool of about 40 prebuilt zombie nodes (spawning one costs 6 ms today: 80 at once is a half-second freeze). A "zombie" becomes a row of data (position, variant, state, hp, goal) in packed arrays owned by the horde; a pool node is attached to the nearest rows and released when a row gets far. The row keeps hp, limb loss and gore state so a zombie that steps out and back in is the same one. This stage alone makes "spawn 80" instant and caps the per-frame cost.
3. **Mid tier, baked animation.** One `MultiMeshInstance3D` per variant per clip group (walk, run, attack, idle, fall). A tool (`tools/bake_vat.gd`, run headless in the editor project) samples the Synty skeleton clips and writes a texture with one row per frame and one pixel per vertex (positions, plus normals), about 3k vertices x 30 frames x 5 clips per variant: a few MB each. A vertex shader reads the texture using `INSTANCE_CUSTOM` (clip, time offset) so every instance is at a different phase. Steering is a simple integrate in packed arrays. Needs no new art: the same Synty meshes and clips, so the look matches. Shots: no physics bodies; the player's ray is tested against the mid zombies' capsules in the grid cells along the ray (analytic, cheap), and a hit promotes the zombie to a real one at that spot.
4. **Far tier and flow field.** A hand-made 150-300 triangle zombie (flat shaded, palette from the real one) or camera-facing impostors; instanced, no shadows, no animation beyond a bob. Movement from one flow field (a distance map from the player or the noise source over a 2 m grid, built from the navmesh/colliders the World thread bakes) so thousands of zombies cost one lookup each. Spawning and despawning in rings around the camera.
5. **Promotion and demotion.** Far to mid when within about 60 m or in the middle of the screen; mid to near when within about 20 m, shot, or touching the player; and back (with hysteresis so none flicker). Always by data row, never by killing and recreating gameplay state.
6. **Stress scene and numbers.** A test level that spawns 500 / 1000 / 2000 / 5000 zombies chasing the player, F3 numbers for each, and a smoke check that is a warning only.

## What I need from other threads

- **World:** a way to get the walkable area as a grid or the navmesh polygons for the flow field (stage 4), and cheap ground height under a point for the packed-array movement. They already bake a navmesh; a `level.flow_to(target)` helper would be ideal but I can build it on `level.nav` first.
- **Animation:** nothing new. The existing baked clips (walk, run, idle, attack, knockdown, deaths) are enough for the baked textures. If Animation wants zombie-specific walks later, re-bake.
- **Art:** nothing blocking. A hand-made far-tier mesh is a placeholder I build myself (Rule 1).
- **Graphics presets:** the Low/Medium/High preset already scales the near tier; I will add the mid/far counts and distances to it.

## Risks

- Godot has no built-in vertex-animation baker; the shader and bake tool are mine to write, about a day of work and the riskiest part. Fallback: far tier as impostors only and the near cap raised on Low.
- GDScript speed: 2,000+ steered agents must be handled as packed arrays updated in slices over several frames. If it is not fast enough, the loop moves to a `GDExtension` or compute shader later; that is an engine decision for HQ.
- Hit reactions and gore stay near-tier only (a mid zombie that is hit becomes a near zombie first), so the look of what you shoot never changes.
