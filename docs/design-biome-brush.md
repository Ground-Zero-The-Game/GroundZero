# Biome brush: paint a place, the generator builds it (user, Dec 20)
User: "A random map generator but like a paintbrush. In the dynamic builder I select City and paint a city, or select Woodland and paint it on the mountain and it spawns trees and foliage."

## The idea
One tool family, two uses:
1. **Biome brush (editor):** pick a recipe (City, Town, Suburb, Woodland, Forest, Alpine, Desert scrub, Farmland, Industrial, Prison yard, Ruins...), pick brush size, drag on the land. The recipe fills the painted area procedurally with PACK pieces only (same look as the game): roads + blocks + buildings + props for city; trees + rocks + logs + bushes + ground layers for woodland; snow pines + rocks + snow layer on mountains.
2. **Random map generator (game / globe menu):** the same recipes run over a generated paint mask (noise for land, mountains, rivers; regions placed and joined by roads). "New random map" with a seed = generated mask + the same generators. So the brush IS the generator; one codebase.

## Design rules
- **Recipe = data** (`world/recipes/<name>.json`): which pack pieces, density curves, spacing, slope limits (no trees on cliffs, no buildings on steep ground), clustering noise, ground layers, road grid rules (city), nav rules. New biome = new data file, no code.
- **Stored as paint, not objects:** the saved map keeps a small paint mask (per 128 m cell, e.g. 64x64 byte layers) + seed + per-stroke overrides, NOT thousands of objects. Generation is deterministic from (mask, seed, recipe), so saves stay tiny and map hot reload works.
- **Live preview while painting:** low-cost ghost (dots/boxes) while dragging, real generation on release in a time-sliced job (4 ms slices like Batch); undo = one step per stroke.
- **Hand edits win:** "Bake" freezes the generated result into normal objects so the user can move/delete single trees or buildings; baked areas are excluded from regeneration. Erase brush removes paint.
- **Performance:** everything generated goes to MultiMesh/batches per chunk, collision merged, nav baked per chunk, streamed by distance (rule 11, far = numbers). Fog distance trims what is generated/instanced far away.
- **City recipe** is the hard one: road grid with real intersections, lots, building picks by footprint, sidewalks, street props, parked cars, alleys; start with a Town-style recipe (uses the Town pack) and Apocalypse-city pieces, grow from there. The pre-made city/town/prison regions stay as hand-made "stamps" you can place or paint around.
- **Fairness checks** (auto): spawn area walkable, no sealed starts, roads connect, loot density per cell.

## Owners and order
- World · Regions: recipes + generators (Woodland scatter first, already ordered; then Alpine, Town/city recipe, Farmland), exposed as `generate(rect, mask, seed, recipe)`.
- Map Editor: the brush UI (recipe palette, size, hardness, erase, bake), paint mask storage and undo, live preview.
- Menu + World later: "New random map" uses the generator with a generated mask (docs/design-globe-dlc.md).
- Editor · Polish: tooltips, hotkeys, status bar for the brush.
Steam slice scope: Woodland + one town/city recipe, brush with live generate, saved as mask + seed. Rest is direction.

## One biome per map (user, Dec 20)
"Not like Borderlands or Minecraft where every biome is on the same map. This one map the same biome, keeping it all in one style." Decision:
- **Each map has ONE biome profile** (`world/biomes/<name>.json`: ground layers, tree/rock/bush sets, colour grade, weather/fog defaults, allowed recipes and POI templates). The brush and the random generator only offer recipes that fit the map's biome, so everything on a map looks like one place.
- **The launch map's biome = temperate coastal woodland** (the Apocalypse city's look): city, town, prison, police, woodland, forest all fit. **Alpine does NOT go on this map**; it becomes its own map/region (snow biome) for the globe/DLC list. Other future biomes (desert, tropical, arctic, farmland plains) = separate regions/maps on the globe (design-globe-dlc.md), each one style.
- Variation inside a map comes from recipes and terrain (hills, rivers, clearings, density), not from mixing climates.
