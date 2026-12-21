# Zombie looks: grounded crowds, zoned oddballs, "zombify" any NPC (user, Dec 21)

User's words (typed): the football/comic looks "could still use them, but on certain parts of the map. Sparingly. I don't want that in every crowd." And: "can we take regular NPCs and put blood on them and wrap them in zombie stuff? Can we convert regular NPCs to zombies?"
Context: he finds the Synty crowd cartoonish and prefers realism (see INDEX art-direction row).

## 1. Look pools by zone (data)
- Default crowd pool = grounded looks only (police, military, paramedic, firefighter, roadworker, hobo, business, family, grandparents, hoodie/jacket, shopkeeper, prisoner, patient).
- Comic/odd looks (footballer, jock, cheerleader, clown, hot-dog suit, bride, bellboy, gamer girl, fast-food, summer girl, diver...) live in **zone pools** tied to places: stadium/sports area, school, fairground, restaurant, beach, hospital (patients), prison (prisoners). A zone (map editor Zone tool) names a look pool and a weight; outside zones they never appear, or at most ~1 in 100.
- Pools are JSON/.tres: `look_pools.json` {pool: [{look, weight}]}, zone -> pool, default pool.

## 2. Zombify: any NPC model becomes a zombie
- Take the regular survivor/NPC character (Polyart people, Synty character packs) and apply a **zombify layer** instead of needing a separate zombie model: pallor/desaturation tint, blood (a blood mask multiplied over the outfit, splat decals at chest/mouth/hands), wounds/torn cloth (extra overlay meshes or texture masks), dirt, milky eyes; stage 1-3 (fresh, rotted, burnt).
- One shader/material parameter set per zombie (`zombify_level`, `blood_amount`, `dirt`), data-driven, per-zombie randomised; works on any outfit so every NPC look becomes a zombie look.
- **Runtime conversion:** a bitten/killed NPC or survivor turns into a zombie keeping their outfit, with the zombify layer applied (the infection mechanic for colony/RTS later).
- Perf: material instance parameters only, shared materials per level, no extra meshes at far tier; impostors keep the tint.

## Owners and order
Zombies · Behaviour (look pools + zombify layer, with Characters/Gear knowledge of Polyart outfits), Map Editor (zone look-pool field), Atmosphere (blood/dirt shader help if asked), Animation unaffected. First pass: grounded default pool and the zombify shader parameters on one test NPC, then zone pools.
