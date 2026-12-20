# Steam page plan: page up Jan 1, launch February (APPROVED by user in HQ chat, Dec 20: "Give out the full 10 day Steam plan so that everybody has context… everybody has their own way of contributing")
User's goal (relayed by the RTS thread, his typed words): a 10-day plan to have playable content for a Steam page at New Year; launch in February. Wants: State of Decay style play, Project Zomboid loot depth, drivable vehicles, a solid zombie system, locked animations and weapons, outpost base building, recruitable NPCs, one hard-coded enemy faction.

## What a Steam page actually needs (not the whole game)
Capsule art, 5+ screenshots, a 30-60 s trailer, short text, tags, a release date ("coming soon"), $100 app fee, store review (can take days; start it by Dec 27). The page needs a game that LOOKS right in the shots/trailer and a build that does not crash. It does not need every feature finished. Features not ready go under "coming soon", not in the shots.

## HQ view of realistic scope for Jan 1 (show these as the product)
IN (must look great): rainy overcast city with a huge zombie crowd (tiers), first/third person gunplay with a few locked weapons and melee, RTS squad with line-draw + cover ghosts, looting buildings (containers, room-by-room clear), vaulting, creative mode, steady 60 FPS on Medium.
IN (thin vertical slice, one each): outpost = claim one building, board windows, place a few base pieces; recruiting = 3-4 survivors who join (hard to recruit, lonely start).
OUT for Jan 1 (list as "coming soon", real work in Feb-Mar): drivable vehicles, living enemy faction/economy, full base builder, world-sim beyond zombies. If there is time at D9: ONE of vehicle OR faction hut, not both. HQ recommendation: neither; instead polish.

## Day plan (Dec 21-30; page up Jan 1)
- D1-2 (Dec 21-22): FREEZE + FIX. CI always green (no flakes), perf budgets met (60 FPS Medium target), Jolt decision, itch build tested by user. Pick the trailer shot list. Owners: all; HQ checks CI.
- D3-4: ZOMBIES crowd tiers + hit reactions; ANIMATION locks the gun/melee set (idle/aim/fire/reload/swing/vault); WEAPONS locks 3-4 guns + 4 melee, ammo scarcity numbers.
- D5-6: LOOT depth: World containers in houses (I3/M3), loot tables, inventory UI, search animation, RTS room-clear + loot jobs polished.
- D7-8: OUTPOST + RECRUIT: claim a building, barricade slots, a few base pieces; 3-4 wandering survivors who can be recruited (hard), join the squad. RTS + World + UI.
- D9: ATMOSPHERE/UI polish for capture (rain, fog, lamps, HUD); fix the top bugs the user finds. (Vehicle OR faction hut only if everything above is green.)
- D10 (Dec 30): CAPTURE: screenshots, trailer, page text, capsule art; submit store review; tag a release build on itch.

## Risks
Perf (25 FPS on user's PC today), flaky CI, first-person polish splitting effort, budget ($500 total; ~$5 per thread per task). Honest note: full base building, vehicles and a living faction are months, not 10 days.

## Who contributes what (every thread; read this, then take your row)
Standing rules for all: perf rules, smoke green before push, $5 per task stop, assets from the packs (missing -> docs/missing-assets.md), one screenshot per finished feature to HQ (we need trailer material).
- **RTS:** roofs fade when units inside (I5, user asked, overdue), arrow-pose rework, survival solo start + recruit prototype, outpost claim-a-building, room-clear/loot jobs polished, line-draw/cover ghost polish for the trailer.
- **World:** doors that open (I6), separate roof meshes (for I5), container placement in houses, collider trimming/60 FPS, nav MAX_CLIMB fix, zones/streets data for zombie crowd, Jolt merge decision with RTS, launch map layout doc.
- **Zombies:** crowd tiers (near/mid/far), hit reactions by body part (Z14), dismemberment + gore (Z15/16), difficulty data file, take_hit for melee.
- **Weapons:** lock 3-4 guns + 4 melee, melee on the character's back (key 2 draws, key 1 gun), bullet flash fix, ammo scarcity numbers, weapon sounds from Sonniss.
- **Animation:** lock the gun/melee clip set (idle/aim/fire/reload/swing/vault), hit/death clips for Zombies, recruit gestures, melee draw/holster, keep anim cost low.
- **UI:** gear screen G1 (paperdoll), inventory UI, search/loot progress UI, main menu + HUD ready for capture, pack key caps/cursors.
- **Atmosphere:** the rainy overcast look must be capture-ready: rain, fog, lamps, lightning, sounds; sun/fog presets that read well in screenshots and trailer; stay inside perf budgets.
- **Map Editor:** tools to build the outpost + loot houses fast, map data format with World; capture helper (free camera, hide UI, screenshot key) for the trailer.
- **HQ:** CI green, itch builds, the user's testing loop, store page text/art list, trailer shot list, keeps the missing-assets list.
