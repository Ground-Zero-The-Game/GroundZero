# Ground Zero: notes index and open-asks tracker

**Start here.** Short "do next" list per thread: `work-queue.md`. Every note, design doc and open user ask is listed once, with owner and status. HQ keeps this current. Rule: any new idea from the user gets a row here in the same turn it is heard (so nothing falls through the cracks), and a thread that finishes something flips its row to DONE.

Status words: **NOW** (being built), **NEXT** (queued, has an owner), **DIRECTION** (vision only, do not build), **BLOCKED** (waiting on something), **DONE**.

## 1. Open asks (user, newest first)
| Ask | Where written | Owner | Status |
|---|---|---|---|
| God mode (player + squad invincible in editor/play-test; F11, Pause > Debug toggle, GOD MODE tag) | CLAUDE notes | Map Editor + UI | DONE |
| Procedural drag-to-build barricades (sandbags first; fences, wire, barriers, TRENCHES like Defilade later; trenches need World's terrain node) | `design-procedural-barricades.md`, backlog | Sandbags thread (`gz-sandbags`, tool + generator), RTS (in-game), Animation, World | NOW (own thread since Dec 20) |
| A12 Street-level heavy fog (to 1.8 m) that hides distance and saves performance (cull/tiers past the fog end) | `design-street-fog.md`, backlog A12 | Atmosphere (look), World (culling), Zombies (tiers) | NOW |
| Global-scale bases/factories, bridge/tunnel links, sea and ships (user sketch) | `design-global-bases.md`, `design-military-contact.md` | HQ (design), later World/RTS/Map Editor | DIRECTION |
| The globe: continents as generated maps, shipping between factory cities, regions as ~$5 DLC (8+ regions, 2-3 free); the globe is also the HOME MENU with pins and a news feed (cheap slice version possible) | `design-globe-dlc.md` | HQ (design), later World/Map Editor/UI/RTS | DIRECTION |
| Home menu as a 3D globe (turning globe, pins, news, menu buttons left; zoom to region, maps per region); slice version before Steam | `design-globe-dlc.md`, sketch in shots | **Menu thread (new, session_01E8CLRyCAtjFGjdfbk25uu5)** with UI + Atmosphere | NOW (slice) |
| Airport on the massive map (C-130 heavy planes, unlocks air cargo/drops; different from the carrier) | `design-global-bases.md` | HQ (design), later World/Map Editor | DIRECTION (art rows in missing-assets) |
| BH9 live region placement never spawned | `bug-hunt.md` | Map Editor | DONE (editor was not connected to World's change signal; smoke places wr.town live) |
| BH10 region load hitches 1.6-1.9 s | `bug-hunt.md` | World | DONE per Map Editor (f6e5f6da), to confirm |
| Smoke flake "navigation mesh not ready after 30 s" | `bug-hunt.md` | Map Editor | DONE (smoke.gd now waits real time, 60 s) |
| Jolt physics switch (`gz-jolt`) | `bug-hunt.md`, World notes | World | NEXT: Animation verified fast+city smoke and vault survey pass under Jolt; merge |
| **TOP PRIORITY (user, Dec 20 night): editor regions show real content (not a square) in the real build; land/geography to build and spawn on (land tiles, terrain brush, Extend land, spawn point marker); cursor visible; Ctrl+Z must not move camera** | `map-editor.md`, backlog FRONT OF THE LINE | Map Editor + World · Regions | NOW |
| Editor builds the launch map: move mountains, roads, regions that really spawn, saved map = game map | backlog "FRONT OF THE LINE", M5, `map-editor.md` | Map Editor + World | DONE for mountains, roads, launch map, Apocalypse + Town regions (screenshots in docs/shots/editor-*); NEXT region imports as REAL chunks placed inside the existing city map (user, Dec 20): Prison, Police Station, Woodland, Forest (Alpine = separate snow-biome map, one biome per map) (check whether Forest = Woodland or a separate pack); terrain brush (key 7) + difficulty heat overlay (H) DONE, not seen on screen; brush shows for real once World adds the terrain_cell node (contract in `map-editor.md`); water-level paint open |
| Mixamo pipeline: user rigs each character, downloads ~1000 clips Without Skin into Drive `Mixamo/` | `mixamo-intake.md`, `animation-intake.md` | Animation (plan done), user supplies files | BLOCKED on user files |
| Retarget/bending/sliding fixes | `animation-audit.md` | Animation | DONE, needs eyes in a build |
| Boss zombies get their own animations later | `zombie-horde.md`, backlog Special zombies | Zombies + Animation | DIRECTION |
| Military contact: Black Hawk drop, soldier favour, advisors, airstrikes | `design-military-contact.md` | HQ (later several) | DIRECTION |
| Zombie horde: variants, walk smooth, deaths, far hits, spawn spread, heights 1.73-1.88 m | backlog S2, `zombie-horde.md`, `bug-hunt.md` | Zombies | NOW |
| Weapons on body / melee / FP hands | `locked-weapons.md`, `animation-audit.md` | Weapons + Animation | DONE (back/thigh holster, grip, FP scale); user to judge |
| Live development: data reload, Update button, Ask-Claude box | `live-dev-plan.md`, `updates.md`, `debugger.md` | Map Editor, UI, HQ | L1 data reload DONE; updater BLOCKED on Cloudflare hosting |
| Cloudflare Worker + R2 (bug box, patches) | `debugger.md` | HQ/Debugger | BLOCKED: token in environment Network secrets, new session |
| GitHub Actions billing (builds stopped ~18:07 UTC Dec 20) | this file | User | DONE by making the repo public (user's decision, see CLAUDE.md); builds run again |
| Steam page + 10 day plan | `steam-page-plan.md` | All threads, HQ | NOW (D1-D10, Dec 21-30) |
| Gear screen (paperdoll) | backlog G1 | UI | steps 1-3 DONE (worn packs add slots/weight: backpack +8/+12 kg, big +16/+25); vest/pants/boots meshes open |
| Looting, buildings functional, doors, roofs | backlog I3, I4, I5, I6 | World + RTS | I5 DONE, I4 DONE (room-clear/loot on real containers and doors); I3/I6 doors/containers in bug list |
| Outposts, recruiting, survival start | backlog S1, `rts-men-of-war.md` | RTS | outpost claim/upgrade DONE, recruit vertical slice DONE (4 survivors, hold E, trust, beans, follow, save/load, smoke; `first-minute-flow.md`); dialogue box DONE (UI box, QA OK Dec 23; hold E opens it, "X joins you" + Let's go); open for World: real survivor spawn spots, survivor art; UI: box covers the speaker; S1 DIRECTION |
| RTS line-draw / cover-ghost polish | backlog R2, R6 | RTS | DONE (QA OK Dec 21): baked cover points (49k in city), animated ghost poses, line-drag feel. Open: selection feedback, move sounds (no sound hooks), real peek/lean + prone clips (wishlist) |
| RTS cover on every solid obstacle + animated ghost silhouettes + smoother command feel (user, Dec 21) | rts/cover_map.gd | RTS | DONE (QA OK) |
| Trailer shots needing a GPU (outpost radial, roofs in Forward+) | `steam-page-plan.md` | needs a session with a GPU (Map Editor capture helper F6/F7) | BLOCKED: no GPU in cloud |
| Progression vision + zone difficulty | backlog "Progression vision" | World | DIRECTION (slice = steps 1-2) |
| Design feel (no parkour, squads on foot, scarce ammo) | backlog "Design feel" | HQ | DIRECTION |
| Dense street crowds, crowd tiers, perf rules | backlog S2, `performance-rules.md`, `optimization.md` | Zombies + World | NOW |
| Reference skills (7 guides) | `reference-skills/README.md` | All | DONE (reference only) |
| Tiny UFO easter egg | backlog A11 | Atmosphere | DONE (Debug toggle + button) |
| Biome brush: paint City / Woodland / Alpine etc. and the generator fills it with pack pieces; same code = random map generator for "New random map" (user idea Dec 20) | `design-biome-brush.md` | World · Regions (recipes/generators), Map Editor (brush UI, paint mask), Menu later | NEXT (Woodland generator first) |
| Asset catalog: audit all packs, categorize everything (Buildings incl. complete Police Station prefabs, Building kit, Nature, Props...), search/favourites/thumbnails, one palette shared with the future in-game builder | `design-asset-catalog.md` | Editor · Polish (palette, catalog.json), World · Regions (building prefabs), Map Editor (snap/build-room) | NOW |
| Templates / POIs ("snapshots"): save a customized building (sandbags, watchtower, water tank, Red Cross flag = hospital, forge...) with thumbnail, category, tags, placement rules; the random generator places them as points of interest; later base effects + Arma-style missions | `design-templates-pois.md` | Map Editor (save/load, rules), Editor · Polish (library UX), World · Regions (generator), RTS (effects later) | NEXT (slice: save/reuse in editor + generator picks by rules) |
| Workbenches + production chains (Kenshi-style) and HQ desk with looting routes and loot parties | `design-workbenches-loot-parties.md` | RTS, Loot & Economy, UI, World · Systems, Animation | DIRECTION (slice later: HQ desk + one bench + one chain + send a party) |
| Editor polish: continuous QA + quality-of-life pass, AAA-quality editor (undo everywhere, tooltips, F1 cheat sheet, status bar, multi-select, palette search, autosave, no flicker, 60 fps); glitch log `docs/editor-glitches.md` | user order Dec 20 | Editor · Polish (new thread `gz-editor-polish`) | NOW (ongoing) |
| Faster dev flow: quick test for data-only pushes, file ownership, split Zombies/World into two threads, Playtests folder | `dev-workflow.md` | HQ | DONE Dec 20 (new threads: Zombies · Behaviour, World · Systems) |
| Body collision (soft separation, no physics; zombies vs zombies, player vs teammates, tiered, budgeted) | `design-body-collision.md` | Zombies · Spawning (grid + zombies), RTS (squad), Animation & Physics (player) | NEXT |
| Dogs: companion dogs and zombie dogs (user: definitely in the game) | `design-dogs.md` | Zombies, RTS, Animation, World | DIRECTION (after Steam slice; Quaternius Husky/ShibaInu/Wolf available) |
| Base building (B6), factions, vehicles, animals | backlog B6, `colony-design.md` | later | SHELVED |
| Recheck `player/vault.gd` probes under Jolt (hit order, normals) | this row | Animation | BLOCKED on World `gz-jolt` reaching main |
| UI done list: search/loot progress bar, Steam UI items (menu backdrop, F2 hide HUD, shots), Drive-pack restyle, save of looted containers + door states, Creative mode, accessibility (UI scale, colour-blind markers, sound captions) | backlog G1, I3, C1, `steam-page-plan.md` | UI | DONE |
| UI open: replace 7 code-drawn glyphs when a Drive pack has them (`missing-assets.md`); `slice_military.sh` owner = UI | `missing-assets.md` | UI | NEXT |
| Atmosphere done list: A10 fog, S2 grey world 90%, Steam capture moods and forked lightning, Particle FX review, Sonniss Drive picks, perf sweep, live reload of atmosphere.tres | backlog A10, S2 | Atmosphere | DONE |
| Atmosphere RTS ground mist (`rtsmist.gd`) + editor/regions bug hunt (BH9-11) | `bug-hunt.md` | Atmosphere | DONE |
| Atmosphere open: water mist/shoreline (needs POLYGON_Nature pulled), RTS ground-mist layer (with fog of war), photo mode (needs UI hook), wind sway (needs Flora/World to read `atmo_wind`), shader pre-warm unverified on a real GPU (needs user F3 reading) | backlog A10 | Atmosphere + UI + World | NEXT / BLOCKED on GPU |
| Animation done list: melee swing clips driving the weapon (both views), melee/unarmed own pose clips, thumb wrap + left arm on one-handed weapons, FP hand scale 65%, rifle on back + pistol on thigh, pistol draw/holster clips, Mixamo retarget fix, measured foot speed, recruit gestures, `tuning.json` | `animation-audit.md` | Animation | DONE (user to judge in a build) |
| CI Parse Error lines from Military Attachments; rifle FP walk/sprint hand off grip | `bug-hunt.md` | Animation | DONE (hand measured 0-2 cm; reopen only with a screenshot) |
| Bug lists | `bug-hunt.md` | all, Atmosphere hunts | NOW |

## 2. Document map
- **Master list and rules:** `backlog.md`, `threads.md` (who owns what), `../CLAUDE.md` (rules, budget, security).
- **Vision/design:** `vision-notes.md`, `colony-design.md`, `world-sim.md`, `world-layout.md`, `map-design.md`, `rts-men-of-war.md`, `zombie-brain.md`, `zombie-horde.md`, `design-military-contact.md`.
- **Engineering:** `ARCHITECTURE.md`, `performance-rules.md`, `optimization.md`, `atmosphere-perf.md`, `sim-to-godot.md`, `brain-*.md`.
- **Tools and live dev:** `map-editor.md`, `live-dev-plan.md`, `updates.md`, `debugger.md`, `runpod.md`, `reference-skills/`.
- **Assets:** `assets.md`, `asset-requests.md`, `missing-assets.md`, `animation-wishlist.md`, `animation-intake.md`, `mixamo-intake.md`, `animation-audit.md`, `drive-assets.md`, `audio-sources.md`, `vault-survey.md`.
- **Release:** `steam-page-plan.md`, `updates.md`, `bug-hunt.md`.
- **Pictures:** `shots/` (screenshots), `concepts/`.

## 3. Do-not-forget list (security and rules)
- No Synty, Polyart, Sonniss or raw Mixamo in the public patch/site (`tests/patch_check.gd`).
- Game never holds a GitHub token or Claude key; all through the Cloudflare Worker.
- Rule 1: placeholder + row in `asset-requests.md` / `missing-assets.md`.
- Sonnet only, tests green before push, performance rules.
- Only Ground Zero material; Drive: Ground Zero folder only.
| GZ · QA · Playthroughs thread (user "Yeah.", Dec 21) | Robot playthroughs, logic bug finder/fixer, docs/qa-findings.md | QA | RESUMED on request only (user "Yeah.", Dec 21): playthrough gate + look review of every visible change, see design-qa-gate.md |
| Visual references (user idea, Dec 21) | user gathers clips per feature: hordes first, RTS next; docs/references/README.md | HQ/user | WAITING on user |
| Horde snowball: roaming ball of zombies, joins zombies between it and you as it chases (user, Dec 21) | `design-horde-snowball.md` | Zombies · Spawning + Behaviour | DIRECTION, waiting on plan |
| QA playthrough as release gate: thread requests a run when ready, QA only tests and reports, thread fixes until PASS (user, Dec 21) | `design-qa-gate.md` | all threads + QA | DESIGNED, QA starts on first request |
| Art direction question: user says Polygon (Synty) looks cartoonish, "I like realism", low-key regrets the pack (Dec 21). Short term: cull comic zombie outfits (done via Behaviour). Long term: decide realistic vs low-poly | CLAUDE.md art direction v3 | HQ + user | OPEN, waiting on user |
| Pixel-art idea (user, Dec 21): 3D models with low-res pixel textures + realistic lighting (see references/base-vehicles) instead of Synty low poly; make assets with AI (Tripo etc.) in bulk; willing to take the loss on the pack cost. Needs a style test of ~10 assets before any decision (docs/asset-requests.md, Asset Pipeline) | references/base-vehicles | HQ + Asset Pipeline | OPEN, test first |
| Vehicles are a huge part of the game (user, Dec 21): strategic value like a horse to a knight; vehicle editor planned (slots: roof gun, armor, wheels, engine, body, cargo). Base building scale reference added | references/base-vehicles | HQ -> Vehicles/RTS later | NOTED, design doc pending |
| Zombie looks: grounded default pool, comic looks only in map zones (sparingly), "zombify" layer to turn any NPC into a zombie incl. runtime infection (user, Dec 21) | `design-zombie-looks.md` | Zombies · Behaviour (+ Map Editor zone field) | DIRECTION, sent to Behaviour |
| Look review rule + back-sling investigation (user, Dec 21) | `investigation-back-sling-review.md`, CLAUDE.md "Look review" | HQ + Animation + Weapons | DONE (rule), redo of the sling IN PROGRESS |
