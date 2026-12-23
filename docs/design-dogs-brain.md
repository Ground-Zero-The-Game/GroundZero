# Zombie dogs and wolves: brain sketch (Zombies · Behaviour, Dec 23)
Adds to `docs/design-dogs.md` (direction only, after the Steam slice). Nothing here is built.

## Clips in the Quaternius models (checked: Husky, ShibaInu, Wolf are the same set)
`Idle`, `Idle_2`, `Idle_2_HeadLow`, `Walk`, `Gallop`, `Gallop_Jump`, `Jump_ToIdle`, `Attack`, `Eating`, `Idle_HitReact1`, `Idle_HitReact2`, `Death`.
State map: stand `Idle`/`Idle_2`, sniff `Idle_2_HeadLow`, wander `Walk`, hunt `Gallop`, fence `Gallop_Jump` then `Jump_ToIdle`, bite `Attack`, feed `Eating`, hurt `Idle_HitReact1/2`, die `Death`.

## Missing
- **Clips:** bark/howl (the pack alert), trot (between walk and gallop), sit and lie down (companion), a moving hit reaction, a second bite, a crawl after a lost leg (dogs would just die instead).
- **Assets:** a dog or wolf in the Synty/Polyart style (already in `docs/missing-assets.md`); a rot material (tint, decals, sick eyes) as for zombie people; wolf howl sound (dog barks exist in Sonniss).

## Stats (data, a `dog_stats.tres` extending `ZombieStats`)
| | zombie dog | wolf |
|---|---|---|
| hp (zombie is 3) | 1.5 | 3 |
| speed m/s (walk / run) | 1.4 / 5.5 | 1.6 / 6.5 |
| damage per bite (zombie person is the baseline) | 0.6x | 1.0x |
| hearing / sight | 1.6x / 0.9x | 1.5x / 1.3x |
| vault / climb height | 1.2 m / none | 1.4 m / none |
| hit zones | head, body, legs | head, body, legs |
Zombie dogs infect like people (same `infect_chance`), wolves do not.

## Packs: reuse the horde record
- A pack is a horde record with `kind: "dog"` or `"wolf"`, size 3 to 6 (wolves 4 to 8), its own `horde_max` and roam speed. Same roam, lock-on, surge and disband code; no second system.
- Differences, all data: `horde_sense` larger (dogs hear/smell), pickup radius 0 for wolves (no snowball), zombie dogs may join a human zombie horde as scouts and arrive first (their surge speed is higher).
- Behaviour on top of the shared brain: a howl or bark on lock-on (`Horde.noise`, so nearby zombies hear it); ring places round the prey (`_ring_place`, already there) with `max_attackers` 2 per target so a pack circles; wolves break off when half the pack is dead.
- Needs from Spawning: a `kind` field on the horde record and a promote step that builds a dog actor instead of a zombie person. Needs from Animation/World: import the glTF files into `godot/` with the state map above.
