# Kickoff messages for parallel threads

Open one Claude Code session per thread with the `Ground-Zero-The-Game/groundzero` repo selected, then paste its message.
- In cloud sessions on claude.ai/code, each session gets its own copy of the repo.
- On a desktop machine, use the desktop app or `claude --worktree <name>`.

Run 3 at a time: **Characters, World, Loot & Economy**. Start **Bases** and **Command & AI** after those have merged once.

---

## Thread map (Dec 17)

Sessions are named `GZ · <group> · <thread>` so they sort together. One session per thread; `/clear` between tasks.

| Group | Thread | Folder | State |
|---|---|---|---|
| HQ | Main: planning, assets, merges, status | docs, assets, this file | running |
| Art | Characters: bodies, looks, colours, detail levels | `characters/` | running |
| Art | **Animations**: clips, retargeting, blending, movement states | `anim/` | new |
| Art | Gear: vests, helmets, packs on the bodies | `gear/` | later |
| Combat | Weapons: guns, attachments, reload, loot guns | `weapons/` | running |
| Combat | Combat & Health: damage, wounds, healing, death | see its brief | later |
| World | World: map, town, interiors, nature | `world/` | running |
| Bases | Bases: takeover ladder, base buildings, defences | `bases/` | running |
| Economy | Loot: items, spawns, inventory | `economy/` | running |
| Systems | Core: camera, input, sim, settings | `core/` | running |
| Systems | Quality of Life: menus, loading screen, UI polish | `core/` (UI files) | running |
| Command | Command & AI: NPC brains, factions, RTS orders | `command/` | later |
| Brain | **Simulator** (was Brain; Justin Dec 18): the whole game as a headless 2D simulation, minds for NPCs and zombies, shared action API, genes, headless simulation lab. See `docs/colony-design.md` | `brain/` (new) | running (Dec 18): action API, survival needs, map and loot, batch lab, viewer built; see `docs/brain-foundation.md` |
| Colony | **Colony**: NPC needs, personality, free will, emergent factions. Design: `docs/colony-design.md` | design in `docs/`, code via `command/` and `economy/colony.js` | design done, build next |
| Story | Quests: set pieces, the train | `quests/` | later |

## Animations (new thread, folder `anim/`)

Read `CLAUDE.md` and `docs/assets.md` first. You own how every person and animal moves: the clip library (Polyart clips in `assets/polyart/`, the Universal Animation Library 1 and 2 in `assets/quaternius/animation-library*`), retargeting onto the Polyart skeleton, blending between clips, and the movement states (idle, walk, jog, sprint, crouch, aim, shoot, reload, hit, death, plus zombie shamble, lunge and attack). Characters (`characters/polyman.js`) has just retargeted crouch, aim, shoot, die and hit; start by reading that, take it over into `anim/`, and agree any hooks with Characters in your merge summary. Everything must stay instanced and smooth with hundreds of people on screen. First task: a short plan of the animation set and state machine; get a yes, then build.

## 1. Characters
> You're the **Characters** thread for Ground Zero. Read `CLAUDE.md` (especially **Art direction v2**) and `docs/vision-notes.md`. Work only in `characters/` (small hooks in `core/` are OK if listed when merging), on a branch named `characters`.
>
> Goals, in order:
> 1. Replace the voxel figurines with realistic-proportioned, smooth characters: survivors in hoodies, cargo pants and plate carriers, with helmets, big packs and rifles; soldiers; realistic zombies in torn clothes. Keep the GPU posing and animation in `people.js` and drive the new meshes with it.
> 2. Detail levels for scale: a full model up close, simpler ones in the middle distance, cheap impostors from RTS height. Hundreds of units must stay smooth.
> 3. Subtle team-coloured selection outlines and health bars for the RTS view.
> 4. Lay the groundwork for customization: per-person outfit, armor and weapon slots, plus quick squad-wide loadout presets.
>
> Check with `node tools/lineup.js`. Run `node tools/smoke.js` before every merge to main, and merge often.

