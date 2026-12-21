# Ground Zero: guide for every Claude thread

Ground Zero (formerly Holdout) is a voxel zombie survival game. It starts as one survivor, as deep as Project Zomboid, and grows into a faction war: Kenshi-style colonies, a Bannerlord-style trade economy, and Men of War-style RTS command of huge armies.
- `docs/vision-notes.md` holds the design vision. Read it before you add a feature.
- `ROADMAP.md` lists the phases.
- `docs/colony-design.md` is the design for NPC minds, needs and emergent factions (Dec 18). The game starts on a clean slate with no pre-made factions; NPCs have needs, personalities and free will, and form factions on their own. Read it before touching NPCs, factions or colonists. Engine direction: Godot 4 (pending HQ's one-street test), so keep NPC logic data-driven.

This is a **browser prototype**: Three.js r128, plain JavaScript and no build step. It will move to a real engine later, so favour clear systems and data over engine tricks.

## How the code fits together

- `index.html` loads ordinary `<script>` files **in a fixed order** (see the bottom of it). They all share one global scope.
  - Every file starts with `'use strict';`.
  - A `const`, `let` or `function` defined at the top of one file is visible in every file loaded after it.
- **Load order matters.**
  - Code that runs at load time, outside a function, can only use things defined in files loaded *before* it.
  - Inside functions you can use anything, because those only run once everything has loaded.
  - If you add a file, add its `<script>` tag to `index.html` at the right place in the order.
- **No name clashes.** Every top-level name is global. Before adding one, search the whole repo for it.
  - Prefer one object per system, e.g. `const MARKET={...}`, over many loose functions.
- The game loop is `frame(dt)` in `core/main.js`. It calls:
  - `step` → `update(dt)` in `core/sim.js` for the simulation;
  - then drawing: `drawEnts`, `drawCrates`, `drawBases`, …
- Debug handle: open `index.html#debug` to get `window.__H`, which exposes internals for tests. Add what your tests need at the bottom of `core/main.js` (a one-line change; mention it when merging).

## Who owns what

Each thread works **only in its own folder**. `core/` is shared: keep changes there small, and list them in your merge summary.

| Thread | Folder | Scope |
|---|---|---|
| Foundation | `core/`, `index.html`, `tools/`, this file | Settings, shared data, renderer setup, entities, combat, movement, sim loop, input, HUD, scenarios |
| Characters | `characters/` | People and zombies (`people.js` poses them on the GPU and picks outfits; `voxman.js` is the retired voxel builder), animation, customization, squad loadouts |
| World | `world/` | Terrain, map, nature, city and buildings (`terrain.js` the land, lake and roads; `layout.js` the town plan and everything outdoors; `city.js` building models and collision; `voxels.js` the destructible voxel world; `render.js` post-processing and lighting; `flora.js` trees, bushes, grass and crops, instanced, with wind; `props.js` Quaternius street furniture and vehicles, instanced), navigation (`nav.js`) |
| Loot & Economy | `economy/` | Items, loot, workshops and production, regional markets, trade, the weapon editor. `colony.js` holds today's colonist jobs and hauling, `ledger.js` the colony screen, `crates.js` loot crates |
| Bases | `bases/` | Base layout, buildings you place (workshop, blacksmith, barracks…), defenses, templates |
| Animations | `anim/` | Clip library, retargeting onto the Polyart skeleton, blending, movement states for people, zombies and animals |
| Weapons | `weapons/` | Guns and melee: models (from `assets/quaternius/guns`, plus Claude-built), attachments, holding and firing, the weapon editor |
| Gear | `gear/` | Worn gear: vests, helmets, packs, pouches, clothing layers on the Polyart bodies |
| Asset Pipeline | `tools/gen3d/`, `assets/gen/`, `docs/asset-requests.md` | Turns requested objects into game models: style prompt → image (FLUX schnell) → 3D (Hunyuan3D-2 on the Runpod pod) → cleanup (decimate, flat shade, palette, real scale, pivot at base) → `assets/gen/<art key>.glb` |
| Command & AI | `command/` | NPC and faction AI (`ai.js`), orders and voice commands (`orders.js`), squads, RTS controls, the map view |

When a feature needs another thread's folder, add a small hook in your own code and describe the change you need in your merge summary. Don't rewrite their files.

## Shared data (the contracts between threads)

| What | Where | Shape |
|---|---|---|
| Entities | `ents` (`core/entities.js`), made by `spawn(zed,fac,x,z,o)` | Fields include `id, zed, fac, x, z, y, lv` (floor level), `hp, max, inv` (inventory), `home` (base), `order, tgt` |
| Player | `P` | |
| Colonists | `COL` | |
| Resources | `RES`, `RI`, `Z()` in `core/base.js` | `food, water, scrap, ammo, meds`; `Z()` makes an empty inventory. The Loot & Economy thread will grow this into a full item database. Keep `RES` working until every user of it is moved over. |
| Factions | `FAC` (`core/base.js`) | Reputation lives there. |
| Bases | `bases`, `newBase(x,z)`, `placeFac(b,type)` in `bases/bases.js` | Building types are `FT` in `core/base.js`. |
| Characters | `HUM.put(e,...)` draws a person, `HUM.look(e)` gives their outfit | |
| Global state | `S` | Clock, mode (`tps` or `rts`), speed. |
| Ground height | `groundY(x,z)`, `TER` in `world/terrain.js` | The land has hills. Stand anything outdoors on `groundY(x,z)`. The town, your start camp (0,0) and the faction camps are flat at y=0. `TER.wet(x,z)` is the lake; `TER.rough(x,z,r)` says how uneven a spot is. |
| Settings | `SET` | |

## Usage limit (the user's rule, Dec 18; replaces the $10 checkpoint)

The user is on a flat plan, so what matters is not hitting the plan's 5-hour usage limit, not total dollars.

- **Sonnet only.** Never switch a thread to Fable or Opus.
- **Per-task budget:** at the start of each task, call `get_session` (no id) and note `external_metadata.usage.cost_usd`. If a single task has used about **$5 more** than that (estimate of roughly 10-15% of a 5-hour window), **stop, push what is safe, and ask the user "This task has used about $X. Continue?"** Check about every 30 minutes.
- **Warning status:** if `external_metadata.rate_limit_info.status` is anything other than `allowed` (e.g. `allowed_warning`), stop at a safe point and tell the user the plan limit is close.
- Running totals from earlier tasks don't count; only the current task does.
- **User approval, Dec 18 18:50 UTC (the user's own words in HQ chat: "approve it. Let it keep on working"):** keep working at `allowed_warning` until the status is no longer `allowed` or `allowed_warning` (a real limit), or one task adds about $5. The 5-hour window resets at 20:20 UTC. This approval applies to this window only; after the reset, the rule above applies as written.
- **User answer, Dec 19 ~01:40 UTC (the user's own typed word in HQ chat: "contineu"), to the Animation thread's "$5 reached, Continue?":** yes, continue that one task (vault/climb, clip table, grip check). It does not lift the $5 rule for later tasks, and the rate-limit stop still applies.
- **User instruction, Dec 19 ~02:20 UTC (the user's own words in HQ chat: "let's just fucking push what we need to push and start working on what we need to start working on. Let's get all the threads working."):** every thread takes the next item HQ assigned it at that time (see its HQ message and docs/backlog.md); the $5 per-task checkpoint still applies to each task, and the rate-limit stop still applies.
- **User answer, Dec 19 ~21:40 UTC (the user's own typed words in HQ chat: "Yeah. Keep on going."), to the Animation thread's "$5 reached, continue?":** yes, continue that one task (wire the gun-class aim/reload/recoil clips and the strafe, turn, jump, vault, climb clip playback). Narrow to that task; the rate-limit stop still applies.
- **User answer, Dec 19 ~22:25 UTC (the user's own typed word in HQ chat: "Yeah."), to HQ's "Should Atmosphere keep going with the UFO and the flat RTS view?" after the $5 stop:** yes, Atmosphere continues that one task (A11 tiny UFO, RTS flat view/far ridges/water mist). Narrow to that task; the rate-limit stop still applies.
- **User answer, Dec 20 ~12:56 UTC (the user's own typed words in HQ chat: "Carry on."), to HQ's "Should the RTS thread keep going with the unit icons, the creative-mode teams and squads vaulting?" after the $5 stop:** yes, RTS continues that one batch (unit icons from ui/art/icons, creative-mode squads via GameMode, squads using vault/nav_links). Narrow to that batch; the rate-limit stop still applies. (The freehand drag/cover-ghost task is separate and was requested directly by the user.)

- **User instruction, Dec 20 ~17:00 UTC (the user's own typed words in HQ chat: "Take off the $5 budget. I don't care about the budget anymore."):** the per-task $5 checkpoint is lifted for every thread; do not stop to ask "Continue?" at $5. STILL IN FORCE: Sonnet only, and the rate-limit stop (if `external_metadata.rate_limit_info.status` is not `allowed`/`allowed_warning`, stop at a safe point and tell HQ), tests green before every push, performance rules. (Cost counters are frozen in some sessions, so this also removes the need to measure.)

## Engine: moving to Godot 4 (decided Dec 18)

- **The browser version (JavaScript/Three.js) is now the prototyping sandbox:** cheap place to try ideas (AI brains, colony, factions) before they go into Godot. Nothing is copied from it into Godot; only the lessons and designs move over.
- The game is being rebuilt in **Godot 4.6** in `godot/`, with the Synty packs in `synty/` (private, licensed: read `synty/README.md`). **Milestone 1** (thread **GZ · Engine · Godot POC**) is only: the map, one player in third and first person, a gun held properly with good animations and camera, and a couple of zombies. Built clean (see `docs/ARCHITECTURE.md`). If it works, each thread rebuilds its own part in Godot, in order: core and cameras, combat, world, characters and zombies, then the simulation.
- Until your thread's Godot turn comes, **plan only**: write how your part maps to Godot (nodes, scenes, data) in your section of `docs/threads.md`. Keep logic data-driven so it ports.

## Rule 1: placeholders only (decided Dec 17)

**Don't make anything look good. Make it work.** All final art comes later from asset packs and AI-generated models, so every thread builds **simple placeholders**: plain boxes, cylinders or the existing models, flat colours, a text label if that helps. Spend the effort on functionality: it does what it should, with no bugs, no glitches and good performance.

- **No art passes:** no modelling, texturing, lighting or visual polish, no screenshot-tweak loops. One screenshot to prove it works is enough.
- **Keep it swappable.** Every visual goes through one place, so the later asset pass is a data change, not a rewrite:
  - give each thing a stable art key (e.g. `'prop.crate'`, `'veh.pickup'`, `'gun.ak'`) and build its look in one function per system;
  - keep size, pivot (the base, at real-world scale), the attachment points (hand, muzzle, seat, door) and collision as data next to the key, separate from the mesh;
  - animation states are named (idle, walk, aim…) even if the placeholder just slides or bobs.
- When the real asset arrives, only the look function and the data for that key change.
- **Need a model?** Add a row to `docs/asset-requests.md` (art key, one object, real size). The Asset Pipeline thread makes it.

## Rules

- **Performance matters.** The user's browser lagged before.
  - The loop pauses when the tab is hidden or unfocused; keep it that way.
  - Stay inside the frame cap and the quality presets in `core/base.js`.
  - Use instancing for anything there are many of.
- **Art direction (v3, decided Dec 17): clean low-poly, POLYGON-style.** Flat-shaded, simple, readable models with muted, realistic colours; mood comes from lighting (golden hour by day; at night a teal-green sky, purple haze, low warm lights and dim neon). Realistic scale: doors, cars and furniture sized to real people.
  - **Assets: read `docs/assets.md` first.** Non-people come from Quaternius (`assets/quaternius/`); people and zombies are Polyart (`assets/polyart/`); anything missing, Claude builds in the same flat style. Never mix in other art styles.
  - Load models with `THREE.GLTFLoader` (`vendor/GLTFLoader.js`); use instancing for anything repeated. Preview a pack with `node tools/assetview/shot.js <folder> out.png`.
  - Voxels stay only under the hood for destruction; nothing should look blocky.
  - **Scale through detail levels:** full models up close, simpler ones in the middle distance, impostors from RTS height.
- Keep each commit small and working. Merge back to `main` often.
- Before every merge, run `node tools/smoke.js`. It must print `OK: no errors`.

## Working cheaply (the budget is tight; this matters)

- **One session per section, one task at a time.** Take one backlog item (`docs/backlog.md`), finish it, merge it, then stop and wait. The user types `/clear` before the next task, so don't rely on earlier conversation: what matters must be in the repo.
- **Don't explore.** The map of the code is above. Use `grep` to find what you need and read only those line ranges, never whole files; lines in this codebase are long and dense.
- **Plan briefly, then build.** For anything M-sized or bigger, state a short plan first and get a yes, so nothing gets rebuilt.
- **Test once at the end:**
  - run `node tools/smoke.js` once;
  - take at most one or two screenshots per task, to show the result;
  - no screenshot-tweak-screenshot loops.
- **No subagents.** Don't fan work out to other agents.
- **Keep replies short.** Report what changed and the test result in a few lines.

## Testing

| Command | What it does |
|---|---|
| `npm install` | One-time setup on a new machine. Also run `npx playwright install chromium` if Chromium is missing. |
| `node tools/smoke.js` | Loads the game, plays a bit, switches to RTS, loads the late game and reports errors. Writes a screenshot to `tools/smoke.png`. |
| `node tools/lineup.js tools/lineup` | One character of each faction plus a zombie, standing in the street. |
| `node tools/charview/shot.js "out.png@a=soldier&shirt=8a7a5a"` | Renders one outfit from three angles without the game (see the file for options). |

- To play on Windows, double-click `Play Ground Zero.bat`. Elsewhere: `node tools/serve.js`, then open http://localhost:8080 (models can't load from a plain file). Three.js and the loaders are in `vendor/`; no internet needed.
- Screenshots (`*.png`) are git-ignored.

## Known open issues

**Characters**
- The nearest detail level is heavy (about 75–93k triangles per person).

**World**
- The map is now natural: hills, a lake, fields, forests and one small town (about 27 buildings). Buildings can only stand on flat ground at y=0.
- Bullets and line of sight ignore hills for now.
- Loot crates (`economy/crates.js`, `drawCrates`) and base props (`bases/bases.js`) are still drawn at a fixed height, so on hills they sink into the ground. They should add `groundY(x,z)` to their y.

**Bases**
- A base is a claimed building (HQ) fortified to its own shape, inside a tiered compound wall; nearby houses can be converted (B). Yard buildings are still small and toy-like, costs are still scrap (waiting on E1 materials), and your people walk through walls (gates need `nav.js`).
- Hooks for other threads: `wallPt(b,i)` gives the repair spot for wall section i (`economy/colony.js` still uses the old circle angle); `BLD.spot(b,f,e)` gives a work spot in front of a yard building.

## Core files added (Dec 17)
- `core/fpgun.js`: first-person rifle viewmodel and aim-down-sights (RMB). First-person shots start at the camera and follow the crosshair (`core/sim.js`, `player()`). `SET.fp` is the default view; V toggles.
- `core/housemenu.js`: RTS building menu. Quick right-click = default order; hold = option list (loot, barricade, base/HQ, garrison; combat options only while hostiles are inside). `door.barr` / `win.barr` slow zombie breaking 5x.
- Settings (`SET`): `autoView` (bird's-eye inside buildings), `fp`, `fcol` (colony colour; `applyFacColour()` in `core/input.js`).

## Performance (standing)
Every thread follows docs/performance-rules.md from the start: budgets, tiering, pooling, merged meshes, timers instead of per-frame work. Record before/after in docs/optimization.md.

## Assets come from the asset packs (user, Dec 20)
"Every change in this game that requires assets should look for the assets in the asset packs on the Google Drive from here on out." So: before drawing, generating or substituting anything, look in synty/ (the packs mirrored from the Drive "Ground Zero" folder) and docs/asset-requests.md. If the asset is not in synty/, tell HQ: HQ pulls the pack from the Drive "Ground Zero" folder (only that folder) and commits it privately. Do not invent stand-ins unless HQ says the packs have nothing. Code-drawn placeholders are fine only as temporary stand-ins. ANYTHING missing (asset, model, sound, icon, font, animation) gets a row in the one shared list docs/missing-assets.md (kind, what, needed by, asked by, status, notes) instead of a silent substitute; models also go in docs/asset-requests.md and clips in docs/animation-wishlist.md. Applies to every thread (user, Dec 20).

## Reference skills (user, Dec 20)
`docs/reference-skills/` holds six outside guides the user chose (Steam publishing, FPS shooter, performance, headless testing, survival crafting, save systems). Read the one for your topic before you start work on it; see its README. They are reference only and never override this file.

## Notes index (user, Dec 20)
All notes and open user asks are tracked in `docs/INDEX.md`. When the user gives a new idea, HQ adds a row there in the same turn; when you finish something, tell HQ so the row flips to DONE. Read it before asking HQ what is pending.

## Repo visibility (user decision, Dec 20 ~20:38 UTC)
The user made the GroundZero repo PUBLIC (free GitHub Actions builds) after being warned twice that it holds Synty/Polyart files whose licences do not allow public sharing. His typed words: "I'm keeping it public". He owns the risk; do not nag or flip it. Still in force: never put secrets, tokens or API keys in the repo (HQ scanned: clean), game never holds a token, update patch (.pck) contains no Synty/Polyart/Sonniss/Mixamo (tests/patch_check.gd), and new raw paid-pack files should be added only when needed.

## Dev workflow
Test rules, file ownership and the Playtests folder: `docs/dev-workflow.md` (data-only pushes run the fast test; code runs the city smoke once before merging).

## Keep rolling (user, Dec 20 night, typed)
"Keep everything running for 30 minutes to an hour. If they hit a limit, just keep them rolling. I don't care if we hit our 5 hour limit." So: do not stop early because of the usage window and do not ask the user questions while he is away; keep working down your list. Because a hard limit can still cut a session off, commit and push green work to main every time something is finished (small steps), so nothing is lost. Never leave half-done work unpushed for long. Everything else in "Usage limit" (Sonnet only, tests green before every push) still holds.

## Look review (user, Dec 21)
The user found the melee-on-the-back "horrendous" after five passes called it done. Rule 1 (no art passes) is about not polishing art; it never excuses floating, clipping or obviously broken placement. Before you say a visible thing is done: render it from several angles (a contact sheet), LOOK at it, fix what is obviously wrong (floating parts, clipping through the body, sticking out, wrong scale), and send the sheet to the QA thread (session_01E8CLS13HQbkJpvb9y8yiYB; see `docs/design-qa-gate.md`, "Look review by QA"). Visible changes go to `main` only after QA says OK; nobody marks their own homework. HQ opens the sheet before telling the user "done". See `docs/investigation-back-sling-review.md`.

## Talking to the user (user, Dec 21, typed)
Say each status update ONCE. Do not repeat what he already knows (e.g. "the spawn bug is top priority", "main build check is due"). He said: "I know, you don't have to tell me. Stop saying that." Only speak when something is new, and answer exactly what he asked.
