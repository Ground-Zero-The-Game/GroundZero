# Kickoff messages for parallel threads

Open one Claude Code session per thread with the `Ground-Zero-The-Game/groundzero` repo selected, then paste its message.
- In cloud sessions on claude.ai/code, each session gets its own copy of the repo.
- On a desktop machine, use the desktop app or `claude --worktree <name>`.

Run 3 at a time: **Characters, World, Loot & Economy**. Start **Bases** and **Command & AI** after those have merged once.

---

## 1. Characters
> You're the **Characters** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `characters/` (small hooks in `core/` are OK if listed when merging), on a branch named `characters`.
>
> Goals, in order:
> 1. Fix the pinhole speckles on posed characters in game (see Known open issues in CLAUDE.md). Check with `node tools/lineup.js`.
> 2. Bring characters to the quality of the concept art and a MagicaVoxel-style hand-painted voxel dwarf: chunky figurine proportions, painted per-voxel tones, readable faces, detailed gear. Zombies get blocky heads and glowing eyes.
> 3. Cut the cost of the nearest detail level.
> 4. Add team-coloured outlines around units, like the concept battle art.
> 5. Lay the groundwork for customization: per-person outfit and armor and weapon slots, plus quick squad-wide loadout presets.
>
> Run `node tools/smoke.js` before every merge to main, and merge often.

## 2. World
> You're the **World** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `world/` (small hooks in `core/` are OK if listed when merging), on a branch named `world`.
>
> Goals, in order:
> 1. Replace the big street-grid test map with a smaller natural map, DayZ in feel: rolling voxel hills, a lake, forests and fields, and one small town with roads that follow the land. Keep buildings enterable and destructible, with navigation working.
> 2. Golden-hour cinematic lighting and atmosphere like the concept art.
> 3. War-torn details: damaged buildings, rubble, craters, burnt cars, clutter, overgrowth, smoke.
> 4. Keep performance smooth, using the quality presets and frame cap.
>
> Run `node tools/smoke.js` before every merge to main, and merge often.

## 3. Loot & Economy
> You're the **Loot & Economy** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `economy/` (small hooks in `core/` are OK if listed when merging), on a branch named `economy`.
>
> Goals, in order:
> 1. An item database to replace the 5 basic resources. It should have categories (weapons, ammo, armor, clothing, tools, food, fuel, medical, materials) and old-world vs new-world items, with rarity, weight, value and region of origin (start with US items and leave room for Russia and others). Keep `RES`-based code working while you migrate it.
> 2. Loot: items spawn in buildings and crates and on the dead.
> 3. Workshops and production chains, e.g. a blacksmith turns scrap into knives and axes. NPC crafters make gear in bulk to arm colonists.
> 4. Bannerlord-style regional markets: every colony and settlement has its own supply, demand and prices that react to trade, so buying cheap in one place and selling high in another earns profit.
> 5. Later: a 3D weapon editor with attachments.
>
> Run `node tools/smoke.js` before every merge to main, and merge often.

## 4. Bases (start after the first merges)
> You're the **Bases** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `bases/`, on a branch named `bases`.
>
> Goals:
> 1. Replace the ring walls and box facilities with real buildings you place: workshop, blacksmith, barracks, training ground, storage, beds, and walls and gates with defenses.
> 2. Placement UI with snapping and costs.
> 3. Reusable base templates for later in the game, so bases don't need to be hand-designed at scale.

## 5. Command & AI (start after the first merges)
> You're the **Command & AI** thread for Ground Zero. Read `CLAUDE.md` and `docs/vision-notes.md`. Work only in `command/`, on a branch named `command`.
>
> Goals:
> 1. Squads with formations and orders.
> 2. Smarter NPC and faction AI (cover, guerrilla tactics, faction goals).
> 3. A map view for strategic control.
> 4. Scaling toward very large unit counts.
