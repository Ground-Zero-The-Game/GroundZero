# Ground Zero backlog (from the user, Dec 17)

The user's direction, sorted by thread. Each thread takes its section. Big items get broken into small, mergeable steps.

## Art direction v3: low-poly "polyart"
- **Locked in:** Denys Almaral's *Polyart Zombies* (10 zombies, 10 animations). His *Casual Male* and *Casual Female* are the two base bodies.
  - The files are in `assets/polyart/`: glTF, 38-bone rigs, about 1.6k triangles each, plus his free walk, run, jog and idle animations.
  - License: Sketchfab Free Standard (OK in a game you sell; don't redistribute the raw files, so keep the repo private).
- **One look for everything:** characters, gear, buildings and nature must look like one game and not like stitched-together packs. Prefer more assets from the same author.
- **His colours are too vibrant.** Re-grade them to realistic, muted, post-apocalyptic tones.
- **Claude builds the gear and weapons in his flat-shaded style:** clothing layers, helmets, plate carriers, packs, rifles, pistols, melee weapons, radios.
- **Beauty is the top priority.** Valheim-level low poly: gorgeous trees, wind moving through grass and leaves, overgrown ivy, golden light, cozy and immersive, never an eyesore.
- **Realistic scale:** doors, houses, cars and people must all match human scale. Cars are too small right now, doors too big and houses too small.

## Characters (`characters/`)
1. Put the polyart male and female bodies into the game with GPU-friendly animation: walk, run, jog and idle now; rifle, crouch and melee later from Mixamo.
2. Put the polyart zombies into the game, with grunts and roars.
3. Customization: modular gear slots on the two bodies, colour palettes, hundreds of variants, quick squad presets. A 3D weapon editor with attachments comes later.
4. Detail levels for 100+ commanded units in RTS.
5. Team colours: in RTS at max zoom, highlight friendlies in the faction colour. The player picks their faction colour in settings; later a custom flag and colour, unlocked at a story milestone.

## Command & AI (`command/`)
1. **CQB room clearing:** soldiers following you stack up at the door and clear uncleared buildings using real US military CQB drills. Cleared buildings get no stack-up. Civilians clear rooms too, but untrained: cautious and scared.
2. **Living AI people:** every NPC is an LLM-driven character with a name, backstory, personality, needs (hunger, thirst, ammo, morale) and goals. Example: Jared, an ex-cop down to 3 bullets.
   - Free-form voice conversations; voice input already exists. No 3-line dialogue menus.
   - Tone matters: insult someone and they won't join. Humour is welcome.
   - Enemies shout before firing.
3. **AI learns from AI:** skills spread through time spent together. A civilian who clears houses with a soldier gets better at it and can later teach others.
4. **Emergent factions:** NPCs can band together into factions on their own instead of hard-wired relations. They ambush, rob and raid the player, so they're unpredictable.
5. **Vehicle patrols:** each faction runs patrols, e.g. 4 soldiers walking beside a technical along routes shown on the map. The player meets them in solo survival, before RTS unlocks.
6. **RTS map:** front lines and territory borders, fog of war, and unknown factions shown as "?" until contact.
7. **Radios** are loot that unlocks communication, e.g. remote orders and squad comms.

## World (`world/`)
1. Valheim-level beauty and atmosphere (see Art direction v3), at realistic scale.
2. **Furniture is solid:** no walking through bookshelves or other furniture.
3. **Drywall is concealment, not cover:** bullets leave a small hole and pass through, instead of cutting a block out of the wall.
4. **A living ambience:** distant gunfire, screams, zombie groans, jets flying bombing runs miles away.
5. **Huge maps** (bigger than DayZ and Project Zomboid) built in streamed regions. The small test map stays for now.
6. **Set-piece encounters:**
   - a survivor on a bus roof surrounded by zombies;
   - Dawn of the Dead-style rooftop snipers drinking beer;
   - a World War Z skyscraper with zombies piling up to the roof, defended with LMGs. Rescuing them by Black Hawk with a door gun brings them, and their base, into your faction as a vassal.

## Core / Foundation (`core/`)
1. **Crosshair accuracy:** bullets don't go where the crosshair points. Fix the aim ray.
2. **Cameras:** a first-person option alongside third person. An auto bird's-eye view inside buildings, on by default and switchable in the pause-menu settings.
3. **Tab into RTS** puts the camera above the last character you controlled, high enough to see them clearly.
4. **Settings:** faction colour picker, camera options.

## Loot & Economy (`economy/`)
1. Looting is a core reward: many tiers, legendary items to hunt for all game, and loot worth finding even in the endgame.
2. **Tarkov-level risk:** dying drops everything you carry. Recovering your body is possible but dangerous. Store valuables at base.
3. A hard, Project Zomboid-style survival climb. Roughly 1–2 in-game months to reach a couple dozen survivors, then RTS. A long, Ark-like progression.
4. **Outpost supply chains**, e.g. hunting and fishing outposts, porters, a smokehouse so food doesn't spoil, and trade routes into town.

## Bases (`bases/`)
1. Detailed base building. Example: an HQ in the courthouse with rooftop water catchers, solar panels, a radio antenna and satellite dish, sandbagged .50 cals and a helipad; a greenhouse and electrified fence in the parking lot; watchtowers and a generator.
2. **Generated templates that scale:** pick a building and the base is generated around it, using its surroundings and terrain. It has 10 tiers, and tier 10 is a national HQ (like Total War settlements and Bannerlord).

## Process
- Treat production as an assembly line: many small threads, each owning one objective, all feeding the finished game. Run as many in parallel as the budget allows.
- Goal: ship on Steam (Early Access first), aiming for $1M in revenue.
