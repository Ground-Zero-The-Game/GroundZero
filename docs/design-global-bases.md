# Global-scale bases, factories, sea and ships (user sketch, Dec 20)

**Status: DIRECTION ONLY, after the Steam slice. Do not build yet.** Sketch: `docs/shots/user-sketch-global-bases-dec20.png` (his drawing over an editor screenshot).

## What the sketch shows
- The starter city sits on a peninsula; mountains behind it, the sea in front.
- **Left (mountain side), a big grid:** a huge base / factory complex laid out on the land beyond the mountains (rows and columns of buildings). "Factories, like straight huge bases, and we're doing it on a global scale."
- A building icon above the city = bases/factories can be placed in or near towns too.
- A scribbled word with an arrow onto the slope between the mountain and the city, read as "Bridge!": clarified by the user, it is **the tunnel through the mountain** (see below).
- **Blue ship on the water:** naval side: ports, ships, later the aircraft carrier (mid-game, see progression vision and the military contact note).

## How it fits what we already have
- One continuous giant map from stitched regions (M5), with tunnels breakable and drivable (user, Dec 20: the tunnel wall is a barrier to blow through into the next region, no loading screen).
- Bases: the outpost system (RTS, level 1-10) grows into factories and large bases (backlog B6 base building); "global scale" = many bases across the stitched map, with production chains (factories make ammo, parts, vehicles) fed by looted resources.
- Sea: coast and water are World landmarks; ports and ships come with the vehicles work (shelved until after the slice).
- Editor: the user builds the geography and places base sites with the Map Editor (bridge pieces, factory regions, docks as placeable objects / pack regions: Construction, Warehouse, Military Warehouse, Prison).

## Later owners
World (regions, bridges/roads, water), RTS (base/factory production, outposts), Map Editor (base-site and bridge tools), HQ (production chain design).


## Clarified by the user (typed, Dec 20) - the MID-GAME home base
- The **blue ship is the aircraft carrier.** The **grid (beyond the mountains) is the NEXT MAP** (a huge base/factory zone).
- The "bridge" is **the tunnels in the mountain (THREE of them, user Dec 20), the only choke points** into the city peninsula (the tunnel wall is breakable and drivable, see M5 note). Late game you can also reach the area quickly **by helicopter**.
- Mid game: you **conquer the entire city and convert it into a factory**; then **the aircraft carrier comes in** and the peninsula becomes your **home base with THREE choke points (the three tunnels)**, so you stack defenses at the tunnels for the zombie waves (sandbag lines, trenches, turrets: the drag-to-build barricade system in `design-procedural-barricades.md` is the tool for this).
- Design consequences (direction only): (1) the starter city is also the mid-game base, so it must stay a good defensive peninsula (three tunnel entrances through the mountain, sea on the rest; helicopters and the carrier are the other ways in); (2) zombie pressure on the tunnels should be a measurable wave system the player can defend (rule: waves arrive through the three tunnels unless the player opens other routes); (3) "convert city to factory" = production buildings placed in town buildings (outposts upgrade path, B6); (4) carrier = fast-travel/supply/airstrike hub, docks on the coast.
- **Fly in and out** (user): the player can fly helicopters/aircraft in and out of the home base and the carrier (landing pad on the carrier deck and on factory roofs); the carrier is the way back to the base from anywhere on the giant map. Direction only, with vehicles (shelved until after the slice).

**Timing correction (user, Dec 20): the home base / carrier / factory-city stage is MID GAME, not the endgame.** It is a step in the middle of the progression (starter town -> explore/recruit -> faction city/base -> military -> this home-base stage -> ...). The real endgame is still further out (global war). Progression vision in `docs/backlog.md` stays the master order.

See also: `docs/design-globe-dlc.md` (globe of generated continents, shipping, regions as DLC).

## Airport on the massive map (user, Dec 20)
- Add an **airport** to the huge map (the grid region beyond the mountains / the massive map). It **unlocks cool things** ("some cool shit"): it is **different from the aircraft carrier** because an airport can take **big planes such as a C-130**, which a carrier cannot.
- What it could unlock (suggestions for the user to pick later, not decided): cargo airlift between regions and continents (the globe/shipping loop gets a faster air route), supply and reinforcement drops, paratroop/squad drops, a runway for fixed-wing fly-in/out (see "fly in and out"), big-plane fast travel, evacuation set pieces, military cargo that only an airport can receive.
- Fits the progression: conquer/secure the airport after the military stage; the carrier handles helicopters and jets, the airport handles heavy transports.
- Editor: an airport is a placeable region/base site (runway, tower, hangars, apron). Needs art (below). Direction only.
- Assets needed (rule 1, rows in `docs/missing-assets.md`): airport pack or runway/tower/hangar/terminal kit, C-130 (cargo plane) model, ground vehicles for airfields. None of the current Synty packs has an airport.

## What the aircraft carrier gives (user, Dec 20)
- The **carrier unlocks airdrops and drop missions**, and **air strikes like napalm** ("napalm and shit"): call in a supply airdrop to a point, run drop missions (drop squads/supplies on a target), request strikes (napalm, bombs) from the carrier's aircraft. Cooldowns and a limited stock per strike type (data file), costs from the colony.
- The **airport** is the other side: heavy planes (C-130) for cargo airlift, big transports and runway operations. Carrier = strikes + drops + helicopters/jets; airport = heavy transport and bigger drop capacity.
- Both feed the RTS radio/airstrike call from `design-military-contact.md` (the soldiers' favour unlocks the first airstrikes early; the carrier makes strikes and airdrops a mid-game system).

## Three tunnels + front-line map (user, Dec 20)
- There are **three tunnels** through the mountains, not one. They are the only land routes into the city.
- The territory / front-line map (colour outline of each faction's front, tactics view) covers the whole city map. Because of that, **zombie horde attacks fixate on the three tunnels**: the horde director should route waves to them and the front-line map should show the three tunnel mouths as the hot spots.
- So **the player's defense focus is the tunnels**: sandbag lines, trenches, turrets (drag-to-build, `design-procedural-barricades.md`) go there if they want to hold the city.
- Direction only; owners: World (3 named tunnel zones on the map, each breakable/drivable), Zombies (wave routing to the tunnels), RTS (front-line map shows them; defense build tool), Map Editor (mark choke-point zones).
- To hold the city the player must **clear the whole city first** (all zombies inside), then fortify the three tunnels so it stays clear. Clearing = a city-wide "cleared %" goal (tracked by RTS/World); only a cleared city can become the factory and take the carrier.
- **Timing (user, Dec 20):** the tunnel defense and "hordes fixate on the three tunnels" only apply **after the player has captured the entire city**. Before that, zombies are spread all through the city and the tunnels are not the focus. The wave system routes to the tunnels only once the city is captured (cleared %: 100).
