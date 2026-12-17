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

## Map
- A smaller test map. Not a street grid.
- Natural terrain: hills, a lake and good nature, as realistic as a voxel game allows.
- One small town or city. A quiet DayZ feel.

## Carried over from earlier
- Voxel characters at concept-art quality. A new 1.5 cm voxel builder is in the game. **Open bug**: pinhole speckles on characters in game. They show even with post-processing and shadows off, so the cause is in the geometry. The test was paused mid-investigation; the test script is t34.js in the scratchpad.
- Still to do: team-colored outlines, golden-hour lighting, a war-torn city, voxel vehicles and props, interiors like the kitchen concept, the artifact update and the roadmap update.
