# Map editor (developer mode) - design note

Thread: GZ · Godot · Map Editor. Branch `gz-editor`, folder `godot/editor/`. Status: design, Dec 19.
The map format and generator belong to the World thread (M2 in `docs/backlog.md`). The editor does not define a format. It talks to the map only through the small interface below, so a different format only changes one adapter file.

## Interface the editor needs (`MapData`, owned by World)

The editor holds one `MapData` and never reads the file itself.

| Call | Meaning |
|---|---|
| `MapData.load(path) -> MapData`, `save(path)` | Text file in the repo (JSON or .tres). Saving twice in a row gives identical bytes (sorted keys, stable object order) so diffs stay small. |
| `objects: Array[Dictionary]` | Every placed thing. Fields the editor reads and writes: `id` (int, stable), `kind` (`prop`, `building`, `spawn`, `loot`, `road`, `region`), `art` (art key from `core/art.gd`, e.g. `prop.crate`), `pos` (Vector3), `yaw` (radians), `scale` (float), `pinned` (bool), plus free `extra: Dictionary` the editor passes through untouched. |
| `add(obj) -> id`, `remove(id)`, `get(id)`, `set(id, field, value)` | The only mutations. Each returns what is needed to undo. |
| `roads: Array` | Polylines `{id, width, pts: Array[Vector2], pinned}`. |
| `regions: Array` | Biome regions `{id, biome, pts: Array[Vector2] polygon, pinned}`. Painting = adding or editing a polygon. |
| `changed` signal | Fired after any mutation, so the world rebuilds just that object. |
| `world.spawn_object(obj) / free_object(id) / refresh_region(id)` | World-side hooks: build or free the node for one object through the normal instancing and visibility-range path (no per-edit full rebuild). |

Rules the editor follows:
- **Anything the user adds or changes by hand gets `pinned = true`.** A regenerate keeps pinned objects and replaces only unpinned ones. The editor shows pinned objects with a small amber marker and has a "pin / unpin" toggle.
- Ids never get reused, so undo and references (for example a spawn point pointing at a building) stay valid.
- Chunking: the editor only asks for objects near the camera (`objects_in(rect)`), so giant maps work later. Until World has chunks, it returns everything.

Until the World note is pushed, the editor ships with `editor/map_stub.gd`, a plain in-memory `MapData` with this exact interface and JSON save/load, so the tools and the smoke checks work today. When World's real `MapData` lands, the stub is deleted or becomes the adapter.

## UI plan

Enter/leave: action `edit_mode` (default **F10**, rebindable in `ui/keys.gd`) and a button in Pause > Debug ("Map editor"). The game is paused for the player and zombies while editing; the world keeps rendering.

Layout (all with `ui/theme.gd`):
- **Left:** palette. Tabs Props, Buildings, Spawns/Loot, Terrain. Each entry shows a thumbnail (a SubViewport render of the art key, cached) and a name; search box on top.
- **Top bar:** tool buttons (Select, Place, Road, Region), snap toggle and grid size (0.25 / 0.5 / 1 / 2 m), view toggle (free / top-down), Undo, Redo, Save, Load, Play from cursor.
- **Right:** inspector for the selection: position, yaw, scale, pinned, art key, extras.
- **Status line:** tool hint, cursor world position, object count, unsaved marker.

Camera: free fly (WASD, hold RMB to look, Shift fast, wheel = speed), top-down toggle (orthographic-like high camera, wheel zoom, MMB pan). Ground cursor comes from a ray against the world (`level.ground_at`).

