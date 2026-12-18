# Zombie Brain: research (Dec 18)

Owner: Zombies thread (`GZ · Godot · Zombies`), companion to the colony brain (`docs/colony-design.md`). Research only, no code yet.
Confidence note: links marked ✔ were opened in search this session. Others are from memory of public talks and interviews, so check them before we quote them.

## DECIDED (Justin, relayed by HQ, Dec 18)

1. **Adaptive zombies:** slow population evolution always, plus rare capped mutants. **No flanking for now (user, Dec 18 19:08): zombies do not flank on any difficulty yet; revisit later.** (Earlier plan was flanking on the harder difficulty only.)
2. **Director ON by default.** It decides only **when** herds may come. It never teleports zombies onto the player and never spawns zombies the world does not have.
3. **Start with steps 1-3** (noise and last-known spot, genes, light and night). Grid and horde scale come after.
No scent. Waves, raid types, night learning and route heat map: see the sections below.

## Build spec for steps 1-3 (Zombies thread, Godot)

Rules: data in `.tres` (extend `enemies/zombie_stats.gd`, new `enemies/sound_table.tres`), logic in `enemies/zombie.gd` and the horde manager `enemies/horde.gd` (it already owns the spatial grid `CELL=3`, merged `alert(at, radius)` and one shot listener). Zombie tiers per `docs/zombie-horde.md`: only the **near** tier runs this brain; mid/far get only the genes. Nothing per frame that allocates.

**Step 1: noise table and last-known spot (S)**
- New resource `SoundTable`: rows `{id, loudness_m, kind}`; start with: shot 70, shot_suppressed 9, run 12, walk 4, door 10, glass 25, melee 8, vehicle 40, explosion 120, alarm 60. Anyone can call `Horde.noise(id, pos)` (player, NPCs, props, later the colony brain); it queues into the existing `alert()` list, so the merged-alert path stays the only way sound reaches zombies.
- In `zombie.gd`: replace the fixed `hear_shot` / `hear_suppressed` with `Horde.noise`. Add `last_known: Vector3` plus `last_known_age`. Set it when prey is seen or a noise is heard. On losing sight: go to `last_known`, look around 2-3 s, then give up (today it gives up after `lose_time = 9` regardless). Louder noise overrides a quieter one; the zombie keeps the loudest in the last few seconds. No trail, no scent.
- Add `Horde.noise` to the F3 overlay (count per second). Smoke: a shot makes a zombie 30 m away go to the spot; a door slam 8 m away does too; 40 m away does not.

**Step 2: genes (S)**
- New `ZombieGenes` (small Resource or Dictionary on the zombie): `speed`, `size`, `strength`, `sight`, `hearing`, `night` (all floats around 1.0), `mutant: StringName` (empty or `brute`/`sprinter`/`climber`/`screamer`). Rolled at spawn in `setup()` from a **population record** (mean and spread per gene; one per herd/region, stored in the horde manager), so the whole population can drift later. Genes scale the existing `ZombieStats` numbers (walk/run speed, `sight_range`, hear radius, scale, damage); they never replace them.
- Hard caps in the `.tres` (e.g. speed 0.7..1.6, size 0.8..1.5, mutant chance about 1 in 200, mutants capped to a few alive at once). Mutants use the Boss pack models later; until then a scaled, tinted placeholder with the same art-key idea.
- No selection yet (that is step 8). Smoke: 100 spawns stay inside caps; a mutant exists and is within caps.

