# Brain C0: shared action API + headless harness (plan, Dec 18)

Owner: Brain thread. Folder `brain/`. Pure data and plain JS, no THREE/DOM. Files use a tiny guard so they load as `<script>` in the game and `require()` in Node.

## 1. Action API: `ACT` (one table, player and NPC call the same functions)
Call: `ACT.do(w, actor, name, args) -> {ok, reason, fx}`. `ACT.can(...)` runs only the preconditions (the mind uses it to score). Long actions return `{ok, ongoing:true}` and finish in `tick`. Every call is logged to the metrics.

| Tool | Args | Preconditions | Result / effect |
|---|---|---|---|
| `go_to` | place or point | path exists (via nav) | moves at actor speed; `arrived` / `blocked` |
| `open_door` | door | within reach, not locked (or has key) | door open; noise |
| `pick_up` | item | within reach, item visible, capacity | item moves to `inv` |
| `drop` | item, n | owns it | item on ground |
| `eat` / `drink` | item | owns edible, reach | hunger/thirst down, item used |
| `rest` / `sleep` | spot | spot offers it, not threatened | sleep/health recover over time |
| `loot` | container or corpse | reach, not owned by a present person (else it is `steal`) | moves contents; marked as theft if owned |
| `trade` | target, give[], want[] | both near, target awake and willing | target's mind answers accept/refuse; items swap |
| `talk` | target, say (tag + words) | within hearing | transfers info (places, rumours, reputation); moves trust |
| `team_up` / `join_group` | target or group | target accepts | group membership; `leave_group` mirrors it |
| `attack` | target | weapon/range/ammo | goes through `core/combat.js` rules: damage, noise |
| `flee` | from | none | run away; stress drops with distance |
| `treat` | target, item | has medical item | heal / stop bleeding |
| `build` / `repair` | type+spot / structure | materials, spot free | structure progress |
| `claim_base` | building | empty, group exists | base becomes the group's |

Rules: no tool creates resources or teleports; costs and noise are always applied; `reason` is a short code (`no_item`, `too_far`, `refused`...) the mind stores in memory. Player input and NPC minds both go through `ACT.do`; body-swap = a different caller. In the game, `ACT` is a thin layer over existing functions (hooks listed at merge); in the lab it runs on the abstract world.

## 2. What an NPC can perceive: `PERC.sense(w, e) -> {seen, heard, known}`
- **Sight:** entities and items within `sightR` (shrunk by darkness and weather), blocked by walls (line check from the world adapter). Not through walls, not the whole map.
- **Hearing:** noise events (shots, doors, fights, voices) reach `loudness` radius; direction and kind only, not identity.
- **Memory:** its own capped event list (where it saw food or danger, who hurt or helped it); entries decay.
- **Hearsay:** what others told it through `talk`, tagged with the source and trust.
- **Self:** its own needs, injuries, inventory.
Nothing else: no global state, no other minds' internals.

## 3. Minimal headless harness (`brain/lab.js`, run with `node brain/lab.js`)
- `RNG.seed(n)` (mulberry32); every mind gets a sub-stream from `seed + id`, so a run replays exactly.
- `World`: plain object: `{t, ents[], items[], places[] (affordances), noise[], rng}`; the adapter interface (`los`, `path`, `near`) has a flat-grid stub for the lab and wraps the real game later.
- `tick(w, dt)`: needs decay, minds think (staggered, a capped few per tick), actions progress, noise expires, metrics sampled.
- Metrics log (JSON lines): deaths + cause, actions used by name and failure reasons, needs averages, idle time (must be about 0), first trade/theft/group; `--seeds 1..N --days D` prints an aggregate table.
- Smoke test: 30 NPCs on a stub map for a day, same seed twice gives identical logs; no `window`/`THREE` references (a test greps for them).
- Not in C0: utility scoring (C1/C2), traits, groups logic, zombie genes. A trivial placeholder mind (pick the most urgent need, call its tool) just proves the loop.

## Order of build
1. `brain/rng.js`, `brain/world.js`, `brain/lab.js` (harness + metrics). 2. `brain/act.js` + `brain/perc.js` on the stub world. 3. Wire the player's existing actions through `ACT` in the game (small `core/` hooks, listed at merge). 4. `node tools/smoke.js` + the determinism test.
