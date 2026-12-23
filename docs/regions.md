# World regions (World · Regions, Dec 20)
A **region** is a pack map placed as one unit on the world grid. The editor's `world_region` objects (art `wr.<name>`) become real scenes through `level.spawn_region(art, xform) -> handle` (`world/regions.gd`):
`region_state(h)` = loading / ready / missing / failed / freed, `move_region`, `free_region`, `region_at(pos)`, `region_zones(h)` (64 m zone cells). Loading never stalls a frame: the scene is instantiated on a worker thread,
`Batch` runs in 4 ms slices, the navmesh of the region is baked on its own footprint (map edge margin 1 m joins neighbours). Worst frame today: the navmesh parse (~170 ms).

| Art | Source | How |
|---|---|---|
| `wr.city`, `wr.apocalypse` | Apocalypse `Demo_City.tscn` (660 m) | the pack's own scene |
| `wr.town` | Town pack `Demo.tscn` (`tools/slice_town.sh`) | the pack's own scene |
| `wr.prison` | Prison kit (74 pieces) | generated: fence compound, 4 towers, cell block, guard house (`world/kit_region.gd`) |
| `wr.police` | Police Station kit (694 pieces) | generated: station with entrance bay, heli pad, car park, road strip |
| `wr.woodland` (512), `wr.forest_256` | Alpine Nature Biome pieces | forest generator (`world/forest_gen.gd`): seeded scatter of pines, rocks, bushes, clearings and paths |
| `wr.alpine_512` | Alpine Nature Biome pieces | same generator, alpine profile (rocks, snow mounds, few pines), snow ground |

Kits are copied (never published) by `tools/slice_kits.sh` into `godot/Assets/Polygon*` from `setup.sh`, `tests/run.sh` and CI.
## Forest generator API
`ForestGen.generate(rect, density, seed, profile) -> [{key, xf, kind, r, h}]` is pure data: deterministic per grid cell (5 m), so a painted patch regenerates exactly the same trees. `density` is a Callable `(x, z) -> 0..1`
(`ForestGen.build_density(rect, cell, values)` wraps a painted grid). `KitRegion.scatter(ctx, rect, profile_name, seed, density)` turns the result into MultiMeshes (per mesh and 64 m chunk) plus one trunk/rock collider body.
Profiles (`PROFILES`) hold species, weights, scale ranges, collision sizes, clearings and path polylines: edit data, not code.
## Terrain cells
`kind: "terrain"` records (`world/terrain_cell.gd`): 128 m heightmap cells with collider and water, plates under them hidden; `map_world.terrain_preview(id, heights, dirty)` is the brush fast path.
## Kit buildings (placeable prefabs, `world/kit_buildings.gd`)
Art keys `kitbld.police_station_small|large`, `kitbld.police_cell_block`, `kitbld.police_garage`, `kitbld.prison_block` (`KitBuildings.list()` gives id, title, category, tags, footprint for the palette). `map_world.spawn_object` builds them; each node carries meta `doors`, `loot_spots` (tags desk, shelf, evidence, bunk, vehicle) and `footprint` for the systems that make them enterable/lootable.
PLACEHOLDER: one room per building with desks, chairs, computers, shelves and benches (cell block: partitions); no interior walls or counter yet. The prison block is an open fence cage with a roof (the kit's wall piece is a fence grid): gives no cover, nav and AI treat it as see-through. QA look review OK (Dec 22): `docs/shots/review/kit-buildings-1222b-*.png`, `-1222c-followups.png`.
## Painted biome patches (game side, Dec 23)
The editor's biome brush objects `{kind:"biome", art:"biome.<recipe>", pos, extra:{recipe, r, density, seed}}` are scattered by `world/biome_scatter.gd` (called from `map_world.rebuild_biomes`, debounced 0.5 s on any patch change): per recipe one `Biome_<recipe>` node with MultiMeshes and a trunk/rock collider body (the navmesh rebakes around them), items stand on terrain cells (`height_fn`). Recipe species are data in `world/recipes/*.json`; pieces whose leaf cards need their own texture (Birch, Pine_Large/Pine_01-02, Round_01/03, dead trees) are left out until their materials are mapped. Look sheet: `docs/shots/review/biome-patches-before-after-1223.png`.