Tools:
1. **Select:** click, shift-click add, drag a box. Gizmo handles on the selection: three coloured arrows (move on axis), a yaw ring (rotate), a small cube (scale). Plain drag on ground = move on the ground plane. Delete key deletes. Ctrl+D duplicates. Arrow keys nudge by the grid size.
2. **Place:** the chosen palette entry follows the cursor as a ghost; click places, the entry stays active; R rotates 15°, Esc leaves.
3. **Road:** click points, Enter finishes; width from the inspector; snaps to the end of another road.
4. **Region:** click a polygon, pick a biome in the palette, Enter finishes.
5. **Spawn / loot:** palette entries of kind `spawn` (player, zombie group, survivor) and `loot` (container type); shown as coloured markers (boxes, no art).
- **Grid snap** applies to position (and to yaw at 15° when Ctrl is held).
- **Undo / redo:** a command stack (`add`, `remove`, `set`, grouped moves). Ctrl+Z / Ctrl+Y. Every edit is a command, so tools stay tiny and tests can drive them.
- **Save / load:** Ctrl+S saves to the open map path, "Save as" and "Load" take a path in `res://maps/` (a file list, no OS dialog, so it works headless).
- **Play from cursor:** key **F9**: puts the player at the cursor, closes the editor, unpauses; F9 again (or F10) returns to the editor at the same camera. Edits are kept in memory in between; nothing is saved by playing.

Potato rules: edits spawn objects through the World hook (instanced, visibility ranges as in normal play). Gizmos and markers are a handful of primitive meshes. Thumbnails render once and cache to `user://editor_thumbs/`. Nothing runs when edit mode is off (the node is not in the tree).

## Files (godot/editor/)

| File | Job |
|---|---|
| `editor.gd` | Entry: toggles edit mode, owns camera, tools, UI. Added to `main.gd` with a one-line hook. |
| `commands.gd` | Undo/redo stack and command types. |
| `tools.gd` | Select, place, road, region tools (input to commands). |
| `gizmo.gd` | Move / rotate / scale handles. |
| `palette.gd` | Palette data (art keys by category) and thumbnails. |
| `map_stub.gd` | Temporary `MapData` until World's lands. |
| `editor_check.gd` | Smoke checks, called from `tests/smoke.gd`. |

## Smoke checks

1. Place a prop and delete it through editor code (command stack): count goes 0 → 1 → 0; undo/redo restores it.
2. Save and reload gives the same map (same objects, byte-identical second save).
3. Edit mode toggles on and off headless without errors, and the player state is the same after.
4. Pinned flag survives save/load and a stub "regenerate" keeps pinned objects.

## Shared-file changes (will be listed in the merge)

`ui/keys.gd`: actions `edit_mode`, `edit_play`. `ui/pause.gd`: Debug tab button (via the existing `add_section` hook, no edit needed). `main.gd`: one line to add the editor node. `tests/smoke.gd`: one call to `editor_check.gd`.

## Open questions for World

1. Format and path of the map file; whether `MapData` is a class I can call (and its name).
2. Object kinds list and the exact `art` key vocabulary (the palette is generated from it).
3. How the world builds one object at runtime (`spawn_object`), and whether Synty city buildings can be moved/deleted individually (today they are one scene).

## World regions (M4, Dec 20)
Object `kind: "world_region"`, `art: "wr.<name>"` (data table `Palette.REGIONS`: footprint size, colour, later the scene to stream). Placed, moved and turned as one unit: snaps to the 128 m world grid, turns in 90° steps, never scales, `extra.visible` hides it, the inspector shows overlaps with other regions. The editor draws one flat plate and one label per region (two draw calls however big the pack map is); it never loads the pack scene. The same object model carries world-sim zones, turf, scout routes and lone-NPC spots later (new `kind`s, points in `extra.pts`, painted with the road/region tools).

## Play-test, zones, routes (Dec 20)
- **Play here (F9):** drops the player at the cursor and spawns N test zombies (top bar spinner, default 6, 0 = none) 10-25 m around it; F9/F10 returns to the editor and removes exactly those zombies.
- **Zone (key 5), Route (key 6):** world-sim data (docs/world-sim.md). `kind:"zone"`, art `zone.density_low|density_high|turf|safe`, polygon in `extra.pts`, `extra.value` 0..1 (density/danger), `extra.faction`. `kind:"route"`, art `route.scout`, polyline in `extra.pts`, `extra.faction`. Lone-NPC spots are markers `spawn.lone_npc`. Value and faction come from the two inspector fields. All saved with the map like any object.
- **Slots:** the stage slider also recolours the preview (empty grey, half yellow, full green, broken red) from 4 shared materials.

