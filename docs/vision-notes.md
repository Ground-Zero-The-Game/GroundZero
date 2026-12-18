# Ground Zero: vision notes (Dec 17)

## Art direction v2 (decided Dec 17)
- Grounded realism everywhere: DayZ / State of Decay 2 up close, Gates of Hell from the RTS camera. The user liked the RTS battle and base images best (`docs/concepts/art-direction-v2.png`).
- No Roblox or blocky look. Voxels stay hidden under the hood for destruction.
- Characters are realistic. Detail drops with distance so hundreds of units stay smooth.

## Loot and markets (a nod to Bannerlord)
- Lots of loot. All of it feeds a live marketplace that every colony trades through.
- **Old world gear**: things that exist today (store guns, tools, fuel and so on). It's rarer and runs out.
- **New world gear**: things made after the apocalypse, produced in bulk by NPCs in workshops. A blacksmith makes swords and axes, and the chain goes up to gunsmiths, ammo, fuel and more. You use it to arm citizens, militia and the army.
- **Regional variety**: each country has its own guns and its own things to build. The US and Russia have different gear.
- **Rarity and demand differ by region.** If one area's market wants knives, handguns, bullets or fuel, you produce them in a colony nearby, or ship them from a colony where they're cheap to one where they sell high. Profit comes from trade routes.

## Progression (Bannerlord and Kenshi)
- You start as one survivor who has lost their family and end up owning the country, then the world.
- The game has layers: first person, command view and a map view.
- As in Kenshi, you can stay solo and just survive. To progress, though, you end up founding a faction.
- The solo survival has to stand on its own, as good as Project Zomboid.
- It scales up to hundreds of thousands of units. You clear the world of zombies and deal with nations and factions that grow as you expand.

## Customization
- Simple, solid character customization.
- A 3D weapon editor with attachments.
- At the RTS stage you can customize every squad member: outfit, armor, guns and inventory. It must stay quick for many people at once (loadout presets, apply to the whole squad), yet detailed enough for solo play.

## Base building
- The current ring walls are placeholders. A base should be made of real buildings.
- You place buildings like in a base-building game: workshop, blacksmith, barracks, training ground, defenses.
- It has to scale to the global map: pre-built base templates later in the game, with custom building still allowed.
- No circular bases. Think State of Decay, done better: you pick a real building (house, shop, warehouse) and claim it as your HQ or FOB.
  - Claiming fortifies that building to fit its own shape: boarded or plated windows, sandbags, a fortified door, roof nests, a flag.
  - A walled compound grows around it. Walls are tiered and each tier looks different (wooden palisade, scrap metal, cinder block, HESCO, concrete T-walls).
  - Bases should be able to get big: this game is about conquering the world.
- A territory around the HQ (the user said 100–200 m; scale to the map) where you can build and fortify freely.
- Convert existing buildings into base buildings: click a house, choose "blacksmith", bring materials (wood, concrete, cinder blocks…). It costs less than building new, and the building visibly changes (chimney, forge…).
- New buildings are built from materials (wood, cinder block, concrete) in tiers, and higher tiers look different. Several styles per building type later; keep it simple first.
- It must look realistic, not like Roblox. Buildings at real size.
- Taking a building is a ladder, driven by right-clicking a building in the RTS view with a squad selected:
  1. **Assault building** if enemies are inside; **Loot building** if it's empty (more options later).
  2. **Barricade building:** the squad walks in, clears it room by room (animated), then boards up the windows (animated hammering). No fence at this stage.
  3. **Set up outpost:** they place a table with a radio inside (like the radio that starts a HAB in Squad). That creates the base and unlocks the base builder menu.
  4. **Upgrade:** right-click again to upgrade, up to 10 levels. Fences and walls are not free: you build them yourself with the base builder.
  - Later in the game, a base can be built from a template.

## Map
- A smaller test map. Not a street grid.
- Natural terrain: hills, a lake and good nature, as realistic as a voxel game allows.
- One small town or city. A quiet DayZ feel.

## Carried over from earlier
- Voxel characters at concept-art quality. A new 1.5 cm voxel builder is in the game. **Open bug**: pinhole speckles on characters in game. They show even with post-processing and shadows off, so the cause is in the geometry. The test was paused mid-investigation; the test script is t34.js in the scratchpad.
- Still to do: team-colored outlines, golden-hour lighting, a war-torn city, voxel vehicles and props, interiors like the kitchen concept, the artifact update and the roadmap update.