## 2. World
> You're the **World** thread for Ground Zero. Read `CLAUDE.md` (especially **Art direction v2**) and `docs/vision-notes.md`. Work only in `world/` (small hooks in `core/` are OK if listed when merging), on a branch named `world`.
>
> Goals, in order:
> 1. Replace the big street-grid test map with a smaller natural map, DayZ in feel: rolling hills, a lake, forests and fields, and one small American town with roads that follow the land.
> 2. Realistic look, no visible voxels. Buildings render as real brick, siding, plaster and concrete, while the voxel grid stays underneath for destruction, which breaks walls into real chunks. Keep buildings enterable and navigation working.
> 3. Golden-hour cinematic lighting: haze, long shadows, warm grade.
> 4. War-torn details: damaged houses, rubble, craters, burnt cars, overgrowth, smoke.
> 5. Keep performance smooth, using the quality presets and frame cap.
>
> Run `node tools/smoke.js` before every merge to main, and merge often.

## 3. Loot & Economy
> You're the **Loot & Economy** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `economy/` (small hooks in `core/` are OK if listed when merging), on a branch named `economy`.
>
> Goals, in order:
> 1. An item database to replace the 5 basic resources. It should have categories (weapons, ammo, armor, clothing, tools, food, fuel, medical, materials) and old-world vs new-world items, with rarity, weight, value and region of origin (start with US items and leave room for Russia and others). Keep `RES`-based code working while you migrate it.
> 2. Loot: items spawn in buildings and crates and on the dead.
> 3. Workshops and production chains, e.g. a blacksmith turns scrap into knives and axes. NPC crafters make gear in bulk to arm colonists.
> 4. Bannerlord-style regional markets: every colony and settlement has its own supply, demand and prices that react to trade, so buying cheap in one place and selling high in another earns profit.
> 5. Later: a 3D weapon editor with attachments.
>
> Run `node tools/smoke.js` before every merge to main, and merge often.

## 4. Bases (start after the first merges)
> You're the **Bases** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `bases/`, on a branch named `bases`.
>
> Goals:
> 1. Replace the ring walls and box facilities with real, realistic-looking buildings you place (see Art direction v2): workshop, blacksmith, barracks, training ground, storage, beds, and walls and gates with defenses.
> 2. Placement UI with snapping and costs.
> 3. Reusable base templates for later in the game, so bases don't need to be hand-designed at scale.

## 5. Command & AI (start after the first merges)
> You're the **Command & AI** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `command/`, on a branch named `command`.
>
> Goals:
> 1. Squads with formations and orders.
> 2. Smarter NPC and faction AI (cover, guerrilla tactics, faction goals).
> 3. A map view for strategic control.
> 4. Scaling toward very large unit counts.

## Asset intake briefs (Dec 17, art direction v3)

Send each one to its thread when the user says go. Every thread first reads `CLAUDE.md` and `docs/assets.md`.

**Characters:** Put the Polyart people and zombies in the game, replacing the old characters (backlog C1 + C2), then mute their colours (C3). Bodies and clips are in `assets/polyart/`. Use the Universal Animation Library (`assets/quaternius/animation-library*`) for the clips Polyart lacks (crouch, aim, shoot, die), retargeted to the Polyart skeleton if feasible; say if it isn't. Keep hundreds of units smooth: share skeletons and animation, simple far detail levels. Plan first, get a yes.

**World:** Start using Quaternius models for the town. First task: replace the street furniture and props with `modular-streets`, `public-transport`, `cars`, and fill house interiors from `house-interior` and `furniture*` (also solves W3: make them solid). `ultimate-buildings` is for nicer neighbourhoods. Keep real scale (W2) and instance repeated models. Plan first, get a yes.

**Bases:** Furnish converted buildings and the HQ with `house-interior` and `furniture*` models that fit each role (bunks in the barracks, workbenches in the workshop, beds and cabinets in the infirmary). Replace the toy-like yard buildings with built-in-style models from those packs or Claude-built pieces in the same flat style. Plan first, get a yes.

**Loot & Economy (new session):** Turn loot into real items: an item list (E1, first pass) using `survival` and `food` models, shown in crates and as world pickups. Keep `RES` working. Plan first, get a yes.

**Weapons (new session, folder `weapons/`):** Put the `guns` pack in the game: a weapon list with real stats (damage, range, rate, mag), models held by characters, and attachments as separate parts (scopes, suppressors, grips) for the later weapon editor. Plan first, get a yes.