## Hooking painted zones to world/zones.gd (for World)
`world/zones.gd` is a 64 m cell grid (`density`, `turf`). Painted `zone` polygons are the editor's authoring form: to apply one, take every cell whose centre is inside `extra.pts` and set `density = extra.value * 2` for `zone.density_*` or `turf = faction id of extra.faction` for `zone.turf`; `zone.safe` sets density 0. Scout routes (`route`) are polylines of [x,z] for the NPC job `scout`; `spawn.lone_npc` markers are lone-NPC spots. The editor never touches zones.gd.

## Capture helper (Steam page, Dec 20)
**F7** hides every UI layer (editor panels, HUD, menus that are showing) and F7 again restores exactly those; **F6** saves the current frame to `user://captures/shot_<time>.png` (full window resolution; set the window to 1920x1080 for store shots). Both work in the game and in edit mode. For a free-camera shot: F10 (edit mode), fly with WASD / hold RMB to look / T for top-down, F7, F6. The world is paused in edit mode, so this is for stills; for a moving shot use the normal camera with F7. Both keys are rebindable actions (`capture_hide_ui`, `capture_shot`).

## Free placement (Dec 20)
Objects now carry optional `pitch` and `roll` (radians, absent = 0) next to `yaw`; the node rotation is (pitch, yaw, roll), so fallen and leaning props work. Keys act on the selection, or on the ghost of the NEXT placement when nothing is selected (the ghost shows the orientation, height and size before you click): **Q/E** turn, **Z/X** lean forward/back, **C/V** roll, 15° steps, **Shift** = 1°; **Ctrl+wheel** turns; **Home** resets rotation (selection) or ghost; **PgUp/PgDn** height by the grid step (**Shift** 0.05 m), also the green gizmo arrow; **+/-** or **Ctrl+PgUp/PgDn** scale; **G** cycles the snap size, including off; the place tool stays active, and **Shift+drag** is a brush (one object per max(grid, 1 m)); **Ctrl+C / Ctrl+V** copy and paste (one undo step, rotation kept, pasted at the cursor). Regions still turn only in 90° steps.

## Geography and stitching (M5, Dec 20)
- **Geo adopt:** in the select tool, click a city mountain, rock, tree, prop or vehicle that has no map object on it: it becomes a `kind:"geo"` object (art `geo.<name>`, `extra.path` = its path under the city node, `extra.sv` its scale ratio). Adopting hides just that node's instance in the merged MultiMesh chunk and shows the original node again (collider included); move, turn (Q/E, Z/X, C/V), scale and lift it like any object. Delete or undo restores the original place and the merged instance. "Show / hide" hides it and switches its collider off. The override is saved in the map and re-applied after the city is merged (`geo.ready()`), and the navmesh gets `mark_dirty()` (throttled to 2 per second). Code: `editor/geo.gd`.
- **Pack maps as regions:** `wr.city`, `wr.apocalypse`, `wr.town`, `wr.prison`, `wr.police`, `wr.woodland`, `wr.construction`, `wr.nightclubs`, `wr.office`, `wr.warehouse` (+ blank, forest, alpine); sizes are guesses until measured (missing-assets.md). Regions snap to the 128 m grid, then flush to the side of a neighbour within 40 m (edge snapping) or line up with its centre or edge along the other axis.

