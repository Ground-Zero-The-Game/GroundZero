# Workbenches, production chains and loot parties (user, Dec 20; Kenshi-style)
User: workbench systems for crafting like Kenshi, where the economy is built on your workbenches and workflows (e.g. stone -> building materials). A headquarters: you place a DESK in the main room to found the base; at the desk you create looting routes and looting parties. Direction only; nothing before the Steam slice.

## 1. Workbenches and production chains
- **Workbench = a placed building/prop with a recipe list** (data `data/recipes.json`): inputs, output, work time, skill, power/fuel (later). Types: workbench (basic tools, ammo, bandages), forge (metal parts, weapons repair), carpentry (planks, barricades, doors), kitchen (food), medical bench, generator (power), still, recycler (scrap -> parts).
- **Workflow chains:** outputs feed the next bench by hauling jobs. Example: stone/rubble -> (mason) bricks/building materials -> barricades, walls, trenches; scrap -> (forge) metal -> weapons parts -> (workbench) repair/ammo.
- **Assign workers:** survivors have skills (crafting, building, medical, scavenging); assign one to a bench; they work it automatically, haul inputs from storage, deliver outputs to storage. Idle benches show a status icon, bottlenecks are visible (needs X). Kenshi-style "set it up and let it run".
- **Storage:** stockpile zones/containers the workers use; priorities by item type.
- Same placeable objects work in the editor templates (design-templates-pois.md: a Forge or Field Hospital template includes its benches and effects).

## 2. Headquarters desk
- Placing a **desk (HQ desk)** in a room claims it as the base's headquarters (outposts/bases ladder, B6). The desk is the command interface: interact (E) opens the base screen.
- Base screen tabs: People (roster, skills, assign jobs), Production (benches, queues, stock), **Expeditions** (below), Defense (tunnel/outpost defense assignments), Map.

## 3. Looting routes and loot parties
- At the desk you **draw a looting route on the map** (a few waypoints, or tick buildings/areas: "clear and loot these 6 houses") and **create a party**: pick members (skills, health, gear, weapon class), a carrier/pack mule (backpacks, vehicles later), orders (loot only / loot and fight / avoid zombies), loot priorities (food, ammo, meds, scrap, everything), return time/trigger (when bags are full, at dusk, if hurt).
- The party leaves, walks the route with the existing squad AI (cover, search containers with the normal loot code, zombies as normal gameplay or abstracted when far, see rule 11), brings loot to storage; reports (what found, who got hurt, lost members) as messages. Risk scales with zone danger (zones grid) so routes into hard areas are dangerous.
- Player can follow a party in third person or watch on the RTS map, or let it run while he does something else. Parties can be recurring ("every morning").
- Needs: squad job system (RTS), search/loot from World, zone danger (world/zones.gd), save/load.

## Owners
RTS (HQ desk, base screen, jobs, parties, routes), Loot & Economy/Weapons (recipes, benches, items), UI (base screen, clean look), World · Systems (containers/loot spots), Animation (work animations: hammer, craft, carry clips already baked), Map Editor (bench/desk objects and templates).
Slice if time: HQ desk + one workbench + one recipe chain + "send party to these 3 houses and bring back loot" with a result message.
