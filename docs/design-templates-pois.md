# Templates ("snapshots"): build a place once, reuse it everywhere (user, Dec 20)
User (Arma 2/3 editor in mind): customize a building with sandbags, a watchtower, water tanks, a Red Cross flag, make it a hospital, a forge etc., save it, and that is what gets built there. If the random generator works, it should pick from these. Not a public editor; for the user's own use.

## What exists today
Map editor templates: select a group, save, place as one unit; build slots with stage preview (commit 9122c1ed). Keep and extend.

## What to add
1. **Template library**: save any selection as a named template with a snapshot thumbnail (auto-rendered), category (Hospital, Forge, Outpost, Watchpost, Farm, Camp, Checkpoint, Shop, Workshop, Church...), tags, footprint, and which props are "furniture" (can be randomized) vs "fixed". Browsable in the palette under Templates with big thumbnails, search, favourites, rename, delete, export/import as a file (so templates survive map changes and can be shared between maps).
2. **Variants and randomness:** a template can mark slots as random (pick one of N sandbag layouts, flag colour, crate set), so each placement looks a little different, seeded.
3. **Rules for placement (the "POI" part):** each template carries rules: near road or off-road, needs flat ground (auto-flatten), min distance from other POIs, region/biome allowed, faction owner, danger level, loot table, who lives there (survivors, zombies, none). Placing one in the editor also places its spawners/loot spots.
4. **Generator integration:** the biome brush and random map generator (design-biome-brush.md) place templates as points of interest by those rules: hospitals in towns, forges in industrial, watchposts at tunnel mouths, camps in forest. The more templates the user saves, the richer every generated map. This is the link: hand-made templates + generated land = unique maps.
5. **Gameplay link:** templates double as base/outpost upgrades in game (B6 base building, one shared tool set): "Red Cross flag + tents + water tank" = Field Hospital that heals the squad; forge = repair/craft. Data: `effects` field on the template (heal, craft, storage, defense, spawn survivors). Direction only; slice = place/save/reuse in editor + generator picks by rules.
6. **Missions (direction):** like Arma: later a scenario layer (objectives, triggers, waypoints, spawn groups) saved with a map for custom missions. Not for the Steam slice.

## Owners
Map Editor (template save/load, thumbnails, rules data), Editor · Polish (palette/library UX), World · Regions (generator reads templates), RTS (effects when used as outposts, later).