## Lore: the train (Dec 17)

The game starts on the East Coast. A train is the way out: it carries great loot, and the player rebuilds and customizes it until it can make it across the country. Reaching the West Coast unlocks new regions and brings first contact with the military: the Marines and an aircraft carrier.

## References and positioning (Dec 18)

- **Ebbtide** (ProjectAlive, solo dev, unreleased; about 100k Steam wishlists in 3 days): real-time zombie strategy, LA, carrier task force, air support, huge hordes, take over one soldier in first or third person. Basically our late game. Look: **very simple flat-colour low-poly models, high angled camera, strong sun shadows, lots of tiny people, pixel-font UI.** Lesson: simple models + great lighting + scale reads beautifully from above.
- **As One We Survive** (low-poly survival, top-down): simple low-poly props on a **rich ground**: dense grass, wildflowers, pebbles, golden-hour light, soft fog, a campfire pool of light at night. Lesson: grass, ground clutter and light do the work, not detailed models.
- **Pestbound** (pestbound.com): another low-poly reference, not reviewed yet.
- **Our position:** Ebbtide's scale + Project Zomboid's granularity + State of Decay's colony. You **start solo** and grow to an army. The solo game must be the best part: **first- and third-person combat that feels better than Project Zomboid** (Zomboid's combat is weak). Study the best third-person shooters and melee games for feel: aim, recoil, hit reactions, shoves, stamina, dodges.
- Art direction stays low-poly. Push: simple models, strong sun and shadows, dense grass and ground clutter, readable from the high camera.

## Regions and the early-access roadmap (Dec 18)

- One giant world, split into **regions** (East Coast town first, then city, military base and airport, desert, West Coast with the Marines and the carrier). Regions reuse shared packs, recoloured and re-dressed per region, plus a generator for nature and layout (backlog W9).
- **Early access ships with one region.** The others are visible on the map but locked; travel unlocks them in play (train east to west, later boat and plane).
- **Public roadmap tied to support:** each sales milestone funds the next region and its asset packs. Word it as goals, not promises (Steam early-access rules).

## Synty asset plan (Dec 18)

- Buy from **syntystore.com**, not the Unity Asset Store: Synty's own one-time licence is not limited by engine (Godot is fine; some packs ship a Godot version). Unity Asset Store copies fall under Unity's EULA.
- **MVP buy (region 1 only), about $235-420 depending on sales:** POLYGON Town (houses, suburb), POLYGON City Zombies (zombies + survivors), POLYGON Military (soldiers, guns, vehicles, helicopters). Add POLYGON Apocalypse (barricades, wrecks, ruins) when it is on sale.
- Watch for a Synty **Humble Bundle** (the last one was about $30 for many packs) before buying anything.
- The Synty Pass subscription (about $30-40/month) covers development only while active; risky for a multi-year early access. Prefer one-time licences.
- Quaternius and our AI pipeline fill gaps, recoloured to match.
- Licence care: never put Synty source files in a public place. The repo stays private; a public web demo must not serve the raw model files (use the packed Godot export, or keep the web link private).

## The target scene (Dec 18, drawn on the POLYGON Apocalypse screenshot)

High camera over a ruined downtown. Your squad (cyan) is selected with a drag lasso, already in cover behind a car, shooting zombies (green) tactically. Right-click a building, "Loot": they go in and loot it, animated. Another faction (orange) has banded together on its own and drives a transport truck. A small friendly gang (blue) holds a rooftop: tent, a bit of food, a plank bridge they built to the next roof, shooting into the street. You can walk over and talk to them. Everyone has free will and is just surviving (see `docs/colony-design.md`).

## NPC voices: pre-recorded library, not live (Dec 18)

- Write a line library (barks, greetings, trade, orders, fear, jokes, about 1,000+ lines), generate each line **once** per voice with ElevenLabs (or a free open-source voice model on the Runpod pod), and ship them as sound files. Playback costs nothing.
- Multiply voices cheaply: a few dozen base voices x small pitch/speed/filter changes per NPC.
- The NPC brain picks the right line (by intent, mood, personality); only rare unique lines would ever need live generation, cached after first use.
- Rough cost: 1,000 lines x about 60 characters = 60k characters, inside one month of ElevenLabs' cheaper paid tier (check current prices; commercial use needs a paid plan). 20 voices x 300 lines is about 360k characters, a higher tier for a month or two. An open-source voice model on the pod is pennies.
