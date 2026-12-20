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
