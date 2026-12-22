# Work queue: what each thread does next (HQ, Dec 22)

One ordered list per thread, from the Steam 10-day plan (`steam-page-plan.md`, D1-2 freeze + fix, D3-4 zombies/animation/weapons), `INDEX.md` and the user's asks. Take #1, finish it, push small (tests green, QA look-review for anything visible), tell HQ, take #2. When your list is empty, ask HQ for more. `backlog.md` is the long master list; this file is the short "now".

Rules that apply to every item: perf rules, smoke green before push, QA OK before main for visible work, flaky checks are bugs, missing assets go in `missing-assets.md`, say each thing once.

## Zombies · Spawning
1. Confirm the safe start on EVERY path (menu Survival, menu Creative, Continue, editor Play): nothing within 40 m for 2 min. Smoke check per path. (User: it happened every time.)
2. Horde record + snowball plan (`design-horde-snowball.md`); no pop-in (nothing appears inside 45 m or in view).
3. Body overlap / step time; "no identical neighbours" via `random_zombie_key()`.
4. Crowd tiers (near/mid/far) for hundreds on screen from high view (`references/hordes`).
## Zombies · Behaviour
1. Bite infection timer (120-300 s) + dead-rise, zombify layer (show a frame to QA), zone look pools wiring.
2. Hit reactions by body part, napalm/burn via `Atmosphere.blaster.blasted`.
3. Surge/snowball behaviour once Spawning has the horde record; boss animations later.
## Animation & Physics
1. Corner peek/lean L/R, prone, crouch aim for pistol/unarmed (RTS ghosts need them); wishlist rows exist.
2. Lock the gun/melee clip set; hit/death clips for Zombies; recruit gestures.
3. Barricade-board-up (hammer planks) animation; user is hunting a clip, else build from existing.
## Weapons
1. Lock 3-4 guns + 4 melee; ammo scarcity numbers; weapon sounds (Sonniss).
2. Flaky: head-zone shot check, first-person hip grips (bugs, fix at the cause).
3. Napalm weapon later; NO auto-switch to crowbar.
## RTS
1. Selection feedback + move-order sounds (needs a small sound hook, ask UI/Atmosphere).
2. Outpost claim + recruit slice polish for the trailer; room-clear/loot jobs.
3. Vehicles design hand-off (later; HQ writes the design first).
## World · Regions
1. Region bounds/kill plane/nav extents from `world_bounds.rect`; terrain colour by `extra.surface`.
2. Woodland recipe JSON for the biome brush (Map Editor waits on it); Police/Prison buildings.
## World · Systems
1. Merge colliders (body census under budget), then doors that open, containers in houses, loot tables.
2. Keep `docs/flaky-checks.md` current; nav links.
## UI
1. Inventory/gear screen remaining (vest/pants/boots), search/loot progress.
2. Pause/Settings: recorder switch is in Debug; check F8 flow reads clearly; replace code-drawn glyphs when packs have them.
## Atmosphere
1. Rainy overcast capture-ready look (rain, fog, lamps, lightning) within perf; street fog A12 look.
2. Wind sway (needs World/Flora hook), shader prewarm check; lamp nits (reshoot close-up, faint fill on player).
## Menu
1. Round-2 nits: globe cropped at edges, region click-through, week-one news feed content; then Steam menu backdrop for capture.
## Map Editor
1. Biome brush UI (after World's recipe), zone look-pool field, capture helper (free camera, hide UI, screenshot key).
## Editor · Polish
1. Box select, tool highlight, glitch log burn-down (`editor-glitches.md`).
## Sandbags
1. Corner pieces/end caps, firing step, duckboards, trench on-screen check; then fences and wire.
## Debugger
1. Verify the F8 -> GitHub Reports flow end to end once the user adds `REPORTS_TOKEN`; triage routing to the owner threads.
2. Keep the recorder cost in budget (`docs/optimization.md`).
## QA
1. Look review of every visible change before main (on request); a full playthrough pass on the new build after each green main and report to HQ.
## HQ
Keep CI green, itch builds, INDEX current, art-direction decision (pixel-art style test), vehicle design doc, Steam page text/capture list.
