# Horde system: the snowball (user, Dec 21)

User's words (typed): "I want it to be a snowball. A little ball of hordes roaming around. And when they lock onto you, whatever zombies are between the horde and you will join the horde. They'll all join this horde system, and it's like a snowball. The farther they go, the more zombies get involved."

Direction only until Spawning/Behaviour post a plan.

## Behaviour
1. **Roaming hordes:** small groups (a "ball", e.g. 8-15 zombies) wander the map on routes (roads, between regions), as data (`horde` record: id, members, leader point, heading, state).
2. **Lock on:** when the horde senses the player (sight, noise, fire, light), it targets the player and RUNS TOGETHER as one surge (see docs/references/hordes/README.md).
3. **Snowball:** while the horde moves toward the target, any zombie (idle, wandering or asleep-in-range) within a pickup radius of the horde's path joins it and takes the horde's target. The farther it travels, the bigger it gets.
4. **Climb/stack** at barriers as one mass (Behaviour).
5. **End:** target lost for N seconds, target dead, or horde reaches the player and fights; leftovers disband back into wandering. Optional: size cap per horde, then it splits.

## Rules and limits (so it stays fun and fast)
- Safe start: no horde within 60 m of a fresh start for 2-3 min; no spawns in view or within 45 m (existing Spawning rules apply; a horde may arrive from far away, never pop in).
- Performance first (docs/performance-rules.md): a horde is ONE record with members as ids. Far from the player members are simulated as a single moving blob (no per-zombie brain beyond fog_end); near the player they expand to real zombies (tiers: fog sleep at `fog_end`, body grid within 30 m, scope rule). Joining zombies must be cheap: spatial-hash query by horde path, once per ~0.5 s, not per frame.
- Cap on real active zombies near the player (~20 near per Spawning's rule); the rest of a big horde stays as blob/impostor members until they get close.
- Fairness: a snowball needs warning (audio rumble, dust, "horde incoming" cue), a visible growth rate, and counterplay (outrun, lose them, napalm, chokepoints, fences).
- Data-driven: pickup radius, start size, max size, speed, lose-target time, in a `.tres`/JSON.

## Owners
- Zombies · Spawning: horde records, blob sim, join/leave, caps, spawn rules, smoke checks (size grows with distance travelled; no pop-in; budget).
- Zombies · Behaviour: lock-on senses, surge behaviour, climb/pile-up, disband.
- Atmosphere/Audio: rumble, dust, napalm interaction (later). Map/World: horde routes later.
- Smoke checks: horde grows when passing idle zombies; members take the leader's target; disbands after losing target; step time within budget at 150 near bodies.
