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