## Roads and the launch map (Dec 20)
- **Road tool (key 3):** click points; they snap to the 5 m tile grid and to another road's end, bend or line within 10 m (junctions). The "lanes" spinner sets the width (default 2 lanes of 5 m plus a sidewalk tile each side); Enter lays it. `editor/roads.gd` turns the polyline into tile records (`SM_Env_Road_01..04`, `SM_Env_Sidewalk_Straight_01`) and draws them as 3 MultiMeshes per road. Click a road's line in the select tool to select it; moving it moves the whole line; Delete erases it; undo works. Bends and junction pieces are placeholders (tiles overlap); the tile orientation was set from the pack's measured footprint and has not been looked at on screen.
- **Launch map:** the saved map is `editor/maps/launch_map.json`; every game start loads it by itself (the old `live.json` is read if there is no launch map), so what you built is the world on New Game, and the data hot reload applies a changed file at once. The generated city stays as the fallback when the file is missing (it is the same city, with the map's overrides applied on top).
- **Smoke:** moved mountain + road + two regions, save, a fresh editor start loads them by itself and the mountain is in its new place; release puts it back.

### Road tiles: what is verified and what to look at by eye
Verified by the smoke test (no screenshot needed): the piece `SM_Env_Road_01` is a 5 m tile with its origin at a corner (x 0..5, z -5..0); the lane tiles of a 20 m, 2-lane road cover exactly 20 x 10 m centred on the line (so tiles meet edge to edge, no gaps or overlap along a straight road); tile counts per road match the plan.
Flip risks to report by eye: (1) the four lane pieces `SM_Env_Road_01..04` are chosen in a fixed mix; if one of them carries lane markings the lines may run across the road instead of along it (swap pieces in `Roads.LANE_PIECES`); (2) the sidewalk tile may have its kerb on the wrong side (`SM_Env_Sidewalk_Straight_01`, left side is turned 180 degrees: if the kerb faces away from the road flip `yaw + PI` in `Roads.tiles`); (3) bends and T junctions are overlapping tiles, no corner pieces yet; (4) tiles sit 2 cm above the ground chunks to avoid z-fighting.

## Regions that really load (Dec 20)
Placing `wr.apocalypse` (a second copy of the Apocalypse demo city) loads its real terrain, buildings, props and colliders at the region's place: threaded load with a loading state, batched with `world/batch.gd` like the main city, moves/turns/hides with the object, freed when the object is deleted (`editor/region_loader.gd`, which now calls World's `level.spawn_region / move_region / free_region / region_state`, including each region's own navmesh; the minimal local loader remains only as the fallback without a game level; the smoke test checks load, move, turn and free). NOT built for a region yet (World): zones and containers of pack-map regions, interiors. The other pack maps need importing into godot/ first (Town needs `Assets/Synty/PolygonTown` linked in `setup.sh`; Prison, Police, Woodland, Alpine, Construction, Nightclubs, Office, Warehouse are FBX-only); until then they stay plates. World's `spawn_region` replaces this loader when it exists.

## Self-check screenshots (Dec 20)
`godot/tests/editor_shots.gd` drives the real game under a software renderer and saves the editor's views, no GPU needed (about 5 minutes):
`xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --path godot -s res://tests/editor_shots.gd -- /tmp/editor_shots`
It lays a road, moves a mountain landmark (before/after), places a region plate and shows the editor UI. The current set is in `docs/shots/editor-*-dec20.webp` (compatibility renderer, so the look differs from the game's). What the shots found and fixed: the editor was not receiving change notifications on the shared map (no plates, no road tiles, no overlays), road tiles were white (the prefab keeps its materials as per-surface overrides), the game HUD showed through the editor panels, spinner labels were cut off.

## God mode (Dec 20)
`main.god_mode` (bool). While on, `player.damage()` and `squad.damage()` (so RTS units too) return before health changes: nobody on your side drops, dies or goes down; hits still play. It turns ON when the editor opens (F10) and stays on through an F9 play-test; leaving the editor for real puts it back to what it was. F11 (action `god_mode`, rebindable) and Pause > Debug "God mode" flip it; a small "GOD MODE" tag shows at the top of the screen. (F8 is the bug report and F2 the HUD hide, so it is F11.) Dev tool: always available in the itch dev build.

## Terrain brush and heat overlay (M5, Dec 20)
- **Terrain object:** `kind "terrain"`, art `terrain.cell`, pos = the cell centre on the 128 m grid, `extra {size 128, res 1, water -1000 (none), deleted, heights: 129x129 floats, row-major (z rows)}`. World renders it (their `terrain_cell.gd`: mesh, `HeightMapShape3D` collider on layer 1, hides the land plates under it, `nav.mark_dirty()`); until their node exists the editor draws a plain preview mesh of the cell (no collider).
- **Tool (key 7, "Terrain 7"):** modes raise / lower / flatten / smooth, radius and strength spinners in the top bar; LMB drag paints, Shift inverts raise/lower, flatten levels to the height under the first dab; **N** makes a flat cell under the cursor. A whole stroke is ONE undo step; during the stroke the editor calls `map_world.terrain_preview(id, heights, dirty_rect)` at most 15 times a second (World's fast path, falls back to the editor's own mesh), and writes `extra.heights` once on mouse-up. The brush maths is pure data in `editor/terrain_brush.gd` (tested without a renderer).
- **Heat overlay (key H / "Heat"):** region plates are tinted green (easy) to red (hard) from `extra.difficulty` (0..1, default 0.3; slider "Region difficulty" in the inspector) and zone outlines from `extra.value`. Overlay only, nothing in the map changes.
- Not done: water level painting (the `water` field is stored, no tool yet); the terrain brush has not been looked at on screen.

## Land to build on, regions that show their content, cursor, camera keys (Dec 20)
- **Land (palette "Land"):** `land.grass / dirt / sand / rock` place a flat, walkable terrain cell (World's terrain_cell: mesh + collider on layer 1 + navmesh bake) in the 128 m cell under the cursor; the ghost snaps to the grid so tiles meet edge to edge; clicking an existing tile changes its ground type (`extra.surface`; World colours by it). Key 7 (terrain brush) raises hills and digs valleys on a tile; **Extend N/E/S/W** (right panel) adds the neighbouring tile of the selection / screen centre. Everything placed this way is ground the player, zombies and nav use, and F9 (play from cursor) works on it.
- **Spawn marker:** palette Markers > `spawn.player`. `level.player_start()` uses the first one in the map, so New Game starts there. (`spawn.zombie`, `spawn.survivor` are markers for the generator/sim.)
- **Regions show what they are:** while loading, a solid translucent plate with "loading..."; once World reports it ready the plate becomes an outline only (the real terrain, buildings and props are there); a region World cannot build shows the outline and "PLACEHOLDER: no map scene imported yet"; a failed load says so. The load path is checked in the EXPORTED pack by `tests/packed_regions.gd` (city, town, prison all ready).
- **Cursor:** the editor draws its own arrow on the top layer and keeps the OS cursor hidden (forced every frame), so it cannot go missing in an export. **Camera:** WASD fly, **Space or R up, F down**; Ctrl is only for shortcuts (Ctrl+Z used to drop the camera).
- **Map edge:** "Show map edge" (orange rectangle round the land), "Hide edge pictures" (the backdrops at the end of the land, one undo step), "Extend N/E/S/W".

## Painted ground layers (Dec 21)
Terrain cells carry `extra.splat_b64`: base64 of 64 x 64 texels x 4 layers (grass, dirt, sand, rock) = 16384 bytes, row-major (z rows), one byte per layer, the four bytes of a texel sum to 255 (2 m per texel on a 128 m cell); absent = the whole cell is `extra.surface`. The layer colours are the Synty atlas colours of the pack's own ground pieces (`SM_Generic_Ground_01` #656f45, `SM_Env_Dirt_Flat_01` #686050, `SM_Env_Beach_01` #ad9a84, `SM_Env_Rock_01` #5a5d5a, the average of the pieces' UVs in `PolygonApocalypse_01_A`): nothing invented; snow and mud wait for the Alpine and Woodland packs (missing-assets.md). Brush mode **paint** (key 7, mode list; layer picker with swatches; radius, strength 0..1; Shift erases); one undo step per stroke; live preview through World's `terrain_paint_preview(id, splat, texel rect)` when it exists, else the editor's own vertex-coloured mesh; `extra.surface` follows the dominant layer. World renders the splat with one shader (their side).

## World bounds (Dec 21)
Right panel: "Bounds" = city edge / grow with land / unlimited, plus "Remove all backdrops". Stored as one `world_bounds` object `{mode, rect:[x0,z0,x1,z1]}`; `rect` is derived (land + regions) and kept fresh by the editor. World reads `rect` for kill plane, nav extents and camera far. Unlimited = rect of ±1e6 and backdrops hidden. Shot of a placed Town region: `docs/shots/editor-town-region-dec21.webp`.

## Zone look pool (Dec 22)
Right panel dropdown "look pool": default grounded looks or a pool from `CityZombie.ZONE_POOLS` (now `oddballs`). Stored as `extra.look_pool` ("" = default) on new and selected zones. Zombies · Behaviour reads it when spawning inside a zone via `CityZombie.pool(name)`.

## Biome brush (Dec 22)
Tool 9 ("Biome"): pick a recipe from `world/recipes/*.json`, set patch radius and density, drag to paint round patches; Shift+drag erases patches under the brush; one undo step per stroke. "Show trees" scatters a live preview (`KitRegion.scatter`, preview only, not saved).
Data: one object per patch `{kind:"biome", art:"biome.<recipe>", pos, extra:{recipe, r, density, seed}}` (`editor/biome_brush.gd`). **World hook:** for each recipe, gather its patches (`BiomeBrush.patches_of(map, recipe)`) and call `KitRegion.scatter(ctx, bounding_rect, recipe, seed, BiomeBrush.density_fn(patches), height_fn)`; density is 0..density with the outer 30% of each patch fading out, overlaps take the max.

## New random map (Dec 23)
Top bar: seed box + "New random map" (`editor/random_map.gd`). Replaces every biome patch, road and world region with a layout generated from the seed: region slots on the 128 m grid (town, prison, police, woodland; no overlap), roads joining them nearest-first with one elbow, and recipe patches over the rest where a noise field allows. Same seed = same layout; the whole change is one undo step. Terrain cells, props and zones are left alone. Smoke checks richness, determinism and undo.

## Template library: save + place (Dec 23)
Right panel: category dropdown + tags box next to "Save selection as template". A template file (`editor/templates/<name>.json`) is now `{name, category, tags, footprint:[w,d], objects:[{...,off}], rules:{}, effects:[]}`; `rules` (POI placement rules) and `effects` (gameplay link) are open for the next steps in `docs/design-templates-pois.md`. The Templates palette shows an auto-rendered picture of the whole group (redrawn on re-save). Not yet: rules fields, random slots, generator placement. Check: `tests/template_shot.gd`.

## Template rules and POIs in the random map (Dec 23)
Right panel "Placement rules": count min/max per map, min distance from roads, min distance between POIs, slope limit, and "only inside regions" (art keys such as `wr.town`). Saved in the template as
`rules: {biomes:["temperate"], regions:[...], min_road_dist:m, count:[min,max], slope_max_deg:deg, min_poi_dist:m}`.
"New random map" (`editor/random_map.gd`) places every template that has rules, `count` times (seeded, random 90° yaw), outside regions unless `regions` lists one, away from roads and other POIs. `slope_max_deg` is for the game/World's own placement (the generator has no terrain). Format for World · Regions: read `editor/templates/<name>.json`, objects carry `off` offsets from the template centre, `footprint` is [w,d] metres.

## Variant slots (Dec 23)
Type a group name into "variant group" (right panel, Enter) with objects selected: they get `extra.variant = "<group>"`. Objects sharing a group are alternatives; each template placement (and each POI in the random map) keeps exactly ONE per group, picked by the map seed. Objects without a group are always placed. The choice is made in `Placement.template_cmds(t, pos, yaw, out, rng)`; World reading template files should do the same (group by `extra.variant`, pick one).

## Play from here, zone fields, legend (Dec 23)
- Top bar: **Play at spawn** (selected spawn marker, else the map's `spawn.player`, else the cursor), **Play from view** (ground at the screen centre), **Play here (F9)** (cursor). All three use the same safe start: test zombies 50-90 m away, none within 45 m; F9/F10 returns and removes them. Smoke checks the marker start and the 45 m rule.
- Zones carry `extra.value`, `faction`, `look_pool` and now `surface` (none/grass/dirt/sand/rock; World reads it, the editor stores it). The right panel dropdowns follow the selected zone and the info text lists its fields. World's bounds stay in the Bounds dropdown.
- **Legend** button: colour, name and count of each zone type, the look pools, and the heat key.

## Launch map draft (Dec 23)
`tests/build_launch_map.gd` builds the launch map with the editor's own tools and saves `editor/maps/launch_draft.json` (run: `godot --headless --path godot -s res://tests/build_launch_map.gd`, env `LAUNCH_OUT` changes the file). East of the city: start town (`wr.town` 640,0), police yard north (640,-384), prison south-east (1152,256), woodland north-east (1280,-384); roads between them and one from the city's east edge; ~95 woodland patches; templated POIs (`Garage camp`, `Farm yard`, saved in `editor/templates`, count 2-3 / 2, 30-40 m from roads, 120 m apart); four zones (oddballs look pool over the town, grass over the woodland, dirt + turf over the prison, a safe zone at the police yard); four sandbag lines at the road east of the town and the police gate; world bounds "auto".

**Live (Dec 30):** `editor/maps/live.json` = the launch draft (QA OK for function; Police/Prison plates are look debt). `tests/launch_walk.gd` drives the real player from the bridge stump along the causeway and roads to the Town edge (the east bridge span's abutment at x≈360 blocks z -8..12 at ground level, so the route goes around it at z 22; a fence post stands on the Town road at z≈16).

**Rebuild with `tests/build_launch.sh`** (layout, then `GZ_YARD=1 tests/build_launch_defences.gd`; the layout step drops the defences, so never run it alone).
It is NOT `live.json` yet: with every region and patch loaded at once the city smoke's perf budget fails (nodes, multimeshes), and the editor/world smoke checks assume an empty map. Needs World streaming of regions and patches by distance first. Farm pieces (barn, silo, hay) are not in the packs: the yard uses a water tank, fences and pallets (docs/missing-assets.md).
The draft also tiles 101 compact flat ground cells (`{size:128, surface:"grass"}`, no heights: World builds a flat cell; the editor treats a missing `heights` as flat, `TerrainBrush.heights_of`) under the patches and POIs. That is a lot of cells for one map: it needs distance streaming too. World's answers (Dec 23): regions need centres >= half-width + 330 m from the city; `world_bounds` "auto"; invisible safety floor at y=0 under everything.

## Smoke independent of the launch map (Dec 23)
`tests/run.sh` sets `GZ_MAP_FILE=user://no_launch_map.json`: World's `map_world.gd` and the editor (`launch_path`) then load THAT file instead of `editor/maps/live.json`, so the smoke runs on an empty map whatever `live.json` holds (verified: fast and city smoke green with the full launch draft copied to `live.json`). `tests/run.sh launch` unsets it, to run the real launch map (it will fail the perf budget until World streams regions). Tiny hook in `world/map_world.gd` (World's file): reads `GZ_MAP_FILE`.

## Shot bookmarks and the capture run (Dec 23, Steam page prep)
- **Bookmarks:** "Shots" button (bottom-left panel): name + "Add from view" saves the camera position, yaw/pitch, FOV, time of day and weather as a `kind:"bookmark"` object `{extra:{name, yaw, pitch, fov, hour, weather, horde, order}}` in the map file (undoable). Click a list row or press Alt+1..9 to jump (also sets the time of day and weather). Update / Delete act on the selected row. `horde` = zombies to spawn in front of the camera for the capture only.
- **Capture run:** `xvfb-run -a -s "-screen 0 3840x2160x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 3840x2160 --path godot -s res://tests/capture_shots.gd -- docs/shots/steam [map_file] [only=N]` renders every bookmark of `editor/maps/steam_shots.json` (default) to `NN_name.png` with the UI, cursor, GOD MODE and clock tags hidden. Software renderer: about 1-2 minutes a shot at 720p, much longer at 4K. The map file may also carry set dressing (the sandbag lines).
- `editor/maps/steam_shots.json` holds 5 shots on the current city: street at golden hour, rooftop, horde in the street, sandbag line, dusk rain. `tests/scout.gd` takes top-down shots to pick spots.
- Known weak spots (contact sheet 1, 720p): the sky dome shows a dark ring around it at street level (not the editor's); sandbag lines are hard to see from the chosen spot; the rain shot shows no rain yet (the paused game does not step the weather blend); no interior shot (needs a known building with an interior).
- **Fixes after QA's first look (Dec 23):** while the editor is open the Atmosphere node now keeps processing (its sky dome, light shafts and weather follow the camera in `_process`, which the paused game stopped: that was the dark ring around the dome and the wedge); capture hides the editor's path lines and gizmo; the sandbag lines of `steam_shots.json` now stand 13 m in front of the base-shot camera. Still open: rain does not show in the dusk shot (Atmosphere), interior shot added (diner, from World · Systems).

## Tools for the shot faults and the launch perf table (Dec 23)
- **Repro of the floating slabs / any pixel of a shot:** `tests/capture_shots.gd` renders one bookmark: `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 1280x720 --path godot -s res://tests/capture_shots.gd -- /tmp/out res://editor/maps/steam_shots.json only=2` (2 = rooftop view; slabs near pixels (1158,172) and (802,257); in shot 1 above the tall building near (870,160); shot 5 near (2000,160) of the 2560 sheet = (720,160) in the shot). `tests/pick_pixel.gd -- <shot#> x,y [x,y...]` prints the nearest visible mesh whose bounding box lies on that pixel's ray (coarse: a box hit is not always the drawn mesh, use it as a start, then hide candidates one by one).
- **Launch perf table:** `tests/run.sh launch` loads the game on `editor/maps/live.json` (else `launch_draft.json`), waits for the regions, and prints measured numbers against `tests/perf_budget.json` (nodes, multimeshes, instances, visible meshes, lights, bodies); exit code 1 when any is over. Today's draft: nodes 60.9k/45k, multimeshes 4064/1250, instances 21.4k/6.5k, meshes 2078/1700; lights and bodies fit. It is not part of the normal smoke.
- **Hatching on roads/grass (QA, sheet 5), what was tried (Dec 23):** crop of shot 1 shows parallel diagonal stripes over the asphalt that converge with perspective. `GZ_SHADOW_BIAS="0.3,3.0"` (shadow_bias, normal_bias on every directional light) changed nothing, so it is not plain shadow acne with default biases; `GZ_SHADOW_BIAS=off` did not remove the zombie shadows (something re-enables the light), so it was inconclusive. The stripes look like a texture/filter effect of the software renderer on the road tiles (fixed in the world, not following the sun). Not confirmed; needs one frame from a real GPU build. Env override lives in `tests/capture_shots.gd`.

## Templates stand on slopes (Dec 30)
A template now stores each object's height above the ground it stood on (`gy`, from `Editor.terrain_height`: the editable terrain cells, 0 elsewhere). Placing it puts every object at the ground height of its new spot plus `gy`, so a group saved on flat land or a hill stands correctly on another slope. Smoke: a hill, a two-crate template saved at one spot and placed at another with a different slope; both crates must sit at the new ground height (and the hill must not be flat). In-game placement by World should do the same with its own height function.

## Launch draft content, round 2 (Dec 30)
`launch_draft.json` now has: Garage camp x3-4, Farm yard x3, one Gas station on the road (new `max_road_dist` template rule: "within N m of a road"; panel field "max road dist m"; template `Gas station`: small shop, pumps, can, barrel). 8 POIs, 102 ground cells, 94 patches. `tests/run.sh launch`: every budget row ok at the start view (nodes 36.7k/45k, multimeshes 1073/1250, instances 5770/6500, meshes 1545/1700, bodies 9680/14000, horde150 ok). Not live yet: waiting for main's CI to be green and World·Regions to confirm the east spot is land.
