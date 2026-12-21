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

## 3. Death turns people into zombies (user, Dec 21, typed: "if a guy died, he would turn into a zombie")
- When any person dies (NPC, colonist, squad member, raider, soldier; not killed-by-fire/destroyed/headshot-clean per rules below), the body can **rise as a zombie** after a delay (e.g. 20-90 s, random), keeping their outfit and name, with the zombify layer applied.
- Data-driven in the zombie stats: `rise_chance` (by cause of death: bitten ~100%, shot e.g. 30-50%, headshot/burnt/explosion 0%), `rise_delay`, optional "twitch" warning so the player can finish the body.
- Counterplay: head shot or destroying the body stops it; the player's own squad dying creates a threat (drama), and loot stays on the body until it rises.
- Perf: only bodies within the active tier are tracked; far deaths resolve by data when the player comes near, no per-body timers far away.
- Hooks: Zombies · Behaviour (rise state, zombie takes outfit from `HUM.look`/look record), RTS/Colony (squad deaths), Weapons (cause of death tag).

## 4. Bite infection timer (user, Dec 21, typed: "Give it like 2 minutes till the bite turns them. Two to 5 minutes.")
- A bite infects the victim (player, NPC, colonist, squad member). The infection counts down a random **2 to 5 minutes** (`infection_min_s` 120, `infection_max_s` 300 in zombie stats), then the victim turns: if still alive they collapse and rise as a zombie with their outfit and the zombify layer; if already dead they rise when the timer ends (replaces the short rise delay for bitten bodies; non-bite deaths keep section 3's chance and delay).
- Needs a visible state: infected icon/timer-free hint (no exact countdown shown to the player by default, a fever/vision effect later), `infected` flag on the entity.
- Counterplay hooks for later: meds/antidote (RES.meds), isolating the infected, the player's own death on infection = game over/respawn rules (decide with user).
- Open questions for the user (not blocking): does the player turn too (game over) or is the player immune? Can infection be cured with meds?
