# Launch world layout sketch (M4, World thread, Dec 20): for the user to approve before any stitching
Status: design only. Facts below are measured from the files in the repo; guesses are marked **?**.

## 1. Which pack maps we own (what each really is)
| Pack (folder in `synty/`) | What it is | Scale / lighting | Usable as a map today? |
|---|---|---|---|
| Apocalypse city (`apocalypse-godot`, scene `Demo_City.tscn`) | a finished 660 x 660 m town: roads, 65 enterable buildings, props, terrain ring and mountains | 1 unit = 1 m, golden hour (we tune it) | **Yes: it is the game's map today** (screenshot: `docs/shots/world-city-rts-view-dec20.png`, RTS view) |
| Town (`town-godot`) | 706 prefabs (houses, walls, windows, decks), Godot-ready, no demo map scene | same Polygon scale | Kit: needs a layout (generator) |
| Military (`military-godot`) | characters and weapons slice | n/a | no map |
| Woodland map (`woodland-map-fbx`) | 34 FBX: log piles, signs, pine, wrecked truck; README says it needs Alpine | same scale | Kit (props) |
| Alpine / Nature biome (`alpine-mountain-fbx`) | 132 FBX: pines, rocks, cliffs, bushes, cabin, lake plane, mountain range | same scale, with its own materials list | Kit for forest/mountain regions |
| Prison map (`prison-map-fbx`) | 74 FBX: fortified compound pieces (walls, towers, cells) | same scale | Kit: one hand-assembled compound |
| Military warehouse (`military-warehouse-fbx`) | 42 FBX: doors, destroyed walls, containers, desk props, tiling textures | same scale | Kit, no shells |
| Police station / Office / Nightclubs / Construction (`*-fbx`) | 694 / 793 / 838 / 683 FBX building kits (Office also ships `Office_Demo.fbx`) | same scale | Kits: need import + materials; good for downtown districts and base pieces |
Only the city is a ready-made map; everything else is a kit, so "webbing the maps together" means: keep the city as it is, and build the other regions with the generator (`docs/map-design.md`) from kit pieces. I did not make top-down screenshots of the kits: there is no scene to render yet.

## 2. Regions (first four) and how they connect
All distances from the city centre (0,0). The city is about 660 m wide; the map grows around it.
1. **Starter city** (exists): easy zone at its south-west edge, harder towards the centre and the factory/industrial east side (zombie density and loot tier already follow `tier` in `world/interiors.gd`).
2. **Woodland ring** (A-B): forest from the Alpine/Nature kit (pines, bushes, rocks, stumps) beyond the city's terrain ring, 300 m to about 1.2 km out, instanced per chunk with visibility ranges. Roads from the city's motorway pieces run through it (a 4-spoke highway: E, N, S, W). Medium difficulty, scavenging cabins and log camps.
3. **Downtown extension** (police, office, nightclubs kits): a second, denser block cluster **east** of the city, joined by the existing east motorway; police station = armoury (tier high), offices = loot, nightclubs = hard zone. Harder zombies, more loot.
4. **Prison compound**: one assembled compound on the **north** highway, about 1 km out: fortified, high loot, boss-tier zombies (Zombies' boss pack); a candidate outpost for the player later.
Later (not for the launch page): alpine mountain north of the prison; military/warehouse district south (late game); faction city.
Connections: the four highways meet at the city's motorway tiles; each region is a rectangle of chunks (below) with its own difficulty value; roads are polylines in the map file, regions are polygons (docs/map-design.md).

## 3. Chunks, streaming and navmesh
- Chunk = 128 m (map-design.md). Active area = the chunks within the fog distance plus one: Low (fog 130 m) 3 x 3 chunks, Medium (230 m) 5 x 5, High (400 m) 7 x 7 (the numbers come from `main.get_meta("fog_end")`).
- Per chunk at load (spread over frames, 2 ms budget): objects instanced, identical art as MultiMesh, singles merged per material (`world/batch.gd`, 40 m cells inside a chunk), colliders only for the inner ring, interiors only near the player, occluders per large building.
- **Navmesh per chunk tile**: bake with `filter_baking_aabb` = chunk + 8 m margin, 0.25 m cells (as now), asynchronously; the tile is replaced when a door breaks. Zombie/squad paths use `level.path()`; across tiles Godot links edges on the shared map. Cost now: whole city bakes in about 2.5 s on a thread, so a 128 m tile is ~0.1 s. **?** needs a test with real tiles.
- Far = numbers (docs/world-sim.md): zones of 64 m hold records; chunks outside the active area have no nodes at all.
- **Fog hides the draw distance**: nothing past `fog_end + 40 m` is drawn (already in `level.gd`); the Low preset's 130 m fog is the budget limit, so new regions only need to look right inside it. Mountains/land are exempt so the horizon never opens.

## 4. Difficulty and zone data
Each zone and region carries `difficulty` 0..1 (starter 0.1, city centre 0.4, woodland 0.5, downtown 0.7, prison 0.9) and `density` (zombie weight) in the same table `world/zones.gd` already has (`density`, `turf`), so the Zombies thread can spawn by it and the editor can paint it.

## 5. What I need approved
1. The four regions and their order (1 exists, then woodland, downtown, prison).
2. Chunk size 128 m and the streaming radius tied to the fog distance.
3. Terrain: stay flat plus mountain meshes for the launch map (heightfield later).
4. Start M2a (MapData + loader, no visual change) as the first build step.