**Gear (new session, folder `gear/`):** Claude builds worn gear in the Quaternius/Polyart flat style: plate carrier, helmet, backpack, pouches. Use `survival`'s backpack as the style reference. Fit it to the Polyart male and female bones. Build one item, show one picture, get a yes, then the rest.

## Combat & Health (new thread, handed off from Weapons)
> You're the **Combat & Health** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work in a new folder `combat/` (small hooks in `core/combat.js` and `core/sim.js` are OK if listed when merging), on a branch named `combat`.
>
> Start here (handed off by the Weapons thread):
> 1. **NPC combat uses gun stats.** `fire(a,t,dmg,acc)` in `core/combat.js` still takes fixed damage and accuracy. Use `WEAP.of(e)` (`weapons/weapons.js`) for damage, range, fire rate, spread and pellets, and give NPCs magazines and reload like the player (`WEAP.canFire`, `WEAP.reload`, `e.mag`, `e.rel`; the player's ammo is the total `P.ammo`).
> 2. **Health:** wounds, bleeding, bandaging and medical items, armour absorbing damage (Gear thread supplies worn armour), and a proper death/downed state.
> 3. Later: morale, suppression, cover, friendly fire.
>
> What Weapons already provides: `WEAP.gunFor(e)` and `e.gun`/`e.att` loadouts by archetype, `WEAP.muzzle(e)` for flashes, `WEAP.onKill(t)` drops guns on death. Run `node tools/smoke.js` before every merge to main.

## Asset Pipeline (new thread, Dec 17; folders `tools/gen3d/`, `assets/gen/`)

**Goal:** an automated flow that turns the request list (`docs/asset-requests.md`) into game-ready low-poly models, so the art pass is a data swap (Rule 1 art keys).

**Flow:** request row → style prompt → image (FLUX.1-schnell, Apache 2.0, our fixed style) → 3D shape (Hunyuan3D-2mini turbo, shape only) → cleanup (decimate to a low-poly budget, flat shading, recolour to our palette, real-world scale from the row, pivot at the base, forward = +Z) → `assets/gen/<key>.glb` → status `done`.

**Known working on the pod (Dec 17):** RTX 4090, PyTorch image, CUDA 13.2 nvcc vs torch cu129 (so the texture rasterizer does NOT build; we don't need it). Pins that work: `transformers==4.49.0 diffusers==0.32.2 huggingface-hub==0.30.2 gradio==5.23.3 accelerate==1.4.0`. The Gradio web page loops on 307 behind the Runpod proxy, so use scripts, not the web UI. `/workspace/gen.py` turns every image in `/workspace/in` into a `.glb` (shape only).

**The user runs the pod by hand** (Runpod MCP and REST are blocked from cloud sessions). So everything on the pod must be **one paste-able command** and the results come back as downloads or an upload. Keep instructions short and plain; the user is not a developer.

**Steps:**
1. Write the style prompt from the art direction (`docs/assets.md`, art direction v3: clean low-poly, POLYGON-like but our own, chunkier Valheim-ish shapes, muted colours; one object, centred, plain light-grey background, 3/4 view, no text). Never use Synty or other studio images as input.
2. `tools/gen3d/batch.py`: reads a requests file, makes images with FLUX schnell, then models with Hunyuan, skips anything already made. One command on the pod.
3. `tools/gen3d/cleanup` (headless Blender or Python trimesh here in the cloud session): decimate, flat shade, palette, scale, pivot. Check results with `tools/assetview`.
4. Do the first 10 rows, show the user an assetview grid, then scale up.
5. Ask the other threads (through HQ) what objects they need; scan the code for art keys that have no model yet.

**Costs:** pod about $0.90/hour; remind the user to Stop it after every batch.

## How ideas reach threads (Dec 18)

The user gives every new idea to **HQ (Main)**. HQ writes it into `docs/backlog.md` (or the thread's design doc) under the owning thread, with the owner named, and pushes to `main`. Each thread reads its backlog section when it starts its next task. HQ messages a thread directly only when the idea changes work it is doing right now.

## Godot POC (new thread, Dec 18; folder `godot/`)

**Goal, as fast as possible:** one Godot 4.6 scene that answers "does it look and feel like a real game?" for the user. Not a port of the browser game.

**Scene:** the POLYGON Apocalypse demo downtown (`synty/apocalypse-godot/Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn`) with:
1. Golden-hour sun with soft shadows, SDFGI or baked light, volumetric fog, glow, a colour grade (look: the Synty trailers, Ebbtide, As One We Survive).
2. The player: a Synty character (City Zombies pack survivors, or Military soldier), walk/run/crouch, **third person over the shoulder** and **first person**, switch with V; a gun that fires (placeholder hit, muzzle flash, sound).
3. 20-40 zombies (City Zombies pack) that shamble toward you and die when shot. Animations: Synty/Mixamo/Quaternius UAL clips (we have UAL in `assets/quaternius/animation-library*`), retargeted.
4. Your 4-person squad in cover behind a car, shooting the zombies.
5. A high RTS camera toggle (Tab) to show the scene from above.

**Delivery (the user tests on Windows, not a developer):**
- A **GitHub Actions** workflow exports a **Windows .exe** (zip) on every push to `godot` paths; the user downloads it from the Actions run (the repo is private, so the build stays private). Do NOT put a Synty build on the public Cloudflare link.
- Also give the user one-line steps to open `godot/` in the Godot editor if they want.
- Screenshots in the cloud: Godot with `xvfb-run` and Mesa (`--rendering-driver opengl3`), or `--headless` for logic checks.

**Rules:** Rule 1 still applies to everything that is not Synty (placeholders). Keep systems data-driven (art keys, stats as data). Use only the Synty folders you need (the repo is about 1.5 GB). Brief, cheap, plan first in 5-8 lines.

### Godot POC: user concept (Dec 18, hand-drawn over a Demo_City screenshot)
Rooftop base: the squad stands on a roof shooting down at zombies in the street; a bridge links the roof to the next roof; an "H" helipad on the roof where a helicopter lands to drop off/pick up people and supplies. Not in Milestone 1. Keep the squad + RTS (Tab) code for it. Later: helicopter (Synty Military pack), bridge piece, roof spawn point for the squad.

## Godot · RTS (new thread, Dec 18; folder `godot/rts/`, branch `gz-rts`)
First slice: real RTS camera on the Tab view (pan, zoom, rotate), a squad of 4 survivors, click and box selection with team ring and health bar, move / attack / hold / attack-move orders as data-driven commands, auto-fire at zombies in range, navmesh pathfinding. Later: O1-O4 (clear, loot, barricade orders), rooftop base and helicopter, minimap, base-building. Session: GZ · Godot · RTS. Owner of idea routing: HQ.

## Menu · globe home menu (Dec 20; branch `gz-menu`; files `godot/ui/globe.gd`, `godot/ui/menu.gd`, `godot/ui/regions.json`)
- One screen, one state machine (`Globe.state`: HOME -> IN -> REGION -> OUT -> HOME). Menu words (left) fade with `globe.zoom`; Play / a pin turns and zooms the globe to a region; Back (or Esc) reverses it.
- Data: `ui/regions.json` (regions: pin lat/lon, free/paid, locked, news, areas with offsets, maps with size small/medium/huge, recipe). Hot reload through `main.data_reload` (watches `res://ui`). Every map button loads the starter map until the generator exists; `New random map` carries a visible, editable seed (signal `start_map(region, map, seed)`).
- Cost: 6 3D draw calls (planet 20k-face icosphere with relief, sea, cloud shell, cloud shards, atmosphere, route arcs; Low tier: 5k faces); pins/news are flat Controls. 3D code is `ui/globe_planet.gd` (shaders, mesh, data); the data grid is `ui/globe_data.json` (tools/make_globe_data.py). The game world 3D is off while the menu is up (`disable_3d`).
- Godot mapping later: same data, a `Control` scene with a SubViewport; the generator hooks in at `start_map`.
## Menu (new, Dec 20)
Session `GZ · Godot · Menu` (session_01E8CLRyCAtjFGjdfbk25uu5), branch `gz-menu`. Owns the home menu globe (`docs/design-globe-dlc.md`), `ui/regions.json`; works together with UI (menu files, Synty UI look) and Atmosphere (globe look, glow, clouds).
