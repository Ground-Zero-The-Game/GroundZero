# Ground Zero backlog (from the user, Dec 17)

## A12. Street-level heavy fog that also saves performance (user, Dec 20)
A heavy fog layer from the ground up to about 6 ft (1.8 m, eye level) through the streets. You can only vaguely make zombies out in it (silhouettes at medium range), and it hides the far distance, so it doubles as the render and efficiency tool: everything beyond the fog's end can be skipped (not drawn, animated at the lowest tier, no shadows, no AI-visual updates). Above 1.8 m it is clear, so rooftops, sky and the RTS top-down view stay readable (RTS keeps its own thin ground mist). Details and owners in `docs/design-street-fog.md`.


## Procedural drag-to-build barricades (user, Dec 20): sandbags first
Drag a line, the game generates the structure along it from one small piece (courses, running bond, per-bag variation, terrain-following, one MultiMesh). Editor tool first, then in-game drag + builder animation. See `docs/design-procedural-barricades.md`. Owners: Map Editor (tool + generator), RTS (in-game order/ghost/job), Animation (builder clips), World (collision/nav).


## Design note: Military contact, Black Hawk drop (user, Dec 20)
Direction only, after the Steam slice. See `docs/design-military-contact.md`: early helicopter tease cutscene on a map trigger, soldier favour unlocks airstrikes/advisors, soldiers in a squad give better tactics (all-soldier squads best).


## FRONT OF THE LINE (user, Dec 20): the editor builds the real launch map
**Top priority, ahead of everything except horde/zombie fixes.** Owner: Map Editor (editor tools) + World (data/streaming).
- **Move mountains** in the editor (select, drag, rotate, scale; also hills, coast, lake, landmarks).
- **Make roads** in the editor: draw a road line/curve, it lays road pieces along it, junctions snap, sidewalks follow; erase/edit later.
- **World-region placement must actually spawn.** Today a region can be placed (a big square shows) but its content doesn't load. Fix: placing a region loads its real terrain, buildings, props, nav and zones right there; shows loading state; moving it moves everything.
- **Developer mode builds THE map the game uses on launch.** The saved editor map is the default world on New Game/launch (a `launch_map` file in data, hot-reloadable). Playing without editing loads it; the old generated city is only a fallback.
- Smoke check: build a map with a moved mountain, a road and two regions; save; launch; it loads and the player can walk across.
Related: M5 geography editor + stitching (below).


This is the master list. It stays whether or not a thread exists for each section yet.

**Cost sizes are rough estimates** of Claude usage per task, including testing and fixes. Tokens means everything the model reads and writes; most of it is cheap cached re-reading of the code.

| Size | Tokens | Pay-as-you-go cost (approx.) |
|---|---|---|
| S | 1–3M | $3–10 |
| M | 3–10M | $10–30 |
| L | 10–30M | $30–90 |
| XL | 30–100M+ | $90–300+ |

- The dollar figures assume about $3 per million tokens blended, which matches the roughly $30 spent in a couple of hours of heavy work today.
- On the $200/month Max plan, these come out of the monthly allowance instead of being billed per task.

## Art direction v3: low-poly "polyart"
- **Locked in:** Denys Almaral's *Polyart Zombies*. His *Casual Male* and *Casual Female* are the two base bodies.
  - The files are in `assets/polyart/` (glTF, 38-bone rigs, about 1.6k triangles each, with walk, run, jog and idle animations).
  - License: Sketchfab Free Standard. Keep the repo private.
- One consistent look; never stitched-together packs. Prefer more assets from the same author.
- Re-grade his vibrant colours to realistic, muted post-apocalyptic tones.
- Claude builds the gear and weapons in his flat-shaded style.
- Beauty is the top priority (Valheim-level low poly), at realistic human scale.

## Characters (`characters/`): about $200–550

| # | Task | Size |
|---|---|---|
| C1 | Put the polyart male and female bodies into the game with GPU-friendly animation (walk, run, jog, idle) | L |
| C2 | Polyart zombies in game, re-coloured, with grunts and roars | M |
| C3 | Muted realistic colour re-grade for all characters | S |
| C4 | Gear built in matching style: helmets, plate carriers, packs, clothing layers | L |
| C5 | Weapons in matching style: rifles, pistols, melee, radios | M |
| C6 | Extra animations (rifle aim, crouch, melee, death) from Mixamo, retargeted | M |
| C7 | Customization: gear slots, palettes, hundreds of variants, squad loadout presets | L |
| C8 | Detail levels and impostors for 100+ units in RTS | M |
| C9 | Faction colours: friendlies highlighted at max RTS zoom; colour picker in settings | S |
| C10 | 3D weapon editor with attachments (later) | L |

## Core / Foundation (`core/`): about $40–120

| # | Task | Size |
|---|---|---|
| F1 | Crosshair accuracy: bullets go where the crosshair points | S · done |
| F2 | First-person camera option | M · done |
| F3 | Automatic bird's-eye view inside buildings, on by default, toggled in settings | S · done |
| F4 | Tab into RTS puts the camera above the last controlled character | S · done |
| F5 | Settings page: faction colour and camera options | S · done |

## World (`world/`): about $250–700

| # | Task | Size |
|---|---|---|
| W1 | Valheim-level beauty: low-poly trees, grass and leaves in the wind, ivy, golden light, matched to the polyart style | XL |
| W2 | Realistic scale pass: doors, houses, cars and furniture sized to the characters | M |
| W3 | Solid furniture: no walking through bookshelves and similar | S |
| W4 | Drywall is concealment: bullets punch small holes and pass through | M |
| W5 | Ambient soundscape: distant gunfire, screams, zombie groans, jets flying bombing runs | M |
| W9 | One giant world, randomly generated from a seed (with an option for a fixed seed): terrain, towns, roads, rail, forests, lakes. No hand-built maps; perfect the generator instead | XL |
| W6 | Huge streamed maps (bigger than DayZ and Zomboid) | XL |
| W7 | Night mood preset: teal-green sky, purple haze, low warm street lights and dim neon signs (look reference: POLYGON apocalypse key art) | S |
| W8 | Animals: deer and others to hunt (may need an asset pack) | L |

## Command & AI (`command/`): about $350–1,000