**Step 3: light and night (S)**
- Needs from World/Core: `Level.is_night()` or time of day, and a way to ask "how lit is this point" (start simple: a list of light sources `{pos, radius, strength}` kept by the horde manager; base lights and the player's flashlight register themselves; no raycasts).
- In `_can_see`: sight range `*= lerp(day_mult, night_mult, darkness)`, boosted if the target stands in a registered light (lit target seen from far, dark target seen only close). Gene `night` shifts how well each zombie copes with darkness. Also light is a mild lure: a lit, recently-noisy spot raises the "investigate" chance at night.
- Hunting preference at night is only a number for now (`night` gene feeds step 8 later). Smoke: at night a lit target is seen further than an unlit one; by day the difference is small.

**Order and cost:** 1, then 2, then 3, one session each, each merged on its own with the zombie smoke test passing. Hooks other threads must offer: Core (time of day), Weapons (call `Horde.noise` instead of their own listener when ready), World (light list later). Not in this spec: grid, flow field, herds, director, waves (steps 4+).

## The one-paragraph answer

The smartest zombie we can afford is not one clever brain. It is **three cheap layers**: (1) a **director** that decides *when and where* pressure happens, (2) a **world of signals** (noise and light only) that zombies react to, and (3) **very simple bodies** that follow those signals. Most "smart" behaviour in the best games is the director plus signals, not deep AI per zombie. That scales to thousands, fits our near/mid/far split, and lets zombie evolution be a handful of numbers.

## 1. What the best games do

| Game | What it does | What we take |
|---|---|---|
| **Left 4 Dead** | The **AI Director** reads each player's stress (damage, kills, time since last fight) and schedules waves, specials and quiet time, so every run feels paced. It spawns hordes out of sight, near a route the team will take. Sources: [Booth, "The AI Systems of Left 4 Dead", GDC 2009 ✔](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf); [companion talk ✔](https://cdn.fastly.steamstatic.com/apps/valve/2009/GDC2009_ReplayableCooperativeGameDesign_Left4Dead.pdf) | A pacing director with a stress meter. Also its trick: spawn **just out of sight**, never pop in. |
| **World War Z** (Saber) | Custom "Swarm Engine", around 500 zombies on screen. Hordes pile on walls and climb each other to reach high ground; piles are a gameplay threat that you topple by shooting. An AI director paces waves. Saber has not published the internals ✔ ([Epic write-up](https://store.epicgames.com/en-US/news/the-delicious-brains-behind-back-4-blood-and-world-war-z-s-zombies), [GameSkinny](https://www.gameskinny.com/news/world-war-zs-zombie-horde-detailed/)) | Matches our Z9/Z17: the pile is a **height at each wall**, fed by arrivals, shrunk by shooting. |
| **State of Decay** | Noise draws zombies in (cars, gunfire, running). Special infected (Screamers) call more. "Plague hearts" are targets that clear a zone. Zombies in the open world are mostly cheap. | Noise as a currency; special zombies as hordes' "voice". |
| **Project Zomboid** | Zombies have separate sight, hearing and (sandbox setting) smell, plus a **memory** setting. Sounds you make carry and attract them; they remember where you were. Herds of wandering zombies migrate toward noise (e.g. helicopter event). The player's own noise is the main pressure. | The best model for readable, fair "why did they come?". Our target level of depth. |
| **Days Gone** | Hordes of hundreds as one group: a shared goal, members follow a flow around obstacles, panic when hurt (fire), and sleep in nests until woken. | Hordes as a **group with one goal** and a sleeping state. |
| **Dying Light** | Day: slow, sees poorly. Night: fast, dangerous "volatiles" hunt by sight and noise; light and noise raise a visible **alert level** the player manages. | Night hunting and **light as a lure**: ties straight to our genes (night hunting). |
| **They Are Billions** | Thousands of zombies marching on a base in huge waves; the whole mass paths to the base as one. Flow-field style movement is the standard way (not confirmed for this game) ✔ ([flow fields explained](https://redblobgames.com/blog/2024-04-27-flow-field-pathfinding)) | The far mass is **a field, not individuals**. |
| **Dead Rising** (Capcom) | Hundreds of nearly mindless zombies; the trick is cheap steering plus a few special ones. | Mindless is fine if there are enough of them and a few are special. |
| **Ebbtide** | Could not find a reliable source on this one. Please tell us what you meant (a title, a mod, a talk?). | Skipped for now. |

Common lesson: **crowds look smart because of a director, shared signals and good pacing, not individual intelligence.**

## 2. Techniques worth using

**Senses, layered, each one a number on the zombie (so each can evolve):**
- **Sight:** range, cone and a line-of-sight check. We have this now. Light multiplies it at night (a lit window is seen from far).
- **Hearing:** every noise has a loudness and a radius (shot 70 m, suppressed 9 m, run, door, engine, glass). We have shots only; add the rest as a small table.
- **Noise memory (no smell, decided Dec 18):** a zombie remembers the last spot it saw or heard prey and goes there before giving up, instead of quitting after 9 s. One position, no trail.
- **Light:** base lights, flashlights and fires are lures at night.

**Decision method for the near tier.** Behaviour trees are rigid, GOAP (F.E.A.R., Orkin 2006) is overkill for something with one desire. **Use a tiny utility score** (the same family as the colony brain, so one style across the game; see Dave Mark's *Behavioral Mathematics for Game AI*). Five states only: idle, wander, investigate, chase, attack, plus feed and flee-from-fire. The current code is already this as a hand-written state machine; scoring replaces the `if` chain.

**Crowd movement.** Boids (Reynolds 1987: separation, alignment, cohesion) for looks; **flow fields** for the mass: one map of "which way is downhill toward the target", computed once for thousands of zombies ([Red Blob Games ✔](https://redblobgames.com/blog/2024-04-27-flow-field-pathfinding)). Cost depends on map size, not zombie count.

**Stigmergy ("ant" signals).** Zombies don't talk to each other; they read marks left in the world: noise and light. Marks fade over time. This gives horde behaviour (pulling toward a base) with no zombie-to-zombie code.

**Hive alert.** A zombie that sees prey raises an alert that spreads outward (we have a basic one: 9 m). Improve it: alert spreads in hops with fading strength and a delay, so the horde "ripples" toward you.

**Learning from the player (cheap).** Keep a few counters per region, not per zombie: where shots came from, where kills happened, which side the player defends. The next wave's flow field is biased toward the **weakest approach** and toward the **last firing spot**. Readable and fair: "they flank because I always shoot from the north window".

**Evolution by selection** (from `colony-design.md`). Each zombie has a few genes: speed, size, strength, sensing, night-hunting, banding. Record "meals" per group. When a group dies or merges, new zombies spawn from parents weighted by meals, with small mutation and hard caps. Run it per population per day, not per frame. It stays visible: size and speed are things the player can see; add a codex note ("sprinters seen near the farm").

## 3. Tiered design (fits near / mid / far)

| Tier | Who | What it thinks | Cost |
|---|---|---|---|
| **Near** (about 100-200, in view, within about 60 m) | Full zombie, real body | The 5-state utility brain above, full senses, hit reactions, climbing the pile. Thinks 3 times a second, staggered. | Highest, capped. |
| **Mid** (hundreds, 60-250 m) | Cheap body, no hit zones | No senses of its own: **follows the flow field** of its group toward the group's goal, reacts only to the loudest signals near it. Thinks once a second. Promoted to Near when the player gets close or shoots it. | Low. |
| **Far** (thousands, beyond about 250 m or off-screen) | **No bodies**: a *herd record* `{pos, count, genes, goal, hunger, mood}` | Pure maths, see "Keeping it simple at scale" below. | Almost nothing. |

**How hordes form:** a trigger adds zombies to a herd: a loud noise, a Screamer, a night, a dead settlement. Herds absorb nearby stray zombies as they pass (merge), and split when a goal splits (two noises).
**How they migrate:** each herd picks a goal from the signal map (strongest noise, base light, food), moves along the flow field, rests when it loses interest (the "give up" timer, but for the herd), then drifts to the next goal. Wandering is slow biased random walk along roads.
**Drawn to bases:** lights and noise at night count as signals, so a lit, noisy base pulls herds from far away. The player can **hide** (lights off, quiet) or **bait** (a noise far from the base).
**Hydration:** herd record becomes Mid zombies when the player is within range, with genes spread around the average; Mid becomes Near on demand; reverse to save the numbers back. Same idea as `colony-design.md` tiers.
**Director on top:** a small pacing loop (stress meter, a calm period after a fight, an escalation curve over days) decides when herds are *allowed* to head for the player, so we never get constant pressure or a dead map. It spawns out of sight only.
**Pile-ups (Z9, Z17):** the flow field already pushes zombies into walls; a counter per wall segment gives the pile height; zombies above a certain count start the climb state.

## Keeping it simple at scale (tens of thousands, RTS zoomed out)

Rule: **the further away, the dumber and cheaper, down to plain numbers.** No zombie out there has a brain, a path, a sense or a body.

| Distance | What exists | What a "think" is |
|---|---|---|
| **Beyond about 100 m / zoomed out** | Not zombies: **grid cells**. Each map cell (say 50 m) holds one integer, the *count* of zombies in it, plus one shared "average genes" record per cell group. | One flow-field lookup per cell, not per zombie: move a share of the count to the next cell downhill. A few integer adds per cell per second. 50,000 zombies in 500 cells is 500 updates, not 50,000. |
| **Zoomed-out RTS picture** | A shaded density mass or a few impostor blobs per cell, drawn from the counts. | Nothing to think. |
| **Mid (about 30-100 m)** | Cheap bodies spawned *from* the cell counts, steered by the same flow field. | No senses. Walk downhill; wake up if shot. |
| **Near (under about 30-40 m)** | Full zombie. | The small utility brain. |

How the simple maths works:
- **Signals are numbers on the same grid.** Noise = a value added to a cell that spreads to neighbours and fades each second. Light = a fixed value at lit cells at night. Nothing else.
- **One flow field per goal, not per zombie.** The goal is wherever the grid number (noise + light + food) is highest. The field is rebuilt every few seconds and shared by everyone.
- **Zombies in a cell with prey** (a settlement, a base) just subtract from the defender's strength by a formula (counts times their strength vs defenders), and gain "meals", so genes can evolve with no bodies.
- **Near and far are the same record.** When the camera nears a cell, spawn bodies from its count (cap about 150, rest stay as counts); when it leaves, count them back into the cell. Dead zombies in the near tier just lower the count.
- **Nothing per-zombie in the far tier**: no allocations, no pathing, no physics, no events. Update by cell, at a slow tick (1 Hz or slower), spread across frames.
- This fits `colony-design.md`'s Math / Simple / Full tiers: cells are the Math tier.

## 4. Build plan, smallest first

| # | Step | Cost | Why this order |
|---|---|---|---|
| 1 | **Sound table + last-known spot**: every sound has loudness and radius; zombies investigate, then go to the last noise or sighting spot (not only shots); `hear()` already exists. | S (about 1 session) | Smallest, and makes zombies feel instantly smarter and more readable. |
| 2 | **Genes record** on each zombie (speed, size, sight, hearing, night factor; no smell) read by the existing stats; spawn varies around a mean. No selection yet. | S | Needed for everything else; visible variety now. |
| 3 | **Light and night**: lit places are seen from further, night raises hunting. | S | Directly uses step 2; matches Dying Light's lesson. |
| 4 | **Grid + flow field + cell counts**: the shared noise/light grid, one flow field, zombies spawn from and return to cell counts by distance. | M (2-3 sessions) | The core scale step; needed by Z9, Z13. |
| 5 | **Far tier**: cells move counts downhill, absorb/fight by formula, genes averaged per cell; RTS density view. | M | Brings thousands, and the "world feels alive" part. |
| 6 | **Director** (stress meter, pacing, spawn out of sight). | M | Turns a sandbox into a game. |
| 7 | **Pile height per wall** and climb state. | M | Z9/Z17, needs steps 4-5. |
| 8 | **Selection per population + rare mutant roll** (no player-habit learning). | M | Needs the headless lab from `colony-design.md` to tune safely. |

Rough size: S about a session each, M two to three. Steps 1-3 can start now; nothing in them blocks on the colony brain.

## Night learning, routes and base waves (Justin, Dec 18)

All of this is **population-level and slow** (decision 1): the horde as a whole learns, no single zombie does. It reuses the same grid, so it costs almost nothing.

**1. Night attacks (learned, not scripted).** Each herd keeps one number, `night_bias` (0 to 1), starting low. After each attack, if it did better at night than by day (more kills or more wall damage per zombie lost), nudge it up; if worse, nudge it down. Herds with a high bias rest by day and move at night; high-bias herds also pick night for attacking bases. Lights-off bases are harder for them to find; lit bases are easier (light is a signal). Bounded between 0.1 and 0.9 so day attacks never fully vanish.

**2. Route learning ("they learn your trade routes").** One **heat map on the grid**: each cell holds a small number that rises when the player or your colonists/caravans pass or fight there, and fades over days. It is another signal on the grid, not a memory per zombie. Herds weigh it into their goal choice, so over time they drift toward your busy roads and loiter near them. Result: the roads you use most become dangerous, and you must vary routes, escort caravans or clear them. Rate is slow and capped, so it never feels like zombies read your mind.

**3. Ambush (simple version).** A herd that sits on a hot cell goes quiet (a sleeping herd, like Days Gone nests) and wakes when a person or a loud noise enters the cell. That alone looks like an ambush: no planning, just waiting where the traffic is.

**4. Base-attack waves that grow with how deep you are.** The director owns a **threat level** `T` that rises with your progress: days survived, base size and defences, people, loot and lights/noise you make. Each wave is: pick a herd (or merge several), set its size from `T`, send it to the base. Shape of the curve:
- Small probing waves early (a handful, day or dusk).
- A wave about every few days, **each one bigger than the last**; a **breather** after each so you can repair and rebuild.
- Every N waves a **big one**: more zombies, a rare mutant or boss (Brute, Blobber, Slobber, Wretch from the Boss pack) leading, arriving at night if the herds have learned it.
- Waves are made from **zombies that already exist** (herds merging and walking in), per decision 2, so a big wave means the map really did gather a horde. If the map is short of zombies, the wave is smaller, not invented.
- Bigger waves need warning: the player sees the horde coming on the RTS map (density mass moving toward them) and hears it (noise grid), so defending is a decision, not a surprise.
- Scales with the defences too: strong walls and guns push `T` up faster, so turtling does not make you safe. A setting lets players tilt the curve (gentler or harder).

**5. Raid types (Justin, Dec 18).** A wave has a **type**, not just a size, so no two attacks feel the same. The director (or, later, the Chip faction's own brain) picks the type from the threat level and from what the herd has learned:
- **Mass wave:** the big slow horde above. Long warning (you see it coming), wins by numbers.
- **Blitz (sprinter strike):** a small pack of fast zombies sent at **one tiny spot** of the fence or wall, to jump it and overwhelm that point before the defenders can shift. Little or no warning: they travel at night, lights out, quiet, and only the last 100 m is fast. Defence answer: cover the weak spot, a reserve squad, lights and alarms, kill zone behind the wall.
- **Probe:** a few zombies test several spots; the herd learns where the defence is thin and the next blitz hits there (base-level heat map, same idea as the route heat map).
- **Distraction + strike:** noise on one side, blitz on the other (the grid already makes noise a lure).
- **Siege/pile:** hordes pile on a wall and climb (Z9/Z17).
- **Elite raid:** mutants or bosses leading, or the Chip's chipped squads with flank and retreat tactics.
How it stays cheap: a raid type is just **a few numbers on a herd record** (size, speed, target cell, approach quiet or loud, target spot on the wall). Blitz uses the same grid: the herd waits in the dark a few cells out, then the last leg is a short fast flow-field run to the target spot. Only the final seconds are near-tier bodies. No warning does not mean unfair: the player always has *some* cue (a lookout's call, a dog, a motion sensor, a flicker at the edge of the light), and a bigger watch means earlier warning.

**Build plan additions:** step 6 (Director) gains the threat level, wave sizing and breathers; step 8 gains `night_bias` and the heat map. Cost: S each once the grid (step 4) exists.

## Decisions

All three are decided, see "DECIDED" at the top.
