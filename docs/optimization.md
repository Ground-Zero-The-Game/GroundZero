# Optimization pass (user, Dec 19: "this lagging is just horrendous, look at all optimizations")
Rule: measure before and after (draw calls, triangles, ms per frame via F3 / smoke profile), push to main only after smoke passes. No look change unless it is cheap to keep.

## World (biggest lever)
- Merge static meshes: building walls/props into few MultiMeshes or merged meshes per block; shared materials (fewer draw calls).
- Visibility ranges / LOD per object class using main.get_meta("fog_end"): small props vanish early (~40-60 m), buildings at fog end; HLOD or cheap far impostor boxes.
- Stream city in chunks (cells) around the camera; hide or free the rest.
- Occlusion culling (OccluderInstance3D on big buildings) for street views.
- Lights: no shadows on lamps/fires; max few real lights near camera, rest baked glow sprites; cap OmniLights.
- Interiors: only active/built when player or squad is near/inside.
- Colliders: simple shapes, none on tiny clutter; static bodies only where used.
## Atmosphere / Graphics presets
- Shadow distance and cascades per preset (Low 1 cascade, short distance), shadow atlas size, shadow off for small props.
- SSAO/SSIL/glow/god-rays only Medium+/High; resolution scale/FSR on Low; MSAA off, FXAA/TAA only.
- Particles: caps and distance cull; rain/dust only near camera.
## Zombies / NPCs / RTS
- Tiered AI: far = no AI tick, no animation, no physics; mid = low tick rate (4-10 Hz); near = full.
- Animation: no AnimationTree/IK/ambient pool updates when far or off-screen; arm IK only for visible armed units.
- Pathfinding: batch and throttle repaths, cache nav queries; vision/hearing queries on a timer not per frame.
- RTS: throttle fog of war update, previews, cover search, selection outlines; no per-frame allocations.
- Cap total spawned zombies per preset.
## Code hygiene (all)
- Nothing per-frame that can be on a timer or on change; no node-tree walks or get_nodes_in_group every frame; no per-frame string/Array/Dictionary allocations in hot loops; cache lookups; use signals.
- Map editor: no work while idle; gizmos on change only; no AI/fog/shadows while editing.
## Process
- Each thread: list top 3 costs found in your area, fix cheap ones, report in 3 lines, then add to the table below.
- HQ: after merges, run a frame-time capture and keep `docs/atmosphere-perf.md` current (real GPU numbers need the user's F3 readout).

## Measurements
- Dec 19 22:32 UTC, user's PC (specs unknown), F3: **25 FPS** (location/quality not given). Target: 60 FPS on Medium.

## World measurements (Dec 19, software GL, level only, draw calls / triangles at the start view)
- Before today's pass: 6,517 draws (with interiors, clutter), 7.5M tris.
- Fog-distance visibility ranges (main.get_meta("fog_end") + 40 m; land and mountains exempt): fog 130 vs 230: 4,751 vs 5,343 draws at the start view, long street 3,256 vs 4,360.
- Building box occluders (59) + viewport occlusion culling: start 5,343 -> 5,117, commercial 2,339 -> 1,930.
- Merge singles per material and 40 m chunk (`world/batch.gd _merge`): start 5,117 -> 2,933 draws (8.5M tris, +13%), long street 4,203 -> 2,658, town 2,546 -> 1,594. Interiors are drawn only within 14/22/35 m in game (not in this measurement).
- Zombie paths: `nav.next_point` now returns a clear straight line without a path query, shares a 2 ms/physics-frame budget, and reports `level.perf()` (nav ms/s, paths, clear, skipped) for F3.

## RTS thread: what was measured and fixed (Dec 19-20)
Headless CPU timings in the real city (ms per call, before -> after):
- `Cover.find` radius 7: 166 -> 3 (it called `nav.snap`, about 1 ms, for every grid point; now one ray per point and a snap only for hits). Radius 10: 355 -> 4 (coarser grid for wide searches).
- Right-click order preview (begin + update): 257 -> 13 (straight-line ray replaces a path query per formation spot; at most 2 route queries per update; update only when the mouse moved 0.4 m, 5 times a second).
- Fog of war mask update: 5.5 -> 1.2 (only the cells that changed are rewritten).
- Squad bar and hint text refresh: 5 times a second, not every frame; portraits refresh every 12-18 s (each is a full extra 3D render), staggered.
- Squad members animate at a lower rate with camera distance (20 Hz beyond 45 m, 8 Hz beyond 100 m); `live_units()` is scanned once per frame.
- Still open: 4 extra full skinned characters with IK in the world all the time (the squad). A squad of one or a "far squad" LOD would cut more; the shader fog costs fragment time on low GPUs (turn off with `rts.fog_enabled = false` on the Low preset).
Tool: a stress/bench script pattern is in the RTS thread's scratchpad; ask for it if needed.
- Dec 20 UI sweep (UI thread): measured HUD update 0.04 ms/frame with 256 zombies (before: zombie count every frame + string formats every frame; after: zombie count 4 Hz, labels rebuilt only when their numbers change, settings dictionary fetched once). Minimap: 1 s rebuild of a 66x66 mask (was 0.5 s, 110x110, RTS view only). Pause menu: slider drags no longer re-apply the graphics preset or walk the scene for lights (only graphics keys do). Update hashing runs on a WorkerThreadPool task. New smoke guard: tests/perf_budget.json (limits) + `_budget()` in tests/smoke.gd: city start view measured Dec 20: 1278 visible meshes, 1076 multimeshes (5571 instances), 8 lights (1 shadowed), 37.9k nodes; limits are ~15% above. Draw calls / triangles are checked too whenever a renderer reports them (windowed local run; headless reads 0).

## Map editor (editor/), Dec 20
- Idle: the editor node does no per-frame work when edit mode is off (`set_process(false)`); guarded by a smoke check.
- Editing: the cursor ray against the city runs only when the mouse or camera moved and a placing tool is on (was every frame); fog, SSAO/SSR/SSIL/glow, shadows, lamps and particles are off while editing and restored on leave; draw distance 3000 -> 700 m.
- Placed objects: visibility ranges (props 150 m, buildings 400 m), no shadows on props; a rebuild of a big map (over 300 objects) is spread over frames at 2 ms; roads and regions are redrawn once per change, not once per object. Smoke check builds 600 objects and requires that it takes more than one frame and still finishes.
- Not measured in ms: the container has no display. F3 in the editor shows the real numbers.
- RTS order ghosts: one merged low-poly body mesh per pose (stand, crouch, peek left/right; built once), one shared pulsing shader material, pooled MeshInstance3D capped at 24, no shadows; a ghost update moves and re-poses pooled nodes only (RTS thread, Dec 20).
- Dec 20 (World): physics queries cost 20-100x more in the city than in the flat level (ray 22.7 us vs 0.9, test_move 111 vs 10); Jolt Physics measures ray 3.9 us, overlap 4.6, test_move 69 (branch gz-jolt, blocked only by RTS vault/cover checks). Interiors stay visible for 90 frames at load (shader/material pre-warm); then 10/14/25 m ranges. Zones/streets/containers are data (world/zones.gd).
- Dec 20, Atmosphere (software renderer, 1280x720, street view facing the sun, frame ms as a fill-rate proxy; noise about +-30 ms): no rays 761 ms; screen-space god rays 14 taps 815 ms (+7%); 5 sun-shaft quads 792 ms (+4%, one run). Medium now uses 4 shaft quads (no fullscreen pass), High 10-tap screen pass + 5 shafts, Low none. Shader pre-warm: hidden effects are drawn once at load (tiny, before/after frame) so pipelines compile behind the loading screen. Flame/smoke FBX meshes (24/32 tris) were not swapped in: they save at most one particle system per fire (<=8 fires), not worth the animation work.

## World sim v1 (zombie records), Dec 20 (xvfb software GL, city, no real GPU)
- 780 records (30 per zone x density): sim 0.5 ms/frame average, 1.1 ms max, 40 actors (cap) near the player.
- 2312 records (90 per zone): sim 1.1 ms/frame average, but one frame at 32 ms (probably a promotion burst or the first draw set; to profile).
- 7000 records (270 per zone): not measured yet (the run timed out in software GL).
- Records without an actor are drawn as one MultiMesh per zone (no physics, no scripts); only the 40 nearest are full zombies.
### RTS roofs fade (I5)
`rts/roofs.gd`: a building is split once, on first use, into storey parts + roof by triangle height (shared vertex arrays). Scan 4 Hz over ~30 buildings (box test), tweens only on change; fading parts use transparent material copies, solid parts keep the opaque path. Needs `world/batch.gd` to keep whole buildings unmerged and `world/interiors.gd` to drop the duplicate building shell in each dressing group (it was drawn twice).
- Data hot reload (editor/data_reload.gd): dev builds only; one 1 Hz timer, 60 file-time checks per tick (about 0.1 ms), no per-frame work; release exports never start it.

## World: region load hitches (BH10, Dec 20)
Before: a city region stalled frames of 240 ms (instantiate + clean-up), 1,480 ms (batching) and 170 ms (navmesh parse), 1.9 s in all.
After: the scene is instantiated and stripped on a worker thread, `Batch` runs in 4 ms slices (`Batch.begin/step`, `run()` is the same work in one go), adding the nodes and the collider clean-up are separate frames. Worst frames: 56 / 33 / 75 / 174 ms (the navmesh parse, one main-thread call). `GZ_REGIONTIME=1` prints any region step over 20 ms.

## Physics bodies (World · Systems, Dec 21)
The city holds about 9900 CollisionObject3D at the end of the smoke (no single dominant source: props 180+, barricades 41, interior TVs 36, sidewalk corners 30, zombies and units ~70 each). The Jolt cap was 10240, so bodies silently failed to exist (the vault flake). Cap now 40960; the smoke prints `PHYSBODIES` and fails above `physics_bodies_max` (14000) in tests/perf_budget.json; tests/run.sh fails on any "Failed to create underlying Jolt Physics body". Next saving if needed: merge interior-prop and sidewalk colliders per building/tile into one body with several shapes.

## Bug recorder (Debugger, Dec 21)
Always-on rolling buffer (`ui/bug_report.gd`): 30 s of frames (a 640 px jpg every 0.5 s, 60 kept, about 2.5 MB) and 30 s of microphone (AudioEffectCapture on a silent bus, averaged 4:1 to mono 16-bit, a 0.66 MB ring). Per frame: drain the capture (about 750 samples at 60 fps, one add each) and, every 0.5 s, one viewport read-back + resize + jpg encode. NOT measured in ms: this container has no display or GPU (the read-back every 0.5 s is the part to watch). The recorder times itself: `state.json` of every report has `buffer.rec_ms_avg` and `rec_ms_max` (per-frame cost of recording), and the smoke test prints `BUGREC ... recorder cost`. If `rec_ms_max` is over 10 ms on a real machine, move the resize + jpg encode to a WorkerThreadPool task. The recording bus is -80 dB, so the microphone never plays in the game. It can be turned off in the pause menu's Debug tab (frees the buffers).

### RTS baked cover map (Dec 21)
`rts/cover_map.gd`: one pass over the level's static layer-1 colliders (3774 shapes in the city) gives 49,152 cover points (faces every 1.6 m plus corners, height class by shape height, cap 80 per 8 m cell, 0.7 m dedup) in 180 ms, built the first time the RTS view opens (`bake_cover`). `Cover.find` is now a spatial-hash lookup instead of ~150 ray probes (it was 3-13 ms per query). Spots are checked against the navmesh lazily, only when one is about to be chosen. Runtime bodies join with `CoverMap.add_body()`.
