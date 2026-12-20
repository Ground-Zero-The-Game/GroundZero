# World sim (S3): the world runs on numbers
User (Dec 20): far-away characters are not animated or run as nodes; they are numbers, still living in the economy. Nodes/animation/physics exist only near the player/camera.

## Layers
1. **Records (always, whole map):** plain data in arrays (struct-of-arrays), id-indexed. Cheap math on a slow tick.
2. **Actors (only near player/camera):** nodes, meshes, animation, IK, physics, AI. Created from a record on promotion, written back on demotion.
Nothing else links the two: `Sim.promote(id) -> node`, `Sim.demote(node) -> record`.

## Record kinds and fields (v1)
- Common: `id, kind, zone, pos(x,z), faction, state, hp, seed, t_next`
- Zombie: `+ mode (idle/wander/horde/chase), target_zone, speed_class, variant`
- NPC/survivor: `+ job (scout/loot/guard/rest/trade), inv{item:count}, morale, home_zone, goals`
- Squad member (far): same as NPC + `order`
- Container: `id, zone, building_id, slot, contents{item:count}, searched, respawn_t`
- Zone (grid cell ~64-128 m or street segment): `id, bounds, zombie_density, zombie_count, loot_value, faction_owner, danger, neighbours[]`
- Faction (later): `id, stock{ammo,food,scrap,fuel...}, people[], turf_zones[], relations`

## Tick
- Zones tick staggered: far zones every 5-10 s, mid every 1-2 s, near every frame via real actors. Budget 1-2 ms per frame total; spread zones across frames.
- Rules are simple math: move a record toward target_zone at speed*dt (zone-to-zone, not metres), hordes migrate by noise/pull (sound events), looting reduces container contents and adds to inventory, factions consume/produce stock, hunger/morale tick.
- Deterministic with a world seed; random draws from per-record seed so save/load and replays match.

## Promotion / demotion
- Active radius ~ fog_end (+margin) around the player and RTS camera; hysteresis (promote at R, demote at 1.3R) so nothing flickers.
- Promote: spawn a node from the record (pos inside zone, state/hp/inventory copied). Mid/far zombies render as simple/MultiMesh instances straight from records (no node) per S2 tiers.
- Demote: write pos/state/hp/inventory back, free node, return to pool.
- Events from the near world (shots, noise, kills, looting) write to records/zones so the far sim reacts (noise attracts hordes, kills lower zone counts).

## Save/load
Save = records + zone table + world seed + time. No node state. (UI's save.gd currently stores squad and living zombies; migrate to records.)

## Owners
- HQ: this design; `sim/` module skeleton (records, tick scheduler, promote/demote API) — assign to one thread when approved: **Zombies** (crowd records first), then World (zones/containers as data), RTS (far squads), later factions/economy.
- Rule: no per-record scripts, no get_nodes_in_group, no per-frame work for far records.

## Open choices (for HQ/user later)
Zone size, active radius per preset, how far RTS can see/command (fog_end scales with camera height), how much of the world the economy simulates at once.
