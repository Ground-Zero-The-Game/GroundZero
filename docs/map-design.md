# M2 design note: map data, generator, editor (World thread, Dec 19)

Status: design only, nothing built. Decisions to confirm are marked **?**.

## 1. Goal in one line
The world is a data file. The game loads it, the generator writes it, the editor edits it, and a thing the user placed by hand is **pinned**, so regenerating never overwrites it.

## 2. Map format (JSON, small and readable, in `godot/maps/<name>/`)
```
maps/demo/map.json            header, knobs, palette, roads, regions, spawn points  (small, always loaded)
maps/demo/chunks/3_-2.json    one file per 128 m chunk: the objects inside it       (loaded on demand)
```
`map.json`
- `version`, `name`, `seed`, `size` (chunks), `chunk` (128 m), `knobs` {density, forest, mountain, city} (the generator's inputs, kept so "regenerate" is repeatable).
- `roads`: polylines `{id, kind, width, pts[[x,z]..], pinned}`. Kinds map to Synty road/sidewalk tiles (art keys), so a road is data and its pieces are derived.
- `regions`: biome polygons `{id, biome: city|forest|alpine|field|industrial, pts, pinned}`; the generator fills a region by its biome rules, the editor paints them.
- `spawns`: `{id, kind: player|zombie_horde|loot_cache, pos, pinned}`.

`chunks/X_Z.json`: a list of objects
```
{"id":1042, "kind":"building", "art":"SM_Bld_House_01", "pos":[x,y,z], "yaw":1.57, "scale":1.0,
 "src":"gen|legacy|hand", "pinned":false, "extra":{"gen":"houses/3_-2/17", "tier":"low"}}
```
Aligned with the Map Editor thread's note (`docs/map-editor.md` on `gz-editor`): `id` is an **int**, unique and never reused (`next_id` is stored in `map.json`); `kind` is one of `prop`, `building`, `spawn`, `loot`, `road`, `region`; `extra` is a free dictionary that tools pass through untouched.
- `art` is an art key / prefab name resolved by one catalog (`core/art.gd` plus a prefab index), so swapping art stays a data change.
- Buildings carry only `art`; their interior is derived (Synty dressing by building type, room tags and tier, as `world/interiors.gd` does today). Containers (I2) come from the rooms data, not stored per item, unless the editor places one by hand (`src:"hand"`).
- **Regenerate matching**: ids are ints, so the generator stores its own stable key in `extra.gen` (rule + chunk + index); a regenerate replaces the unpinned object with the same key (keeping its id), adds new ones with new ids, and removes unpinned ones the rules no longer produce. **Pinned or `src:"hand"` objects are skipped by the generator** and kept as they are; a pinned object also blocks generated objects that would overlap it.
- Editing anything sets `pinned:true` automatically.

## 2b. The `MapData` interface (shared with the Map Editor)
`godot/world/map_data.gd`, class `MapData` (World owns it; the editor holds one and never reads files itself):
| Call | Meaning |
|---|---|
| `MapData.load(path) -> MapData`, `save(path)` | JSON; sorted keys and stable object order, so saving twice gives identical bytes. A chunked map saves only changed chunks. |
| `objects: Array[Dictionary]` | Everything placed (fields above). `pos` is a Vector3 in memory, `[x,y,z]` on disk. |
| `get(id)`, `add(obj) -> id`, `remove(id)`, `set(id, field, value)` | The only mutations; each returns an undo record (the old value/object) the editor's command stack keeps. |
| `objects_in(rect: Rect2) -> Array[Dictionary]` | Objects whose position is in the rectangle (all of them until chunking exists). |
| `roads`, `regions` | Arrays as in section 2, same mutation calls (`add_road`, `set_road`, ...: the editor may use `add`/`set` with `kind:"road"/"region"`, one code path). |
| `changed(kind, id)` signal | Emitted after each mutation, so the world rebuilds just that object. |
World side (`world/level.gd`, which owns the live nodes): `spawn_object(obj) -> Node3D`, `free_object(id)`, `refresh_region(id)`, `object_at(node) -> id` (picking: every spawned body carries meta `map_id`). They go through the normal instancing and visibility-range path (`world/batch.gd` per chunk); a single edit rebuilds the multimesh of its own chunk only.
Answers to the editor's questions: (1) format JSON, path `res://maps/<name>/map.json` (+ `chunks/`), class `MapData` as above; (2) `art` vocabulary = Synty prefab names (`SM_Bld_House_01`, `SM_Prop_Barricade_03`, `SM_Veh_Muscle_01`) resolved by one catalog (`world/art_catalog.gd`, generated from the prefab folders), plus the existing `core/art.gd` keys (`prop.crate`) for placeholders; (3) today the city is one scene, but its children are separate nodes, so `free_object`/move already work on them during Step A; after the Step B exporter every city piece is an ordinary object.

## 3. How today's city fits
Today: `Art.scene("city")` is one 7 MB Synty scene (14k nodes), and `world/level.gd` post-processes it (colliders fixed, batched, interiors, clutter, nav bake).
1. **Step A (no visual change):** a map `maps/demo` with `legacy: {"scene":"city"}`: the loader still instantiates the scene, everything else (clutter, interiors, nav, links) now reads from the same pipeline. This gives the loader, file format and smoke test without touching the look.
2. **Step B (exporter):** `world/export_city.gd` walks the city scene's groups (Ground, Props, Buildings, Vehicles, Trees, Terrain, DeadBodies) and writes one object record per node (`art` = prefab name without the " (n)" suffix, transform, `src:"legacy"`), binned into chunks. Parity check: the loaded map has the same object count, bounds and batch result as the scene. After parity, the legacy scene is dropped and the city is pure data. Clutter (`world/clutter.gd`) becomes generator rules over the same table.
3. The Synty `Ground` pieces are modular tiles, so "roads" in the file are polylines that **derive** tile objects (and the converter keeps legacy tiles as plain objects). Hills/terrain: the demo city is flat plus mountain meshes; a heightfield layer per chunk (`heights`, optional) comes with the giant map, not before.

## 4. Chunking for a giant map
- Chunk 128 m. The loader keeps a radius around the player/camera (3x3 chunks at full detail, a ring further out as far imposters or nothing), loads and unloads asynchronously, never in one frame.
- Per chunk at load: instantiate objects, batch identical art into MultiMeshes (`world/batch.gd`, one multimesh per art per chunk, visibility ranges by size, as today), colliders only for chunks near the player, interiors only when the player is near a building (already distance-switched).
- Navigation: one navmesh **tile per chunk** (bake with `filter_baking_aabb` = chunk plus a margin, async), vault links per tile; `level.path()` stays the single entry point.
- Spawn points and loot: stored in `map.json`/chunks, queried by position; `spawn_spots()` keeps its API.
- Memory/time budget on a potato: about 9 chunks of full detail; far chunks cost nothing. Target a city of about 2 km square first, a "giant" map is the same code with more chunks.

## 5. Generator (headless, deterministic)
`godot --headless -s world/gen/generate.gd -- seed=42 size=16 city=0.4 forest=0.4 mountain=0.2` writes a map folder; the same seed and knobs give byte-identical output.
Stages: (1) regions by noise from the knobs; (2) roads: a street grid with jitter inside city regions, country roads joining them; (3) blocks and lots along roads, buildings per lot by a table (kind to art keys, e.g. shops on main streets, houses behind, warehouses at the edge); (4) props and clutter by the existing `TABLE` rules; (5) biomes outside the city (trees, rocks, bushes from the Woodland/Alpine packs, instanced rings); (6) spawn points and the player start on a street; (7) skip anything pinned.
Review loop for Claude: `world/gen/topdown.gd` draws the map data as a top-down PNG (roads, regions, buildings as boxes, pins highlighted), so a map can be looked at without rendering the 3D world.

## 6. Editor (developer mode, in the live game)
- A key (and a Debug-tab button) toggles edit mode: free camera with a top-down option, the player frozen.
- All edits are **commands on the map data** (add, move, rotate, delete, duplicate, paint road point, paint region), each undoable (undo/redo stack), applied to the live chunk at once (only that chunk's multimeshes and colliders are rebuilt) and written to the chunk file on save (only changed chunks).
- Picking: raycast on collider layer 1; every placed object's body carries its `id` in metadata. Palette: a list of art keys from the catalog, grouped by kind, with a preview. Grid snap, gizmo handles, box select. Spawn points and containers are placed as markers.
- "Play from here": spawns the player at the cursor and leaves edit mode; Esc returns.
- Potato rules: edits use the same batching and ranges, since the editor only changes data and calls the normal chunk builder.

## 7. What each part needs from others
- **UI thread:** a Debug-tab button, a palette panel and a toolbar (widgets exist in `ui/widgets.gd`); an input-map entry for the edit key.
- **Core:** nothing beyond the art catalog (`core/art.gd` gets an index of all prefab names to scene paths, generated by a tool script, not by hand).
- **Zombies/Squad:** keep using `level.spawn_spots`, `level.path`; they never read the map file.
- **Loot (I2):** reads `level.interiors.rooms` as today; hand-placed containers come from chunk objects with tag `container`.

## 8. Proposed order (each step ships alone, smoke-tested)
1. M2a Format and loader: `world/map_data.gd` (load/save/validate), `world/map_loader.gd`, a tiny test map; the current city loads through it as a `legacy` map. Smoke: load, save, reload gives the same file.
2. M2b City exporter and parity (section 3.2).
3. M2c Generator v1 (grid city, same prefabs) and the top-down PNG; smoke: same seed gives identical files.
4. M2d Chunk streaming and per-chunk navmesh tiles.
5. M2e Editor v1: place, move, rotate, delete, undo/redo, save/load, play-from-here. Smoke: place and delete a prop through the editor code, save, reload.
6. M2f Paint roads and biomes, pinned-regenerate, biome packs (A-B).

## 9. Open questions for HQ/the user
- **?** JSON (readable, diffable) for chunks, or `.tres`. Proposal: JSON, compact one object per line so diffs are small.
- **?** Who owns the editor UI: World first (my proposal for M2a to M2d), a new Editor thread from M2e.
- **?** Terrain: stay flat plus mountain meshes for now (proposal), or heightfield from the start.
