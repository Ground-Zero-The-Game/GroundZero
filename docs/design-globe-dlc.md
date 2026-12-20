# The globe: continents as generated maps, shipping, regions as DLC (user, Dec 20)

**Status: DIRECTION ONLY, far after the Steam slice. Nothing to build now.**

## The idea (user, typed/spoken, Dec 20)
- A **3D globe** as the strategic layer. Each continent/region is its own **procedurally generated map** that looks good and is tuned to the place (Russia, Africa, ...): different building kits, plants, weather, zombie types.
- Mid game the player conquers a huge map and turns the city into a **factory** (see `design-global-bases.md`); goods are **exported by boat** to another continent, where the same loop repeats on a new map. Supply chain between conquered regions (Factorio meets Hearts of Iron, with zombies).
- Real endgame: the global war.

## Business plan (user)
- Regions are sold as **DLC, about $5 each**. At least **8 regions in total**, with **2-3 free** regions so everyone gets the conquest and trade loop, the rest paid. Paid regions are locked for people who do not own them (the user's decision: "they're gonna be locked out").
- The base game ships with the first region(s) only; the Steam slice is just the starter region.

## Technical shape (suggestions, to design later)
1. **Region recipe** data file per region: biome, building kit list (Synty pack subsets), flora, weather/mood table, zombie roster and difficulty curve, road style, map size. One shared generator + recipes (not a new generator per region). The Map Editor's world_region/stitching and `map_data` are the base; "procedural" = generating a MapData from a recipe + seed, which the editor can open and touch up.
2. **Globe screen**: 3D globe with region nodes (owned/free/paid-locked), supply routes, boats; click to travel. UI + Map Editor/World.
3. **Shipping/trade**: resource flows between factory cities, boats, ports (needs ports, vehicles, economy design in `colony-design.md`).
4. **DLC mechanics**: region packs as separate downloadable content (Steam DLC app ids), each with its own assets; the main game never ships paid regions' assets (patch check extended). Asset licensing per region kit needs checking before sale (Synty/others: commercial use fine for the game; selling the raw assets is not).
5. **Legal check later**: Synty and other asset licences for DLC distribution.

## Owners (later)
HQ (design, business plan), World + Map Editor (generator, recipes), UI (globe), RTS (factories, shipping), Zombies (per-region rosters), Atmosphere (per-region weather).

## The globe is the HOME MENU (user sketch, Dec 20: `docs/shots/user-sketch-globe-menu-dec20.png`)
Corrected by the user: **the scribbly lines on the left are the MENU** (the menu buttons: Play/Continue, Settings, ...). The news is separate.
- **Dark background, a blue globe** filling the lower right, slowly turning.
- **Location pin/flag on the globe** (the flag in the sketch): marks regions (your base, free regions, paid/locked regions, active events). Selecting a pin shows that region.
- **Menu on the left**: the main menu buttons (the scribbles).
- **News articles**: a feed of short headlines about what is happening around the world (outbreaks, your colony's reports, region events, faction news), shown near the globe/pin (e.g. a card that appears for the selected pin, or a ticker); text generated from game state/events with data-driven templates. It also tells the story and teases regions/DLC.
- Slice version (cheap, possible before Steam if time allows): turning globe + a few pins + 3-5 static headlines + the existing menu buttons on the left. Full version (clickable regions, live news from save state, DLC store links) comes with the globe layer.
- Owner: UI (menu), Atmosphere (globe look, glow, clouds), HQ (news text design). Uses the menu backdrop work UI already did (menu backdrop camera, Synty UI frames).

## Globe menu flow (user, Dec 20, spoken)
1. **Home screen**: globe + pin + menu words on the left + news for the region (local news for the region the globe is turned to).
2. **Select a region**: drag to rotate the globe; clicking a region (or a "Play" button) **zooms the camera in** on that region of the globe, the **menu words fade away**, and the view shows the region split into its areas/regions.
3. **Region view**: you see which regions are **unlocked**, which are **DLC** (locked or buy), and the local news for that region.
4. **Pick a map**: clicking a region shows its **maps**; **each region has multiple maps**, including some **huge** ones. Maps are **randomly generated and unique for every player** (seeded per save; a seed is shown and can be shared/retyped). Different regions use their own recipe (see above).
5. **Start**: choose a map (or New Random Map) and load into the game.
- Data: `regions.json` (id, name, free/paid, unlocked, pin position on the sphere, news templates, map list with size class small/medium/huge, generator recipe, seed rules).
- Slice cut: one region, one starter map, spinning globe + zoom-in transition is optional polish.
- Owners (later): UI (globe menu, transitions), World/Map Editor (generator and seeds), Atmosphere (globe look), HQ (news text, region list).

## Story through biomes (user, Dec 20)
Desert map (a Mad Max style post-apocalypse asset pack exists, user says): unlocked mid to late game. The world tells the story of time: the launch city is day one (normal houses, normal cars), the desert is year 20 (scavenged, welded, crazy Mad Max builds). Each region's look shows how long the apocalypse has run. User joked about sci-fi space-war regions much later: not planned, a joke, keep as a far-future idea only. One style per map (design-biome-brush.md).
