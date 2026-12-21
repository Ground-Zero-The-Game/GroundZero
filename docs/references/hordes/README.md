# Horde reference 1: Steam trailer clip (user, Dec 21, 12 s, `Steam_2026-12-20_18-17-58.mp4`)

Sheet: `steam-trailer-1-sheet.jpg` (4 frames). Clip lives with the user / Drive Playtests; ask for it if needed.

What the user meant: "zombie hordes and eventually napalm, this is what I mean."

What I see in the frames (HQ reading, not the user's words):
1. **Scale:** hundreds of zombies at once, seen from a high/overhead camera, filling plazas, streets and rooftops. Individuals read as small dark figures moving as a mass, not as a few big models.
2. **Density and flow:** the crowd pours along streets and through gaps, packed shoulder to shoulder, not spaced out or in a wall. Clumps, stragglers and thin trails all at once.
3. **Napalm/explosion:** a big fire blast in a street with burning cars, the crowd near it scattered and thrown, a second blast behind. Orange light lights the whole street and buildings.
4. **Setting:** bright tropical day, palm trees, colourful buildings, strong readable colour; and a night street with neon and warm lamps. Clear silhouettes against the ground in both.

Targets for threads (measurable where possible):
- Zombies: many hundreds on screen from the RTS/high view using the far tier (impostors/instancing); crowd flows around obstacles and through gaps; mixed gaits and spacing (already started: staggered arrivals).
- RTS/Atmosphere: napalm/fire blast effect with light, burning vehicles, crowd reaction (knock back/scatter/burn), cheap enough for hundreds of zombies (performance rules).
- Art: readable dark silhouettes against light ground; strong colour.
Owners: Zombies · Spawning (crowd and tiers), Zombies · Behaviour (reactions), Atmosphere (fire light), Weapons (napalm weapon later).

## User's own words (typed, Dec 21)
"Do you see how the zombies are like kind of running? They're running together. That's the hordes I mean. And they're climbing fences and their bodies are stacking."

So the target behaviour is:
1. **Run together as one mass** (a pack surging the same way), not a staggered trickle. Note: this differs from the earlier "not a lockstep wall" fix; the goal is a coherent surge with per-zombie variation (speed, delay, path offset) so it reads as a flood, not a formation.
2. **Climb fences/barriers** (they reach a barrier and go over it, using the vault/climb clips and nav links).
3. **Bodies stack/pile up** at a barrier or wall: zombies climb over each other, forming a pile that others use to get over (frame in `steam-trailer-1-sheet2.jpg`, row 4 left: dense pile of zombies against a metal wall/fence while defenders shoot from above).

HQ note: the clip is mostly a gallery of stills, so motion is described by the user; I can see only the pile at the fence.
Owners: Zombies · Spawning (surge/crowd), Zombies · Behaviour (climb, pile-up), Animation (climb/vault clips), World · Systems (nav links for fences).
