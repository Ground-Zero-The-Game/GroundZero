# Military contact: the Black Hawk drop (user idea, Dec 20)

**Status: design direction only. Do not build before the Steam slice (D1-D10 plan) unless HQ says so.** Owner for the design: HQ. Later owners listed at the bottom.

## The idea (user's words, tidied)
- Tease helicopters early. A Black Hawk flies in and drops soldiers on a roof. It is a short animated cutscene, keyed to the player entering a certain place on the map. The player witnesses it; the soldiers greet the player.
- Story beat: the player helps the soldiers with something. To return the favour they say "call us anytime": the player unlocks a couple of airstrikes.
- A mission set for the soldiers follows. The more missions done, the more is unlocked (more airstrikes, advisors).
- Later stages: helicopters, tanks, airstrikes, aircraft carrier (the carrier home base is MID game per the user, see `design-global-bases.md`) (island map idea: all pack regions stitched into one island, carrier offshore). See M5 and progression vision in `docs/backlog.md`.

## Soldier squads and advisors
- A soldier inside a civilian squad acts as an **advisor**: the squad gets better tactics.
- A squad made only of soldiers has the **best** tactics (special forces would be better still).
- So squad tactics level = f(share of soldiers / advisor present). Data-driven numbers (accuracy, cover use, flanking, suppression) in a `.tres`, hot-reloadable.

## Pieces (each small)
1. **Cutscene trigger**: an editor-placed trigger zone ("event" object in the Map Editor) that plays a named scripted scene once, saved in the save file.
2. **Helicopter**: placeholder flyby model, rotor sound, soldiers rope/jump onto a roof marker. Rule 1: missing Black Hawk model goes in `docs/asset-requests.md`.
3. **Soldier characters**: Synty Military skins (already in `synty/military-godot`), greeting gestures (animation wishlist).
4. **Favour system**: soldier faction trust number; missions give trust; trust unlocks airstrike calls and advisors.
5. **Airstrike call**: radio call in RTS mode, pick a point, strike lands after a delay (reuse explosion effects).
6. **Squad tactics from composition**: see above.

## Later owners (when scheduled)
World/Map Editor: trigger zones and roof marker. Animation: cutscene clips and gestures. Atmosphere: helicopter flyby, audio, strike effects. RTS: advisor tactics, radio/airstrike. UI: favour/unlock screen.
