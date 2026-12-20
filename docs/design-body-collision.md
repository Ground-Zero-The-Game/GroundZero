# Body collision without lag (user, Dec 20)
User: zombies walk through zombies, the player walks through teammates; "it should not be like that", but it must not lag.

## Approach: soft separation, not physics
No rigid-body collision between characters. Each character is a circle (radius ~0.35 m) on the ground plane; a cheap separation step pushes overlapping neighbours apart.
- **Spatial hash grid** (cell 2 m): each moving character queries only its own and neighbouring cells; cost is O(N) not O(N^2). One shared grid rebuilt once per tick, owned by `sim/`.
- **Tiers (rule 11, far = numbers, not nodes):**
  - Near tier (within ~25 m of the player, ~100-150 bodies): separation every tick, 2-3 neighbours max, push = overlap * 0.5 per tick, capped.
  - Mid tier (25-60 m): separation every 3rd tick, staggered per zombie id.
  - Far tier (beyond fog end) / numbers-only crowd: none (they are not nodes).
- **Player and squad:** player vs teammates: mutual soft push (player pushes mates aside, mates slide around the player; no body block that traps the player). Squad vs squad: same grid. Never let it block doors or stairs (push is added to the nav velocity, never moves a body through a wall).
- **Zombies vs zombies:** only separation, no sliding blockers, so a horde keeps flowing; attackers around a target spread into a ring naturally.
- **Hit boxes stay as is.** Bullets/melee use existing hitboxes; this only affects walking.
- **Budget:** whole separation step <= 0.4 ms on the reference PC at 150 near bodies; measure and show in the report; on the quality tier "Low" cut radius to 15 m.

## User refinement (Dec 20)
Collision ON for zombies within ~30 m (the fog's clear radius, `fog_clear_m`) up to medium distance, and for any zombie the player is looking at through a SCOPE (zoomed view): those stay collided at any range. Zombies far in the background (outside that, not in the scope cone) have collision OFF to save performance. Tiers above are the numbers: full every tick inside 30 m or in the scope view; mid band (30-60 m) every 3rd tick; beyond that none.

## Owners
- Zombies · Spawning: horde/zombie separation (tiers, budget, smoke check).
- RTS: squad and teammate separation, player-vs-squad rule.
- Animation & Physics: player capsule hooks (push-in/out), no trapping, door/stairs safety.
Shared: one grid in `sim/` (Zombies · Spawning builds it, others use it).

## Smoke checks
1. 100 zombies sent at one point never overlap deeper than 0.2 m after 5 s. 2. Player walks into a teammate: both end up not overlapping, player not blocked. 3. Step time budget printed, fails above 1 ms.
