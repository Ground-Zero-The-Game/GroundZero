# Playtest 2026-12-20 18:21 (user clip, 24 s): Creative mode, horde

Build: **v0.3.662** (menu still shows the old faceted globe, so this build is BEFORE: body collision grid, staggered arrival, 45 m spawn rule, fog 30 m clear, snowball design). Sheet: `2026-12-21-horde-creative-v0.3.662.jpg`.
User said: this is "how bad the horde system is".

## What the frames show
- Menu: Play/Survival/Creative; Creative start with "Extra squads 1"; clean flow into the game.
- Third person, night street, objectives panel, HUD. Zombie counter in the corner climbs 6 -> 15 -> 27 -> 33 -> 43 -> 44 -> 45 in about 15 s, so ~40 zombies spawn/arrive within seconds.
- By frame 7 the player is swamped: zombies on every side, point blank, bodies overlapping each other (no separation), a solid mass filling the screen. HP 100 -> 89 -> 71 -> 56 -> 38 -> 12 in about 10 s; screen goes red.
- Zombies are all the same few outfits (orange jerseys, suits), reading as a crowd of identical clones standing/pressing, not a flowing surge. No visible flow, climbing, or piling; they just clump on the player.
- Player is in the middle of the street with nowhere to go; no warning, no approach from a distance, no gap to shoot into.
- "[E] Break the barricaded door" prompt visible while swamped.

## Why it is bad (HQ reading)
1. Arrival: dozens at once next to the player, not a horde coming from far. (Fixed in part since: staggered arrival, 45 m rule, fog.)
2. Overlap: bodies stack inside each other (body grid has since landed, check).
3. No readable mass movement: needs the surge + snowball (docs/design-horde-snowball.md) and climb/pile (docs/references/hordes/README.md).
4. Damage is instant and unavoidable (12 HP in 10 s): no time to react; consider attack pacing, only front ring attacks, knock-back/stagger.
5. Variety: few outfits.

## Asks
- Zombies · Spawning/Behaviour: re-test this exact scenario on current main (Creative, extra squad 1, stand in the street) and report whether 1-4 are fixed; attack ring limit (max N attackers at once) and a warning/approach time are new items.
- Please ask user for a newer build clip after the next itch build.