| # | Task | Size |
|---|---|---|
| A1 | CQB: soldiers stack up and clear uncleared buildings with real US doctrine; no stack-up for cleared buildings; untrained civilians clear rooms scared | L |
| A2 | Living AI people: each NPC has a name, backstory, personality, needs and goals; free voice conversations; tone matters; enemies shout before firing | XL |
| A2b | NPC brain built on real psychology: research and use the best human traits, starting with mirroring (match the player's tone and humour, e.g. trade dark jokes back, always within content limits). Keep it lighthearted and fun, not deep or serious: they are NPCs, not relationships. Realistic, not perfect: flaws, moods, grudges, bad days. Memorable characters with their own storylines; the goal is that talking to them keeps the player hooked. Rogue-AI framing: the title screen warns they're uncontrolled AI (done) | L |
| A3 | AI learns from AI: skills spread through time together; trained civilians teach others | L |
| A4 | Emergent factions: NPCs band together on their own, then ambush, rob and raid | XL |
| A5 | Faction vehicle patrols (soldiers beside technicals) on routes shown on the map, also met in solo survival | L |
| A6 | RTS map: front lines, territory borders, fog of war, "?" factions until first contact | M |
| A7 | Radios as loot that unlock communication and remote orders | S |
| A8 | Rescue gratitude: save an NPC from zombies and they gain respect for you, think twice before shooting, and say so out loud (voice, not text; needs A2) | M |

Note on A2: talking to an LLM *inside the shipped game* also costs money **per player, per conversation**. That needs a plan before launch: a small cheap model, a local model, or limits on talk.

## Loot & Economy (`economy/`): about $150–450

| # | Task | Size |
|---|---|---|
| E1 | Item database: tiers, rarity, legendary items, old world and new world gear | L |
| E2 | Loot spawns by place and tier, so hunting for loot pays off into the endgame | M |
| E3 | Tarkov-level risk: dying drops everything; body recovery is possible but dangerous; stash at base | M |
| E4 | Hard survival climb (needs, scarcity), Zomboid and Ark pacing | M |
| E5 | Workshops and production chains (blacksmith, gunsmith, ammo) | L |
| E6 | Regional markets and trade routes (Bannerlord-style) | L |
| E7 | Outpost supply chains: hunting and fishing outposts, porters, smokehouse spoilage | M |
| E8 | Bulk building materials as loot: lumber pallets behind the hardware store, hauled to base and spent on building or converting houses | M |
| E9 | Production outposts (Manor Lords style): logging camp and sawmill make wood; hunting camp makes meat and leather, which go to a smokehouse and tanner and become food and clothing; logistics carry goods to the main base | L |

## Bases (`bases/`): about $150–450

| # | Task | Size |
|---|---|---|
| B1 | ✅ Done (Dec 17): base builder in the RTS view: build zone, grid placement, rotate, conversions of houses (1.5× cost, counts double), research bench | L |
| B2 | Rooftop and yard upgrades: water catchers, solar, antenna and dish, sandbagged .50 cals, helipad, greenhouse, electrified fence, watchtowers, generator | L |
| B3 | Generated base templates around any chosen building, using its surroundings | XL |
| B3b | AI base planner: every auto-built base (yours at scale, and enemy bases) follows real building standards: sensible layout, clear paths and gates, walls that fit the terrain and the town, nothing glitched or floating. Must look good up close | L |
| B4 | ✅ Done (Dec 17): levels 1–10 by right-click Upgrade, each adds HQ fortification and grows the build zone. Later: up to a national HQ (Total War and Bannerlord style) | M |
| B5 | ✅ Done (Dec 17): takeover ladder: barricade (room sweep, windows boarded one by one), outpost (radio table), upgrade. Still to do: real clearing and hammering animations (Animations thread) | L |
| B5 | Founding a base needs a key item or achievement (like a bed in Minecraft or a radio in Squad); each building needs specific loot (an anvil for the blacksmith, bunks for the barracks) plus materials | M |
| B6 | ✅ Done (Dec 18): rooftop bridges in the base builder (drag between two of your buildings; anchors on facing roof edges, slopes between roofs, enters a taller building's wall through a doorway when roofs are a storey apart; up to 16 m). Still to do: people walking across, which needs nav.js roof links (hook: `BUILD.bridgeList()` gives {A,B,x0,z0,y0,lv0,x1,z1,y1,lv1,e0,e1}) | M |
| B7 | **Generative base building (the heart of it, Tiny Glade / Townscaper style):** you drag lines, paint areas and pull heights; rules fill in the detail so it always looks deliberate: towers at wall corners, gates where paths cross, walls stepping down slopes, walkways and battlements as walls grow, ends capped against roads and houses. Live while dragging, satisfying to lay out, works as an art toy with no resources. Sandbags and trenches already work this way; extend it to walls, towers, gates, B2 and B6 | XL |
| B8 | Demolish and undo: remove or cancel any planned or built piece in the RTS builder (refund what was paid) | S |
| B9 | Radio tower raids: human raiders (not only zombie hordes) answer the broadcast | M |
| B10 | Research tree: shelved for now (creative mode: everything unlocked, `CREATIVE` in builder.js). The tree is kept as data (metalworking, field medicine, drills, masonry, fortification, concrete, radio); plan the real progression later | M |
| B11 | Cover in combat: people in trenches (`e.trench`, `inTrench(x,z)`), bunkers and behind sandbags should be hard to hit. Needs Foundation / Command & AI combat code | M |
| B12 | Man the emplacements: a colonist mans the MG pit or mortar pit and fires it. Needs Weapons and Command & AI | M |
| B13 | Gates and walls in pathing: your people use gates and go round walls instead of walking through them. Needs world/nav.js | M |
| B14 | One message per finished wall, sandbag or trench line, not one per 2 m piece. One-line fix in economy/colony.js (skip the log when `site.seg`) | S |
| B15 | Sandbag joins on curves look choppy (mortar pit ring); grass pokes up inside trenches (World flora) | S |
| B16 | Decide the art rule: CLAUDE.md says placeholders only, but trenches were built to look realistic on request. Update CLAUDE.md either way | S |

## Quests (a later thread): about $250–700

| # | Task | Size |
|---|---|---|
| Q1 | Quest framework: encounters, rewards, recruiting survivors and absorbing groups as vassals | L |
| Q2 | Bus roof: a survivor surrounded by zombies; save them and they join | M |
| Q3 | Dawn of the Dead rooftop: snipers drinking beer, recruited by talking (needs A2) | M |
| Q4 | World War Z skyscraper: zombies piling up to the roof, LMG defenders, a Black Hawk rescue with a door gun; their base joins you as a vassal | XL |
| Q6 | The train: find it, loot it (top-tier loot aboard), then upgrade it step by step until it can cross the country. It unlocks the other regions: start on the East Coast, reach the West Coast, meet the military (Marines, an aircraft carrier). Story spine for the late game | XL |
| Q5 | Story milestones, e.g. unlocking the custom faction flag and colour | M |

## Totals
- **About $1,400–4,000** of Claude usage for everything above, spread over the build. On the Max plan that's roughly 7–20 months at $200/month if usage fits the plan.
- Cheapest high-impact order: F1–F5 → C1–C3 → W2–W3 → C4–C5 → W1 → E1–E3 → A1 → the rest.

## Design rules

- **Detail by zoom level:** the lower you are, the deeper the detail (hauling single planks); the higher you go, the simpler (a city just "makes wood" on the world map).
- **Claude-built art kit:** hard-surface assets (vehicles, weapons, gear, props, building parts) are built by Claude in code, one at a time, sharing one colour-palette texture and flat shading so everything matches. Characters stay Polyart.

## Process
- Treat production as an assembly line: many small threads, each owning one objective. Run as many in parallel as the budget allows.
- Goal: ship on Steam (Early Access first), aiming for $1M in revenue.

## Player combat feel (top priority for the solo game, Dec 18)

- **C1 Combat feel pass:** first and third person (over-the-shoulder) must feel better than Project Zomboid. Aim, recoil, hit reactions, shove and stagger, stamina, dodge, melee swings with weight, headshots, sound. Benchmarks: the best third-person shooters and melee survival games. Owner: Combat & Health thread (with Weapons and Animations).
- **C2 Third-person camera:** over-the-shoulder with shoulder swap, aim zoom, no clipping indoors.

## Hordes and air rescue (Dec 18, "World War Z")

- **Z9 Zombie pile-ups:** big hordes pile on each other against walls and climb the pile; with enough zombies they reach roofs, even a skyscraper's. Build it as a crowd effect, not full physics: bodies at a wall raise a "pile height" there (a ramp that grows with the count), zombies walk up the ramp, the top ones grab the ledge; shooting the base or explosives collapses it and the bodies tumble. Must hold thousands of zombies (GPU instancing, far ones as maths only, per `docs/colony-design.md` tiers). Owner: Command & AI (horde behaviour) with Characters/Animations (climb, fall, grab poses) and World (which walls and roofs count, building heights).
- **Z10 Rooftop last stand + helicopter rescue (set piece):** squad of about 10 on a roof shooting down, a helicopter gunship strafing the pile, then a helicopter lands or hovers and lifts everyone off. Needs: helicopters (fly, hover, door gunner, land on roofs, carry people), rooftop access and fighting, call-in from the radio. Owner: a later Vehicles/Air thread; Command & AI for the call-in.

## Special zombies and horde rendering (Dec 18)

- **Z11 Brute (giant mutant):** rare, huge. Rams a house wall and knocks it down, kicks a porch to pieces, slaps a car and shoves it across the street. Uses the destructible world (voxel/chunk damage) for walls, porches and fences; cars get a big physics impulse. Telegraphed wind-up so the player can dodge. Owner: Command & AI (behaviour) + Characters/Animations (body, attacks) + World (what breaks).
- **Z12 Climbers ("Chads"):** muscular sprinters that climb building faces fast, lead the pile-ups (Z9) and pull themselves onto roofs. Owner: same as Z11.
- **Z13 Horde level of detail (how thousands stay cheap):**
  - **Near (about the closest 100-200):** full low-poly zombies with real bodies: they push, stack and climb the pile with simple physics, fall and tumble when shot.
  - **Mid:** the same model with fewer triangles and simpler animation (baked, GPU-instanced).
  - **Far / RTS / a skyscraper-high pile:** **impostors**: flat pictures of the low-poly zombie rendered from a few angles (they look like the 3D model but cost almost nothing), packed into a moving mass; the pile itself is a growing ramp shape covered in them. Slightly soft, never an eyesore.
  - Switch smoothly by distance and camera height (more detail in first person, less in RTS). Same art keys at every level.
  - Owner: Characters (meshes, impostors) + Command & AI (crowd sim). Target engine: Godot 4.

## Godot look and atmosphere (Dec 18)

- The user likes the POC's **vibrant, moody colours** (golden sky, warm haze, lavender shadows). Keep that grade as the baseline; don't "correct" it.
- **G1 Weather:** rain, fog banks, wind, storms, snow per region; wet surfaces and puddles; lightning. Owner: World (Godot).
- **G2 Ambient sound:** wind, distant groans, birds by day, crickets at night, city creaks, far-off gunfire; per area and time of day. Sources: Sonniss GDC bundle, Kenney, freesound CC0. Owner: World + a later Audio pass.
- Working style for Godot: **small, simple steps, one feature per build**, each pushed so the user can play it.

## Squad building orders: clear, loot, barricade (Dec 18)

- **O1 Right-click a building** with a squad selected: they enter and **clear it room by room** (stack up at doors, slice corners, call "clear"), watchable from the RTS view.
- **O2 Hold right-click** on a building: a radial menu (**Loot** / **Barricade** / later more); release on an option to order it. Barricade = clear, loot, then board up.
- **O3 Animated looting:** they walk to each container and search it: open the kitchen cabinet, pull the bedside drawer, rummage, take items. **O4 Animated barricading:** walk to each window/door, hold a plank, hammer it in; planks appear and stay (and can be broken by zombies).
- **How (smart objects):** every lootable or boardable thing (drawer, cabinet, fridge, window, door) carries data: where to stand, which way to face, which hand height (low/mid/high), which clip, how long, its loot table. The furniture part moves by code (drawer slides out, door swings), so no furniture animations are needed. The person plays a small set of **generic clips** (reach low / mid / high, open, rummage loop, kneel and search, pick up, hammer loop) with hand IK onto the handle or plank. A few clips cover every object.
- **Clip sources:** Mixamo (free, large library of searching, picking up, opening, kneeling, hammering-style and rifle room-clearing moves), Synty animation packs (check the SyntyPass library), Quaternius UAL (we have it). Retarget onto the Synty skeleton in Godot.
- Milestone: after M1 (player and gun) and the squad basics. Owner: future Godot threads (Squad orders + Animations + Interiors).

## Zombie hit physics and dismemberment (Dec 18, user priority)

- **Z14 Hit-location reactions:** where you shoot is where it reacts. Head shot: the head snaps back from the impact direction, then the body follows (stagger, fall, or drop dead on a lethal shot). Arm shot: that arm flails and recoils, slows its attack. Leg shot: stumble, drop to a knee, crawl. Torso shot: stagger back, doubled over. Stronger guns (shotgun) knock them back harder. Use the Synty zombie hit clips plus partial-body ragdoll or procedural bone springs so reactions follow the bullet direction.
- **Z15 Dismemberment:** damage accumulates per body part; enough damage to a limb cuts it off (arm, leg, head, with shotgun or heavy hits sooner). The stump shows, the severed part is its own piece that falls and lies on the ground; a zombie missing an arm attacks one-handed, missing legs crawls, headless dies. Use the Boss/City Zombies models split at the joints (check the packs for separate limbs and gore parts) or hide the limb and spawn a matching severed mesh.
- **Z16 Gore that looks good:** blood spray at the exit side and entry point, pools, splatter decals on walls and ground, chunks. Use the gore/blood parts and materials from the Synty zombie packs first (the City Zombies pack has a blood-colour shader), then tune volume per hit. Keep it readable and performant (pool decals, cap particles); a setting to lower gore.
- Owner: GZ · Godot · Zombies, with Weapons (damage per weapon, hit zones) and Animation & Physics (ragdoll, recoil).

## Body piles: dead zombies become the ladder (Dec 18, extends Z9)

- **Z17 Corpse piles:** when zombies die near a wall or building, their bodies stay and count toward a **pile** there. The pile has a height (grows with the number of bodies, shrinks as bodies decay or are cleared) and a ramp shape. Living zombies **know** a pile is climbable: pathfinding treats the pile as walkable ground that gets higher, so a horde pushes toward the lowest, tallest approach to the player on a roof. Shoot the climbers and their bodies add to the pile (the more you kill, the faster they reach you). Shooting or exploding the pile (grenades, fire, vehicles) knocks bodies loose and lowers it.
- **How (not real physics):** the pile is a height field per wall segment, not thousands of rigid bodies. Near the camera, bodies are real posed corpse meshes on the ramp (cap about 100-200, oldest fade to the height field); far away it's one growing mound shape with impostors. Climbing = zombies path up the height field with a climb clip. Corpses despawn on a timer or when the cap is reached, but the pile height persists so the pile doesn't collapse visually.
- Depends on Z9 (pile-ups), Z13 (horde level of detail) and the zombie death/ragdoll work. Owner: Zombies thread (+ World for which walls and roofs count).

## Dev loop: live updates while playing (idea, Dec 18)
Owner: Godot (tooling) after Milestone 1.
User wants to play on one monitor while threads fix the game from the other, and see changes land without a manual restart.
- L1 (cheap, soon): in-game "update ready" toast. The game checks for a newer build; one key press swaps in only the changed game pack (.pck) and relaunches in about 5 s. No itch app step.
- L2 (later): dev mode that hot-reloads scripts and data (.tres) while the game runs, no relaunch for tuning values (recoil, sway, zombie speed).
- L3 (optional): run the game on a rented cloud GPU PC and stream it to the user's screen, so threads can edit files live there. Costs per hour, fiddly; only if L1/L2 are not enough.
Note: the Claude threads already run in the cloud; renting GPUs only helps the game itself and AI asset generation.

## Performance rule: runs on potatoes (Dec 18)
Owner: every Godot thread; Zombies (zombie cost), World (buildings/props), Godot core (settings, tests).
User: the game must run well on low-end PCs. Be clever about what is drawn and simulated.
- Zombies: distance tiers (see Z13): full detail near, cheap mid, minimal far.
- Buildings/props: LOD meshes (Godot visibility ranges), cull or fade far props and small clutter, simple far buildings (low-poly or flat-shaded silhouette), distance fog hides pop-in, stream/hide far city blocks, merge static meshes where possible, occlusion culling.
- Shadows: short shadow distance, off for far and small objects.
- Graphics presets Low / Medium / High (shadow distance, view distance, zombie anim rate, post effects); Low must hold 60 FPS on a weak PC.
- F3 perf overlay; smoke test fails the build on a big frame-time regression.

## Cyborg super boss and chipped zombies (Dec 18, future; asset not added yet)

- **Z18 Cyborg boss faction ("the Chip"):** a super boss somewhere in the massive open world (not the end of the game, just one more character out there to find), a zombie cyborg (a failed experiment turned boss; Justin will add the model later) with **its own base**. Its **minions are zombies with an AI chip**: they are controlled by the boss, act as a coordinated army (flank, hold, retreat, focus a target), and are fast, smart and lethal, far above normal zombies. The player must track down the boss base and kill the boss; killing it **breaks the control** (chipped zombies go back to normal, or go wild), so the hunt is the goal.
- **How it fits (no new engine):** chipped zombies are a separate faction/herd type in the far tier (`docs/zombie-brain.md`): same grid and herd records, but the herd takes its goal from the boss's own director-like brain instead of noise/light, and near-tier chipped zombies use a richer behaviour set (squad tactics) than the 5-state zombie. Boss base is a normal base with its own threat output feeding the wave director. Gives the director a real "enemy brain" for the waves it sends. Players can meet it early or late, or never, depending on where they roam.
- **Needs first:** zombie brain steps 1-6 (`docs/zombie-brain.md`), herd records, the faction system (`docs/colony-design.md`), and the boss model. Owner: Zombies thread + Colony/Command & AI; Asset Pipeline or Justin supplies the model.
- **Z18 note, "a faction that introduces itself" (Justin, Dec 18):** the Chip is not placed on the map for you to stumble on. It **announces itself**: first strange signs (a few chipped zombies that flank and retreat instead of rushing, a hijacked radio signal, survivors' rumours, a scout that watches and leaves), then a direct contact or demand, then raids. Like any faction in `docs/colony-design.md` it appears through the world's own rules and then makes itself known; the director decides when it first shows up and how fast it escalates.
- **Z18 note, raid types (Justin, Dec 18):** the Chip (and the director) send different raid types, e.g. a **blitz**: a pack of chipped sprinters hits one tiny spot of the fence out of the dark, no early warning, to jump it and overwhelm it. See "Raid types" in `docs/zombie-brain.md`.

## Status notes (Dec 18, evening)
- **Z9 pile-ups: user tested, zombies do NOT pile or climb yet** (expected: needs climb/grab clips and Z13 crowd tiers). Still wanted. Order: Z13 horde tiers first (stage plan in `docs/zombie-horde.md`), then Z9, then Z17. Needs extra animation clips (climb, grab ledge, fall); add to `docs/asset-requests.md` / Mixamo list when Z9 starts.
- **Thousands of zombies are mainly for the RTS view** (user): far/mid tiers (MultiMesh + baked animation texture, far = impostor sprites or auto-LOD) matter most there.
- **Zombie sounds:** queued after horde stage 1, before gore (Z14-Z16).

## R1 Fog of war for the RTS map (Dec 18, user)
Owner: RTS thread (godot/rts/), with World for the look. After the first RTS slice (select + move) ships.
User: fog of war must be beautiful, moody, and match the game's graphics and vibe. In RTS mode the player must NOT see the whole map; they explore and discover.
- Three states: **unexplored** (hidden: dark, painterly haze, no buildings/zombies/loot drawn), **explored** (remembered terrain and buildings, dimmed and desaturated, no live units shown), **visible** (live, full colour, inside squad sight radius with line of sight).
- Look: soft animated mist/smoke and ash drifting, warm-to-cold grade at the edges, slowly moving fog banks, edges feather smoothly (no hard pixel grid), subtle vignette; keep the golden-hour palette. Optional: faint hand-drawn "map paper" texture for unexplored. Must read as part of the world, not a flat black overlay.
- Tech: a low-res reveal mask texture (per-map grid, e.g. 1 texel per 2 m) written by unit sight (circle + LOS against buildings), blurred/upsampled in a shader; sampled by a fullscreen/ground-plane shader and by building/prop/zombie materials (hide enemies outside visible; buildings show as remembered in explored). Cheap: update the mask only when units move cells; must hold 60 FPS on a low-to-mid PC.
- Sight: per-unit sight radius as data (.tres), night and weather shrink it, towers/rooftops/binoculars extend it; zombie "seen" state feeds the later AI.
- Also: the first-person/third-person game is NOT fogged; this is RTS-view only. Map markers and the minimap respect the same mask.
- Later: scouts, flares, radio towers/drones reveal areas; save the explored mask per save.

### R1 addendum (Dec 18): user's reference and tech notes
- User likes the **Wartorn Tech "Volumetric Fog of War"** look (https://alexstachelek.artstation.com/projects/EzdEG2): fog that exists IN the scene, settles on the terrain, and lights shimmer inside it. Wants that vibe but matched to OUR low-poly art style, moody. Low-poly look: soft stylized mist, not photoreal; glowing lights (fires, windows, lamps) shimmering through the haze.
- Tech options for the RTS thread to prototype (cheap first): (a) ground-hugging mist layers (a few scrolling translucent noise planes/particles) masked by the reveal texture; (b) Godot 4 volumetric fog + FogVolume with a fog shader whose density is read from the reveal mask (Forward+ only, finite range, costly: use only near the RTS camera focus, or only on high graphics preset); (c) fake the glow: additive light halos/sprites on lamps and fires inside fog; (d) post-process pass sampling the reveal mask. Must degrade to (a) on Low preset and hold 60 FPS on a low-to-mid PC. Black fog alone looks cheap (Riot and others found this): keep colour, haze and light.
- Godot docs: https://docs.godotengine.org/en/4.6/tutorials/3d/volumetric_fog.html
- **R1 style update (user, Dec 18):** the fog should be **stylized low-poly, cartoonish**, not realistic mist: think chunky soft cartoon clouds like early Fortnite "Save the World" (the PvE mode). Moody but readable and pretty; chunky low-poly cloud puffs/banks that drift and part where units reveal the map; warm lights glow and shimmer through them. Realistic volumetric fog is a maybe for High preset only.

## S1 Playable 2D simulator for fast tactics/RTS tests (user idea, Dec 18)
Owner: Sandbox/Simulator thread (`brain/`). User wants a super simple 2D game that has ALL the functions and ALL the brains of the real game, to test tactics, RTS orders, factions and zombies fast, then port the winners into the Godot game. Today `brain/` is a headless sim with a replay viewer (needs, loot, personality, dialogue, no zombies/combat/RTS yet). Make it INTERACTIVE: a top-down 2D view where the user can select squad units (click/box), give orders (move, attack, hold, clear/loot/barricade a building per O1-O4), watch NPC/zombie brains (Z-brain steps in docs/zombie-brain.md), speed up time, and reset with seeds. Keep rules and numbers in data files (`brain/data/*.json`) so the Godot game reads the same data; Godot ports the logic from the spec.

## R2 Order preview and cover points, Men of War style (user, Dec 18)
Owner: RTS thread (godot/rts/), with Zombies/World for cover data later.
User reference: **Men of War: Assault Squad 2**. When you give a move order, the game shows **an outline of where each unit will stand, and where they will take cover**.
- **Move preview:** while the right-click is held (and after it), draw a ghost silhouette/outline of each selected unit at its destination in formation, with facing; thin path line along the route (dashed for queued moves, shift). Hold right-click and drag to set the facing direction (formation rotates).
- **Cover points:** the map marks cover spots (behind cars, walls, sandbags, corners, doorways, windows) as data (cover nodes with direction and low/high height). When the destination is near cover, units snap to the best cover spot facing the nearest threat, and the preview outline shows the crouched/covered pose at that exact spot. Show cover points as small shield icons when in order mode.
- **Behaviour:** units in cover crouch/lean, take less hit chance, peek to shoot; they leave cover when the player gives a new move; auto-pick another spot when the cover is destroyed or flanked.
- Data-driven: cover nodes baked from level props (cars, jersey barriers, low walls) into a cover table; tune accuracy/defence bonuses in .tres.
- After RTS attack/hold/attack-move. Also fits the simulator S1 later.

## R3 RTS fundamentals: commands, stances, formations, squad bar (user, Dec 18)
Owner: RTS thread (godot/rts/). Priority: right after "player selectable" and attack/hold/attack-move; before cover (R2) and fog (R1).
- **Commands (hotkeys + buttons):** move, attack, attack-move, hold, stop, **patrol** (set 2+ waypoints, shift-click to add, loops, engages on contact then resumes), **ambush** (squad holds fire and stays hidden in a spot, opens fire together when an enemy enters a chosen kill zone/range; or when the first unit fires), guard/follow a unit later. Orders are data (Command resources), queueable with Shift.
- **Stances (per unit/squad, shown on the bar):** aggressive (chases, fires at will), defensive (fires at will, returns to post), hold fire (never fires unless ordered; also the ambush pre-state), plus movement stance stand/crouch (prone later).
- **Formations:** line, column, wedge, circle/box (F cycles or buttons); spacing data in .tres.
- **Bottom UI bar** (appears when units are selected, art direction: moody/rough polyart style): left = **squad profile cards**, one per member: face portrait (render of the character's head via SubViewport, placeholder icon if not ready), name, **weapon-type icon** (melee, pistol, rifle, shotgun, sniper, later SMG/LMG/launcher; stable icon keys by weapon class from weapon stats data), **health bar**, ammo count, stance dot; click a card = select only that unit, shift-click = add/remove, double-click = centre camera on them, dead/downed cards grey out. Centre = command buttons (the commands above with hotkeys). Right = formation and stance toggles.
- Weapon class must come from weapon data (add a `class` field to weapon stats if missing): melee, pistol, rifle, shotgun, sniper.

## R4 Stealth mode and silent melee kills (user, Dec 18)
Owner: RTS thread (orders, stance), Zombies thread (noise/hearing hooks), Animation (crouch-walk/crawl, melee takedown clips).
- **Stealth stance** (extends R3 stances): unit or whole squad goes quiet: hold fire, crouch/crawl movement (slower), small noise radius, small visual profile (zombies see them from less far, esp. in the dark; light matters). Works with Ambush (R3).
- **Silent melee takedown:** a squad member with a melee weapon (knife, bat, axe, machete, crowbar) moves up to a zombie and kills it with one quiet strike, much less noise than a gun (data: noise per weapon class in the zombie sounds table, `docs/zombie-brain.md` step 1). Ranged units in the same squad stay on hold fire while melee units do the killing; optional order "Stealth attack" on a zombie (right-click with stealth stance on) sends the nearest melee unit; sneaking from behind = instant kill, from the front = struggle/noisy.
- **Zombie side:** noise from a kill is a small event (radius from the weapon class); zombies hear by distance and walls; a kill in view of another zombie may alert it; stealth vs sight in dark (night/light from zombie brain step 3).
- **Data:** per weapon `class` (melee/pistol/rifle/shotgun/sniper, see R3) + `noise` + `stealth_kill` flag in weapon .tres; stealth stance multipliers in a stance .tres.
- Animation needs: crouch walk/crawl (have Rifle_Crouch_Walk; need melee crouch and takedown clips: add to Mixamo list when started).
- **R4 note (user, Dec 18):** stealth squads must **use cover while moving**: pathing prefers routes along cover (walls, cars, building edges, shadows), moving cover to cover in short bounds, not walking as one tight group in the open; units stagger and spread (spacing from formation data), pause at cover spots, and avoid open ground and lit areas when stealthy. Needs the cover point data from R2.

## Bullet look (Dec 18, user playtest)
- **C3 Better bullets:** user says current tracers look fake. Rework in-flight look and impacts in `weapons/fx.gd`: hot-core streak with fading tail, ~1 in 4 rounds tracer, believable speed/length, per-surface impact sparks/dust/chips, short flash lights, cheap and pooled, Low/Med/High aware. Owner: Weapons thread. Sent Dec 18.

## Furnished interiors and looting buildings (Dec 18, user request, next after current batch)
- **I1 Furnished interiors:** fill Demo_City buildings with Synty furniture by room type (kitchen, bedroom, living room, bathroom, garage, shop shelves), solid and correctly scaled (ties to W2/W3). Room tags drive loot tables. Owner: World thread (new Interiors thread if usage allows).
- **I2 Lootable containers:** drawers, cabinets, fridge, shelves, lockers as smart objects (stand spot, open animation, loot table by room type and building tier; ties to E1/E2 and O3 animated looting). Player searches with a key; squad does it via O1–O4.
- Order: I1 first (furniture exists), then I2 on top.
- **C3 goal (user, Dec 18):** shooting a horde must feel SATISFYING, a dopamine hit per bullet: new tracer, impact sparks, blood spray, hit-marker tick + sound (stronger on headshot/kill), small kick, optional tiny hit-stop on headshot kills.

## Vault and climb over barriers (Dec 18, user request)
- **M1 Vault/climb:** player and squad climb over barricades, low walls, fences, cars and crates. Smart-object style: obstacle tagged with height class (low = vault, mid = climb, high = no); contact point + approach side in data; player presses interact near it, squad does it as part of pathing/orders (O1-O4). Needs clips: **no vault/climb clip yet.** Have only Synty jump clips (A_Jump_*, base locomotion pack). Mixamo to download (user, FBX Binary, Without Skin, 30 fps): "Climbing Up Wall", "Over Obstacle"/"Jump Over", "Standing Climb Up", "Running Jump", "Rifle Jump". Owner: Animation (clips + IK on hands) + World (tag obstacles) + RTS (squad pathing).

## Added Dec 18 evening (user asks, all to backlog)
- **C3 (updated):** bullets must be satisfying: new tracer (thin hot core, ~1 in 4 rounds), muzzle smoke gone in a fraction of a second (no lingering barrel smoke), spark + blood hit juice, hit-marker tick, headshot feedback. Weapons thread, in progress.
- **R5 RTS zombie markers:** red markers for ALL living zombies (from the horde manager list, every tier), smoke check marker count = living count. RTS thread, in progress.
- **A8 First-person viewmodel (plan B):** own Polygon arms on a separate near-field camera with its own FOV, same grip IK. Only if the user's screenshot of FP pass 2 still looks wrong. Do NOT import the CC0 "Low Poly FPS Rifle and Hands" pack (Animation thread's call: rigged to its own rifle).
- **M1 Vault/climb over barriers:** see section above; needs Mixamo clips (Climbing Up Wall, Over Obstacle, Standing Climb Up, Running Jump, Rifle Jump).
- **I1/I2 Furnished interiors and lootable containers:** see section above; World thread started I1.
- **Z-fix packed build check:** CI check on the PACKED Windows build (spawn zombies, assert visible mesh); Zombies thread, in progress.
- **S2 Simulator slice 2:** NPC training loop + feedback hooks + O1-O4 orders; on hold until usage allows. Perf fix done (cached map layer, capped canvas, x16 time cap).
- **L2 Public site address:** user to send the workers.dev address so it is recorded in docs.

## Asset deployment plan (Dec 19, user: "deploy more models from our assets to the game")
All in `synty/` (private). Placeholders first, stable art keys in `godot/core/art.gd`; new model need not in the packs -> `docs/asset-requests.md`.
- **A-Z Boss Zombies** (`boss-zombies-fbx`, ~20): the Brute (Z11) and other giants as rare/boss tiers; reuse the city_zombie.gd bone re-skin approach where rigs match. Owner: Zombies.
- **A-M Military pack** (`military-godot`): soldier characters as squad/faction skins (colours per faction), vehicles (Humvee/trucks/helicopter for later V-tasks), base gear and props. Owner: Squad/Animation for characters, World for vehicles/props.
- **A-G Weapon models:** Military gun meshes into the loadout (rifle, pistol, shotgun look-alikes, more later), attachment meshes from SM_Chr_Attach_* in City Zombies. Owner: Weapons.
- **A-W Military Warehouse** (`military-warehouse-fbx`): warehouse/storage interiors as lootable high-tier buildings (I1/I2 room types "warehouse", "armory"). Owner: World.
- **A-B Biomes:** Woodland Apocalypse Map + Alpine Mountain: forest/mountain regions outside the city (trees, rocks, terrain props), instanced/MultiMesh with visibility ranges. Owner: World (Flora).
- **A-A Animals:** SIMPLE Forest/Farm Animals zips: deer/boar/bear/fox/rabbit wildlife + farm animals; hunting (E7/E9). Owner: future Wildlife thread.
- **A-C More Town/Apocalypse props:** everything in the apocalypse-godot and town-godot packs not yet placed (cars, barricades, camps, signs) to make blocks varied and war-torn. Owner: World.
Rule: every added model runs through the potato rules (instancing, visibility ranges, tier LOD) and shows a screenshot.

## R6 Line move, Beyond All Reason style (user, Dec 19)
Owner: RTS thread (godot/rts/, order preview in rts/preview.gd).
- **Right-click drag draws a line.** Press RMB = line start, drag, release = line end. The selected units spread **evenly along that line**: with 2 units, one stands at the press point and one at the release point; with more, evenly spaced in between, ends included. User wants it exactly like this.
- Plain right-click with no drag stays a normal move (formation as now). Short drags under the existing click threshold count as a click.
- Order units along the line sensibly (each takes the nearest spot, no crossing paths). Facing: perpendicular to the line, toward the side the drag was made from (or enemy side if known). Keep G-cycle formations for the plain click.
- Show the line live while dragging, with ghost outlines at each spot (reuse R2 preview). Shift = queue. Works with attack-move (F + drag) and patrol points if simple.
- Conflict with R2: R2 already uses press-and-drag near cover = slide between cover spots, in the open = turn facing. Line move wins in the open when 2+ units are selected; with one unit selected keep the facing turn. Cover-slide when pressed near cover stays. RTS thread decides details and tells HQ.
- Needs a smoke check: 3 units, simulated drag, spots evenly spaced on the line and ends at press and release.

### R6 additions (user, Dec 19): cover by default, silhouette ghosts
Owner: RTS thread. Goal: Men of War Assault Squad 2 feel, together with the BAR line move.
- **Cover by default.** When a move order lands near cover (walls, low barriers, cars, building corners and doorways, crates), each unit snaps to the best nearby cover spot and takes cover there (crouch, face away from the threat or the way he dragged), without a special key. Works with the BAR line move: the line sets the spread, then each spot snaps to cover within a small radius if there is some. A modifier (for example Alt) or a setting turns snapping off for a precise move. Units take cover on arrival, not on the way.
- **The current cover is weak in play** (user: "really shit in the game"). RTS thread: look at it in the real game, fix what is off (snapping rarely triggers, wrong spots, units standing exposed), and report what was wrong.
- **Preview is a cylinder; should be a person.** The move/cover preview must show a cheap, quick **silhouette of the person** at each destination (flat-colour, semi-transparent body shape with a facing cue, crouched shape when the spot is cover), not a cylinder. Cheap: reuse the soldier mesh with an unshaded translucent material, or a simple pre-made silhouette mesh, no per-frame animation. Team colour tint, dashed path line stays.
- Add smoke checks: a move ordered next to a wall/car ends with the unit in a cover spot; the preview ghost is not a cylinder.

## M2 Map data, map generator, map editor (user, Dec 19)
Owner: World thread for the map format and generator; the editor tools need an owner (World first, or a new Editor thread if World is full).
User wants: Claude generates a giant map (eventually), and the user can go in and edit it, in-game or in a developer mode.
- **One map file is the centre of it.** The world is described by data (roads, blocks, buildings and their types, props with positions, biome regions, spawn points, loot containers), saved as a file in the repo (JSON or .tres, small and readable). The game loads it. The generator writes it. The editor edits it. Hand edits survive regeneration: edited things are marked "pinned" so a regenerate does not overwrite them.
- **Generator (step 1):** deterministic from a seed plus a few knobs (size, density, how much forest/mountain/city). Claude can write and improve the rules, run them headless, and look at a top-down screenshot. Starts with what World already builds, moved into data. Later: giant maps in chunks (streamed), biomes from the Woodland/Alpine packs.
- **Editor (step 2), developer mode:** a key (and a Debug-tab button) enters edit mode in the live game. Free camera, top-down option. Pick a prop/building from a palette, place, move, rotate, delete, duplicate; paint roads and biome regions; drop spawn points and loot containers; undo/redo; save and load map files; play-test from the cursor with one key. Grid snap, gizmo handles, selection box.
- **Potato rules still apply:** edits go through the same instancing and visibility ranges.
- Needs smoke checks: generate a map from a seed, load it, place and delete a prop through the editor code, save and reload gives the same map.
- First deliverable: World thread writes a short design note (map format, how the current city maps to it, what chunking looks like) in docs/ and tells HQ before building.

### M2 additions (user, Dec 19): Developer entry and "talk to Claude" while editing
Owner: Map Editor thread (session GZ · Godot · Map Editor), with UI for the menu button and Debugger for the Worker.
- **Main menu button "Developer"** opens the map editor directly (and pause menu / key too). No separate tool.
- **Talk to Claude while in the editor.** The user wants to build and adjust and ask Claude for changes as he is in it. Rules: the game must never hold a Claude/API key or GitHub token (same rule as bug reports). Plan, cheapest first:
  1. **"Ask Claude" box in the editor** (type, or Windows voice dictation Win+H): sends the request plus context (map file name, camera position, selected objects and their ids, a screenshot) through the same Cloudflare Worker route as bug reports into a request file/issue the Editor thread (and World) read. Claude edits the map data (add/move/regenerate region, pinned items untouched) and pushes; the editor has a **Reload map** button (and auto-reload when the file changes) so the change shows without restarting.
  2. **Notes pinned in the world:** the user drops a note marker at a spot ("make this a market street"); notes are saved with the map and listed for Claude.
  3. Live back-and-forth chat inside the game would need a paid API key and a Worker proxy (costs money outside the flat plan, the < $500 budget); only if the user asks for it later. Meanwhile the user can keep talking to HQ by voice while he edits.
- Smoke checks: Developer opens the editor headless, an Ask box submit writes a request with the selection ids.

### M3 Base templates and hand-built layouts in the editor (user, Dec 19)
Owner: Map Editor thread, after the core editor works; base-building rules from the Bases design (docs/colony-design.md).
- User wants to build the real bases and templates by hand in the editor: for example drop sandbags next to a watchtower, test how it looks and plays, adjust it. Also place things the way the player will build them in play: "this is where the planks go on this window when the player barricades it".
- **Templates (prefabs):** select a group of objects, save as a named template (watchtower with sandbag ring, barricaded house, camp, checkpoint). Place a template as one unit; edit it afterwards; templates are data files in the repo. The game's base building and the generator use the same templates, so what the user builds by hand is what the colony builder and the generated map use.
- **Build slots:** mark spots on a building or template as slots (window planks, door barricade, wall repair, sandbag line, turret mount) with the stage visuals: empty, planks half, planks full, broken. Editor can preview each stage with a slider. In play, a player/squad order (O3 barricade) fills the slots in that order.
- **Test in place:** one key drops the user into the layout in play mode (spawn a few zombies at set points) to see whether the defence works, then back to edit.
- Smoke checks: save and place a template, slot stage preview changes the model, a barricade order fills a slot.

## L1 In-game Update button, builds on "Dev loop" above (user, Dec 19)
Owner: UI thread (button, restart-and-resume), Godot tooling/CI (patch build and hosting). Priority: high; the user plays while threads push.
User wants: threads push edits and he gets them live, with an Update button in the game that updates quickly and puts him back where he was.
- **Patch file (.pck):** CI builds, on every green main, a small patch containing only changed game code and data (scripts, .tres, shaders, UI, tuning values, sounds we own) and **no Synty, Polyart or Sonniss files** (those are licensed and must never be public). Heavy art changes still need the full itch build.
- **Hosting:** the patch plus a tiny `latest.json` (version number, file name, hash) go to the existing Cloudflare site under an unlisted path. The game holds no keys. The itch builds stay as they are.
- **Game side:** at menu start and every few minutes, fetch `latest.json`; if newer than the running version show a toast "Update ready" and an **Update** button in the pause menu and main menu. Press it: auto-save, download the patch (checks the hash), place it where Godot loads extra packs at start (`load_resource_pack`), relaunch the game, skip the menu, load the save, unpause. Target: back in about 5-10 seconds, same position, health, inventory, time of day and weather.
- **Gap to close:** the save does not hold zombies, squad or bases yet; after an update they respawn. Extend save.gd for squad and base state when feasible, else tell the user.
- Fail safe: bad hash or failed download leaves the old game running with a toast; never replace the install in place.
- Smoke checks: patch loads headless, version compare, resume-after-update path restores position/hp.
- L2 (script/data hot reload without relaunch) stays later.

## A9 Animation intake: user uploads free Mixamo clips, we use every one (user, Dec 19)
Owner: Animation thread (godot/animation/). User downloads many free clips from Mixamo (never "Mocap Online") and uploads them; the goal is to use **every uploaded clip wherever it fits**, not leave clips unused.
- **How the user hands them over:** one folder of FBX files in Google Drive set to "Anyone with the link" (the same way as the Sonniss audio); HQ downloads with gdown into `godot/animation/src_mixamo/` (private repo; raw Mixamo files must not be redistributed or served on the public site; `.assetsignore` already hides the folder). Mixamo settings for the user: Format FBX Binary (.fbx), Skin "Without Skin", 30 fps, keep "In place" on for walking/running clips.
- **Intake tool:** one command runs bake_anims on every new FBX, names the clip from the file name, and writes a report: clip name, length, loops or not, root motion, and **which game role it was matched to** (see below) or "unused".
- **Role matching ("use everywhere"):** a table in clip_table.gd maps clip name patterns to roles per weapon class. Roles: idle, walk, run, sprint, crouch idle/walk, strafe L/R/back, turn, jump, aim, fire, recoil, reload (per class), draw/holster, melee swing/combo/takedown, hit reactions, deaths, knockdown, get up, vault/climb, loot/search/open door/hammer, carry, wounded walk, panic/flee, salute and command gestures (RTS squad barks), zombie-side moves. Weapon classes: rifle, pistol, shotgun, SMG, bolt rifle, revolver, melee, unarmed. A clip that fits several roles is used in all of them; a class with no clip falls back to rifle then code. Report anything uploaded that matches no role and propose a use.
- **Guns first:** per-class sets for pistol, shotgun, SMG, bolt/sniper, unarmed and melee: idle, walk, run, sprint, aim, fire, reload, draw, crouch, strafe, turn, death. Respect the per-clip "keep clip hands" flag so authored hand poses are not overridden by arm_ik.
- Smoke check: every clip in polygon_anims.res is either mapped to a role or listed in an explicit "unused" list with a reason.

### A9 additions (user, Dec 19): any movement animation, and idle behaviours for NPCs
- **Not only guns:** every kind of animation the user uploads (idles, sitting, leaning, talking, looking around, stretching, injured, drinking, working, dancing, fear, celebrations, crowd and zombie moves, anything) must get a use in the game.
- **Idle pool for NPCs:** a character who has been standing still for a while (squad members, colonists, guards, civilians) plays idle variations: random pick from the idle pool of their current state (relaxed, alert/armed, wounded, tired, afraid, bored, cold), with a random delay (about 8-30 s), no repeat twice in a row, blend in and out, interrupted instantly by orders, alerts or damage. Each uploaded idle is added to the pool of the states it fits (Animation decides from the clip name and look; report the choice).
- **General rule:** a new clip is never just stored. The intake report must say where the game now uses it; when no role exists yet (sitting, leaning, drinking, dancing), Animation adds the small behaviour that uses it (an "ambient action" table: state -> allowed clips -> trigger -> duration), keeping logic data-driven so the colony thread can later drive it from NPC needs (rest, boredom, social).
- Zombies get the same idea (idle shamble variants, look around, stagger) via the Zombies thread's tier rules; Animation provides the pool, Zombies decides use.

## I3 Buildings fully functional inside, plus looting (user, Dec 19: "get them all functional")
Owner: World thread (interiors, containers, doors), Loot & Economy rules in the Godot port (items, loot tables), Animation for loot clips (Actions.play loot_low/mid/high, search_body already exist).
Goal: every building the player or squad can see is usable inside, not just a shell.
- **Enter every building:** each building has a working door (open/close/lock/break, squad opens via Actions.play open_door), windows that can be climbed through or barricaded (ties to M3 slots), stairs between floors that units and zombies path on, roof access where there is a way up.
- **Furnished and solid:** I1 done for rooms by type; check the whole city, not only a few buildings: no empty shells, no props floating or blocking doorways, navmesh through every interior (nav bake includes interiors, doors, stairs).
- **Looting (I2):** drawers, cabinets, fridge, shelves, lockers, crates, bodies as smart objects: stand spot, open animation, loot table by room type and building tier, "searched" state, container UI (inv_ui.open_container), player key + squad orders (O1 clear/O2 loot). Loot goes to main.player_inv; later economy E1-E9 tables replace placeholders.
- **Indoor feel:** interior lights (lit rooms vs dark, flashlight), dust, sound inside vs outside, rain muffled (Atmosphere already handles roofs), zombies hiding inside (horde tiers) so buildings are risky to clear.
- **Tools to finish it:** a debug overlay (key) showing per-building status: door ok, stairs ok, nav ok, container count, loot tier; and a smoke check that walks a unit into 5 sample buildings and loots one container each.
- Order: audit all buildings with the overlay (list what is broken), fix doors/nav/stairs first, then I2 containers and loot tables, then indoor lights/sound.

## I4 Animated squad building orders: clear room by room, loot, barricade (user, Dec 19)
Owners: RTS thread (order logic, O1-O4 in godot/rts/), World (rooms, containers, window/door slots), Animation (clips via Actions.play and the A9 intake). Builds on O1-O4, I2/I3 and M3 slots.
User picture: select a squad, order "loot this building": they enter and clear it **room by room**, and it is all visibly animated.
- **Clear:** the squad stacks at the door, enters, and sweeps one room at a time (weapons up, units cover corners and angles, one checks closets), calls the room clear, then moves to the next. Zombies inside are fought as they appear; the order pauses for combat and resumes. Rooms come from the I1 room tags.
- **Loot:** once a room is clear, a unit is assigned to its containers: **runs to the drawer/cabinet/fridge, plays the open animation, shuffles through it (loot_low/mid/high clips), takes items, closes it**, then the next container. Others hold watch (guard doorways and windows). Loot goes into the shared inventory with the toasts already in place. Containers show opened/searched.
- **Barricade:** units walk to each window and door slot (M3 build slots), face it, **hammer planks on stage by stage** (hammer clip, planks appear step by step: empty, half, full), then move to the next opening.
- Rooms are done in a sensible order (near to far), the squad stays together enough to cover each other, nobody walks through walls, nobody loots while enemies are in the room.
- Every uploaded Mixamo clip that fits (open drawer, search, crouch-walk, door kick, hammering, room clearing, rifle sweep, kneel) must be used here via the A9 role table; missing clips fall back to the current Actions.play placeholders.
- Needs smoke checks: ordered squad clears a 3-room test building room by room (rooms marked clear in order), one unit loots a container (container flagged searched, items in inventory), barricade order raises a window slot to full.

## I5 Roofs fade away when your units are inside (user, Dec 19)
Owner: World thread (building roof parts and materials), RTS thread for the trigger and camera rule. No roof hiding exists in the Godot game yet (the old browser game had it).
- In the RTS view, when any of your units (squad, player) is inside a building, that building's **roof (and upper floors above them) turn transparent or fade out**, so you see the units and the rooms. When nobody is inside, the roof is back, fully solid. Smooth fade (about 0.3 s), per building, not global.
- Same for the player walking inside in third person from above; in first person the roof stays (you are under it).
- Needs the roof as a separable part of each building (split by height/material or a roof node list per building); use a dither/alpha fade shader on that part only, instanced and cheap (potato rules). Interiors must not render when seen from outside with the roof on.
- Optional later: setting "always hide roofs in RTS" and "see through walls toward selected unit".
- Smoke check: put a unit in a building, roof alpha goes to hidden within 1 s; remove it, roof returns.

## A10 Atmosphere pass 2: better fog and depth (user, Dec 19: "not sure I like it, we could do a lot better with the fog")
Owner: Atmosphere thread (godot/atmosphere/). Same art direction: artistic, moody, beautiful, not super realistic.
- **Fog first:** real depth and layers. Volumetric fog (Godot 4 volumetric fog, with a Low/Med/High setting and an off switch for potatoes), a low ground mist that pools in streets and around the canal/lake, light shafts through it, and tinted distance haze per time of day (cool blue-grey at dawn, warm gold at golden hour, teal-purple at night). Fog thicker in low areas and between buildings, thinner on roofs. Fog that reacts to weather (light fog banks in clear, heavy in the fog preset, rain mist).
- **Depth cues:** aerial perspective (far buildings fade to haze colour), silhouettes of far blocks, soft horizon.
- **Whole look check:** look at the real game from the player view and the RTS view at several times of day, list what feels flat or ugly (colour, contrast, grading, sky, ground) and fix the biggest ones. Take screenshots before and after, send them to HQ.
- Keep the frame cost low (potato rules): measure and report the cost per quality setting in docs/atmosphere-perf.md.

## A11 Easter egg: the rare tiny UFO (user, Dec 19)
Owner: Atmosphere thread, low priority, after A10. Very rarely (about once per few real-time hours of play, random, never twice in a row) a tiny UFO crosses the sky and is seen in RTS view (high camera). Subtle on purpose: small, fast, far away, a faint glow or a quick flicker of coloured lights, no sound or just the faintest hum, gone in 2-3 seconds, so the player doubts what they saw. Mostly at dusk and night; never in front of the camera's centre for long, never during combat popups. Debug-tab button to trigger it for testing, and a "Weird sky events" toggle (default on). Cost: one tiny mesh, nothing per frame when idle. Smoke check: the trigger runs without errors headless.

## I6 Roofs you can stand on, and doors that actually open (user, Dec 19)
Owner: World thread (buildings, nav), RTS thread (orders and the "send to roof" command), Animation (open door, climb clips). Part of I3.
- **Doors do nothing today:** the user tested the game: none of the doors open; there is no open/closed door. Fix first: every door is a real door object with open/closed (and locked, broken) state, player key + squad order (Actions.play open_door), collision and nav update when it opens, zombies open or break them, barricade slot (M3) on top. Check all building types in the packs, including double doors, garage doors and gates.
- **Units on roofs:** user wants to put people (squad snipers, guards, the player) on accessible roofs. Where the asset packs give a way up (stairs inside, exterior stairs, fire escapes, ladders, roof hatches, flat roofs reachable from a neighbour or a vault/climb link) mark it as a roof route, and make the roof walkable and in the navmesh. Today nav is only street level (nav.gd BOX stops at 3.5 m, "no roofs"), so this needs multi-level nav: a roof layer per building, linked to the ground by the stairs/ladder routes (use the nav_links vault/climb links for ladders and ledges).
- **Buildings that cannot take it get fixed:** audit which buildings have a flat or walkable roof, no parapet, no access, or colliders that block; add roof colliders, parapets/cover edges, access (a ladder or exterior stairs prop) where the pack building has none. The audit overlay (I3) shows per building: roof walkable yes/no, access yes/no, fixed yes/no.
- **RTS command:** select units, right-click a roof (or a "go to roof" button on the building menu): they path inside and up, or climb, and settle at roof edge cover spots; units on a roof get a height bonus to sight and shooting (data), zombies can't reach unless a ladder/pile exists (ties to Z17 corpse piles). Roofs fade when units are inside (I5) must also work for people standing on top (do not fade the roof they stand on).
- Smoke checks: a unit opens a door, the nav path changes; a unit ordered to a reachable roof gets there; unreachable roofs refuse with a message.

## B6 RTS base building: place a building, or convert an existing one (user, Dec 19) [PLANNED, NOT STARTED]
Status: user wants to do this right the first time. Waits until the building foundation is solid: I3-I6 (doors, interiors, roofs, containers), M2/M3 (map editor, templates, build slots) and the RTS cover/orders work. **Factions are shelved too** (user: "let it marinate"): no enemy or ally human factions until base building is mature. Owner when it starts: a new Bases thread (the old browser Bases thread is done/archived), with World and RTS.
Idea from the user (he remembers the browser version: HQ/FOB, workshop, blacksmith, barracks in a compound, "horrible" in function):
- **Build mode in the RTS view:** pick a building type from a bar (HQ/FOB, barracks, infirmary, blacksmith, workshop, kitchen, storage, watchtower, wall, gate...). A ghost of it follows the mouse; green where legal, red where not; rotate, snap to grid. Click to place; your squad walks there and **physically builds it** (animated: carrying, hammering, stage-by-stage construction using the M3 build slots/stages), cost taken from the shared inventory.
- **Convert an existing building:** drag the ghost **onto a building that already exists in the city** and it converts: the squad moves in and, over time, physically changes the building into a barracks, infirmary, blacksmith etc. (furniture swapped for the new template's interior, signs/props outside, doors and windows fortified, roof options). Conversion keeps the shell and replaces the inside with a saved **template** from the map editor (M3), so templates built by hand are the content.
- **Templates are the engine:** every base building type = a template (interior layout + exterior props + build slots + stats + staffing). Same files are used by the editor, the generator and RTS build mode.
- **Function, not just looks:** each building has a job (barracks = recruit/heal rest spots and squad slots; infirmary = healing; blacksmith/workshop = crafting; storage = shared inventory) tied to the economy (E-series) and colony needs, designed first, not bolted on. First step when it starts: a short design note and a one-building vertical slice (barracks) before the rest.
- **B6 note, one tool set (user, Dec 19):** the in-game base builder uses the **same placement tools as the map editor** (ghost, snap, rotate, move, delete, duplicate, undo, templates, build slots), just in the RTS view with costs, builders and build time added. Placing sandbags in game must feel exactly like placing them when building a template. So the Map Editor thread should write the placement tools as a reusable module (editor/placement.gd or similar) that the editor and the base builder both call, not as editor-only code. Also: the user will hand-tune each base building template (barracks, infirmary, blacksmith...) in the editor; conversions use his versions.

## M4 Launch world: one big map stitched from the asset-pack maps (user, Dec 19)
Owner: World thread (stitching, terrain, streaming) with Map Editor (tools) and Atmosphere (per-biome look). Builds on M2 (map data, generator, editor).
User idea: Synty sells ready-made maps per biome. Launch with **one massive map that webs those pack maps together**, or build a **generator that uses the packs' assets and map layouts** to make the world. Everything stays in one consistent look ("make sure it's all together in the themes").
- **Regions from pack maps (hand-stitched, best looks):** each pack map or biome becomes a **region chunk** placed on one big world grid: Apocalypse city (Demo_City), Town/suburbs, Woodland Apocalypse map, Alpine mountain, Prison map, Military warehouse/base area, Police Station/office/nightclub districts, later others. Between regions: **connector terrain**, roads, rivers, forests and ridges generated or hand-painted in the editor so edges blend (no hard seams), with travel routes between regions.
- **Generator layer (fills and varies):** the M2 generator fills connectors, adds props/clutter/loot per region theme, and can reroll side areas or make new random worlds from the same pack assets (seeded), keeping hand-placed regions pinned.
- **One theme:** only packs that fit (modern/post-apocalyptic, military, rural, mountain, urban). Leave fantasy, pirate, samurai, viking, sci-fi out unless the user decides otherwise. One grade, one fog/haze system (A10 distance fog), the same war-torn pass (rubble, wrecks, barricades, overgrowth) over every region so the packs read as one world.
- **Scale and performance (potato rules):** a giant world must stream: region chunks load/unload by distance (scene per chunk, visibility ranges, LOD, far impostors), navmesh baked per chunk with links between chunks, fog hides the draw distance (the user's fog-as-performance rule). Decide chunk size and world size in the design note (target: playable on low-end PCs; start with 3-4 regions joined, then grow).
- **Needs from earlier items:** map data format and chunking note from World (M2 design note), editor placement tools, region nav links, doors/interiors (I3), per-region spawns and loot tiers.
- **Order:** (1) World reports which pack maps we own and their sizes/scales/lighting (a table with a top-down screenshot each), (2) pick the first 3-4 regions and a world layout sketch (docs/world-layout.md) for the user to approve, (3) stitch + connectors + chunk streaming, (4) generator fills and variation. No code before the layout is approved.

## S1. Survival mode: lonely start, hard recruiting (DIRECTION ONLY, do not build yet)
User's words (Dec 19, relayed on call, confirmed "Yeah" in chat): finished-state survival mode where you spawn **alone**. Streets are mostly zombies, an NPC here and there, and **recruiting is hard**: every recruit should feel earned. It is lonely at the start. Factions stay in and around their own bases/neighbourhoods (not roaming the whole map); you may see small scouting or looting groups. Factions themselves are still shelved until base building matures.
Direction per thread (no work now, just design for it):
- Zombies: street density is high, few living people; hordes/zones matter more than NPC traffic.
- RTS: squad starts at one unit; recruiting is a trust/convince/rescue step (not a menu click); keep squad code fine with 1 unit.
- World: map data should carry faction turf zones (base + neighbourhood), scouting routes, rare lone-NPC spawn spots.
- Animation/UI: lone-survivor and wary-NPC idles, a recruit interaction prompt later.
- Loot/economy and Weapons: scarcity at the start.

### S1 note: zombie difficulty (user, Dec 19)
Zombies should be genuinely hard, not fodder. Final difficulty is decided together with melee and weapons: tune zombie health/speed/damage/numbers only once melee and the gun set are in, then balance them against each other. Until then build the spawning and keep the numbers in one data file so they are easy to change.

- **Zombie population and tuning (Zombies thread, Dec 19, built):** `enemies/population.gd` streams street zombies in and out around the player (spawn out of sight inside the fog, density per 48 m cell, wanderers and standing groups, cap per graphics preset, `horde(pos, count)` hook). **Difficulty tuning lives in ONE data file: `godot/enemies/zombie.tres`** (script `zombie_stats.gd`): health (`max_hp`), speed (`walk_speed`, `run_speed`, runner share/speed), damage (`attack_damage`, interval, range, wind-up), sight and hearing (`sight_range`, `sight_fov`, `sight_night`, noise radii in `sound_table.tres`), genes and mutant chances, and the population (`pop_cap`, `pop_density`, groups, wander share, ring radii). Make them harder there once melee and weapons are in.

## P-vault. Vault over barricades and fences (user, Dec 19)
Player (and squad) must be able to vault low obstacles: barricades, fences, low walls, cars' hoods where sensible. Check what works today (`player/vault.gd`, nav_links vault), find which obstacles are not vaultable, make fences/barricades/sandbags tagged vaultable (height limit, climb for tall ones), zombies can't vault the player's barricades the same way (their own rule). Owners: Animation (player vault), World (tags on fences/barricades, nav_links), RTS (squad vault).

## E-ammo. Ammo is rare at launch (user, Dec 19)
Ammo should be rare and hard to find at launch. Starting kit: little or none; loot tables weight ammo very low (food/medical/melee much more common); found in small amounts, by type and calibre; not sold/crafted early; melee is the default tool. Put ammo rates in the loot data file (one number per ammo type) so it can be tuned. Owners: World (loot tables/containers I2), Weapons (starting kit, ammo per mag, reload cost), Zombies (do not drop ammo).
Addendum (user): ammo is a very valuable resource, treat it like currency/the key scarce resource (high value in trade and economy, worth defending and risking for).

## C1. Creative mode on the main menu (user, Dec 19)
A "Creative mode" button on the home menu. Start with teams (squads), guns and **unlimited ammo**. Separate from survival (S1, E-ammo): no scarcity, no save-progress pressure. Minimum: pick team size/teams, all guns available, ammo and reload free, healing/god toggle optional, spawn zombies/units/items from the debug menu, access to map editor. Owners: UI (menu button, mode flag `GameMode.creative`), Weapons (unlimited ammo flag), RTS (start with squad/teams), Zombies (spawn controls). One shared flag so every thread can check it.

## Decision (user, Dec 20): keep first person
User chose to keep working on first person, third person (direct control) and RTS. No camera mode is dropped. Keep weapons/animation work camera-agnostic where possible (one weapon rig, one animation set) so each new gun or clip works in all views.

## S2. A fuck ton of zombies + permanent overcast (user, Dec 20)
**Zombie count:** the streets should hold a HUGE number of zombies, far more than we have now ("a fuck ton"). Not a low cap: design for hundreds in view and thousands in the world by making the cost per zombie tiny. Crowd tiers: NEAR (a few dozen, within ~30 m: full actor, AI, hit reactions, melee/shots), MID (hundreds: simple capsule/body, steering only, shared animation at low rate, no IK), FAR (thousands: MultiMesh instances with a vertex/GPU animation shader, no physics, no per-zombie script; a crowd manager moves them in flocks/flow along streets), and promotion/demotion between tiers as the camera/player approaches. Density map by zone (dense in the centre, thinner at edges, dead-end hordes). Counts per preset scale the numbers, but the default Medium is still a crowd.
**Overcast world:** the world is rainy/overcast ~90% of the time; that weather is the permanent fog, which sets view distance and the render/LOD cull, so we only ever render a small area at once. Clear days are rare events. Fog end must still let RTS see far enough to command squads (RTS fog end scales with camera height, already in).
Owners: Zombies (crowd manager + tiers), World (street flow paths/density map, culling), Atmosphere (weather weights 90% overcast/rain, fog as view limit), Weapons/RTS (hits on mid/far crowd via promotion).

## S3. Dynamic world runs on numbers (user, Dec 20)
"We're gonna have a dynamic world, so keep it running on numbers, not animations. Characters on the other side of the map aren't animated, but they still function in the economy." So: **simulation level of detail.** Everything in the world is a DATA RECORD first (id, type, faction, position/zone, state, health, inventory, job, goals, timers) in plain arrays/dictionaries (struct-of-arrays style), updated by cheap math on a slow tick (e.g. 1 tick per few seconds per zone, spread across frames). Nodes/meshes/animation/physics exist only for records near the player or camera and are created from the record when they come close (promotion) and written back to the record when they leave (demotion). Zones far away keep simulating on paper: crowds move between zones as numbers, factions scout/loot/trade/consume and produce, zombie hordes migrate, buildings get looted (container contents are data), economy (ammo, food, scrap) changes. Same rule for zombies, NPCs, squads, loot, bases. This is also what makes thousands of zombies cheap (S2).
Rules: one world-sim module owns the records (`sim/`), no per-record scripts; deterministic with a seed; save/load = the records; promotion/demotion hooks are the only link to nodes. Owners: HQ writes the design note first (docs/world-sim.md); then Zombies (crowd records), World (zones/containers as data), RTS (squads as records when far), later factions/economy.

## G1. Gear screen (paperdoll) — owner: UI (Characters/Weapons assist)
User, Dec 20 (typed): "Get it started." Classic looter pause-menu screen: your character in 3D, spin him with the mouse, inventory/backpack grid beside him, drag gear onto slots: helmet, armour/vest, outfit (top), pants, boots, backpack, primary gun, melee, sidearm. Equipped pieces show on the 3D model (Synty modular parts). Stats/weight panel. Works in survival and creative. Data-driven (items in .tres, slot names in one file). Perf: render the preview in a small SubViewport only while the screen is open. Step 1: screen + spin + slots + equip/unequip for guns and melee (ties to the melee-on-back job). Step 2: armour/clothing swapping on the model. Step 3: backpack size/weight. Missing assets go in docs/missing-assets.md.

## Design feel (user, Dec 20; DIRECTION ONLY, not a task, no parkour)
Squads move down the streets; no parkour. Ammo is scarce and costs something, so every street is a risk. Squads are mixed: e.g. 3 melee fighters + 2 gunners; you hand the gunners the ammo and spend it carefully while melee handles the rest. Keep this in mind for weapons, ammo and squad data; do not build it as a separate feature now.

## Progression vision + zone difficulty (user, Dec 20; DIRECTION ONLY, not built yet)
**Journey (the arc of one playthrough):**
1. Spawn alone in a small, easy starter town. Survive, loot, expand a little.
2. Explore to the next town or a city. Meet survivors, help them, bring them on to your team.
3. Find a city with a faction. Fight that faction. You build a base by now.
4. The military arrives: tanks, helicopters. Late-game war.
**Zone difficulty:** every part of the map has a difficulty level (entry/easy, mid, hard, late). Harder zones = more and tougher zombies, special zombies, better loot, factions/military. The better equipped your squad, the harder the zones you can enter. Spawn is always entry level. Data-driven (a difficulty value per world region/zone, ties to world_region objects and `docs/world-sim.md` zones); the stitched launch map (M4) should be laid out as a ramp from starter town outward.
**Loop:** ammo/food come from clearing houses (some ammo, some food per house); send melee crews to clear houses for ammo, you lose a few people, that is the risk; mixed melee + gun squads (see "Design feel").
**For the Steam page:** only step 1-2 are in the slice (small town, survivors, recruiting); faction, base war and the military are "coming soon". Owners later: World (zone data), Zombies (spawn by zone difficulty), RTS (recruit), Bases/Factions (shelved until base building matures), Vehicles/Air (military).

## M5. Geography editor + map stitching in the in-game editor (user, Dec 20: "move the mountains… add in the other maps so I can stitch together these maps real quick and make a giant map")
Owners: Map Editor (tools), World (map data, terrain/water as data, stitching rules). Builds on M2/M3/M4 and world_region objects (docs/world-layout.md, docs/map-editor.md).
- **Move geography:** mountains, hills, coast, lake, islands, big landmarks are all editable objects (select, move, rotate, scale, delete, duplicate), not baked into the level script. If the terrain is one baked mesh/heightmap today, split it into region/landmark objects first (the Alpine Mountain pack gives mountain meshes; the base terrain becomes a plate/heightmap the editor can reshape: raise/lower brush, flatten, smooth, water level).
- **Add the other maps:** a palette entry for every pack map (Woodland, Prison, Police Station, Construction, Nightclubs, Office, Military Warehouse, Town, Apocalypse, etc. + the current city) placed as a world_region (128 m grid, 90 degree turns, overlap flag). Drag them next to each other, edges snap, roads/nav link, region count/size shown; "Stitch" button builds one navmesh + zone data across them.
- **Giant map, cheap:** only regions near the player are loaded (streaming: load/unload by distance, far ones hidden or impostors), consistent with docs/world-sim.md and the performance rules. Save the stitched map as editor/maps/*.json; the game loads it at start (live.json today).
- **Difficulty ramp:** each region has a difficulty value and faction/turf marker (see "Progression vision"); the editor shows a heat overlay.
- Smoke: load a 3-region stitched map, player walks from one region to the next, nav connects, only near regions are loaded.

## Launch map: scale the backdrop out (post-Steam, for World · Regions; Map Editor, Dec 30)
The launch map is compressed into the sea disc (the outline of `SM_Env_SemiCircle_01`, saved in `godot/tests/world_disc.json`; the visible sea ends at about x = 740 east of the city). The strip east of the city is only about 400 m wide, so the 512 m Woodland region was dropped and the town, police yard and prison are squeezed in. To get a bigger playable map: scale the backdrop landmarks out about x2 in the draft (sea disc `SM_Env_SemiCircle_01` and `(1)`, the ring of mountains, `SM_Env_BackgroundCard_*`, the sky dome follows the camera) and re-tile the content. Needs: which landmark ids make the sea, ring and cards; that streaming, nav bounds and the world_bounds record still hold; a look review. `tests/run.sh launch` has an `outside_disc` row that must be re-based on the new outline (`tests/probe_disc.gd` writes it).
