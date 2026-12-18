# Colony & Emergent NPC Design (Dec 18)

Owner: **Colony thread** (`GZ · Colony`). Status: design agreed by Justin on a voice call; nothing built yet. This doc is the contract for every thread that touches NPCs, factions, bases or loot.

## The vision in one paragraph

A new game is a **clean slate: day zero, the end of the world.** No factions exist when you spawn. You wake up in the city or on the outskirts, and the world is already alive: people are looting, hiding, helping, stealing, banding together. Bandits, gangs and settlements **form on their own** during play. Nobody scripted "a faction appears at minute 15"; it happens because NPCs have needs, personalities, memories and free will inside the world we build. Every run is different and the player can't predict it, which is the risk and the fun. NPCs are never idle props: like Red Dead 2, they are always *doing* something (eating, hauling, repairing, patrolling, arguing, sleeping, scavenging).

## Principles

1. **Emergence over scripting.** No hand-placed factions, no timed events. We build the world, the needs and the decision system. Behaviour falls out of them.
2. **Always doing something.** An NPC with no urgent goal still picks a believable task. Standing still is a bug.
3. **Grounded in real psychology** (below), because it gives believable, game-friendly behaviour for free.
4. **Data-driven.** Needs, traits, actions and scores are data tables, so we can tune without rewriting code.
5. **Cheap at scale.** Hundreds of NPCs on screen, thousands in the world. Use level of detail for the mind too (see Performance).
6. **Placeholders first** (CLAUDE.md Rule 1). Each action is a named animation state; the art comes later.
7. **Engine-agnostic design.** Justin chose Godot 4 (Dec 18, pending HQ's one-street test). Write the brain as plain data plus small systems that port 1:1.

## The psychology we build on

| Source | What it gives us |
|---|---|
| **Maslow's hierarchy** | The needs ladder: physiological (food, water, sleep, warmth) → safety (shelter, health, security) → belonging (family, friends, group) → esteem (status, respect, role) → purpose. Lower needs override higher ones when they get urgent. |
| **Big Five (OCEAN)** | Each NPC has five traits 0..1: Openness, Conscientiousness, Extraversion, Agreeableness, Neuroticism. Same situation, different reaction: a high-N, low-A person panics or hoards; a high-A, high-C person organises the group. |
| **Disaster research** | After catastrophes most people cooperate, share and help strangers (the "therapeutic community"); only a small minority turns predatory. So the starting mix is mostly helpers, a few opportunists, a very few predators. Panic and looting are real but rarer than movies suggest. Cooperation is the default; scarcity and betrayal push people away from it. |
| **Dunbar's number** | A person can keep about 150 relationships, with layers around 5 (closest), 15, 50 and 150. Groups above about 150 get strained and **split**, which is how factions fracture and new ones form naturally. |
| **Social identity / in-group bias** | People favour "us" over "them" quickly. Shared hardship bonds; a visible enemy hardens the group. Drives faction loyalty and conflict. |
| **Stress and trauma** | Repeated hunger, fear and loss lower morale and raise irritability. Breakdowns, desertion and violence become likelier. Safety and routine recover it. |

## NPC mind: the model

Every NPC is a data record. No two are the same.

```
Person
  identity   name, age, background (job before the fall), skills
  traits     O C E A N              (Big Five, 0..1, set at spawn, drift slowly)
  needs      hunger, thirst, sleep, warmth, health,
             safety, belonging, status, purpose      (each 0..1 urgency)
  state      mood, stress, morale, injuries, carried items
  memory     events: who helped/hurt me, where food/danger was, who I trust
  relations  per-person: trust, affection, fear, debt (grows into factions)
  group      group id (or none), role in group
  goal       current intention + the action plan serving it
```

### Decision loop (utility AI)

Each NPC re-thinks every few seconds (staggered, not every frame):

1. Update needs (they rise over time; actions reduce them).
2. Score every available action: `score = Σ(need urgency × how much the action satisfies it) × personality fit × situation modifiers − risk × (1 − boldness)`.
3. Pick the best (with a little noise so they aren't robotic), commit for a minimum time so they don't flip-flop, then run it as a sequence of steps (go to, do, return).
4. Record the outcome in memory; adjust relationships and mood.

Maslow gives the weights: a starving NPC ignores status; a safe, fed one starts caring about belonging and purpose.

### Action library (all data, each maps to a named animation state)

- **Survive:** forage, scavenge a building, drink, cook, eat, sleep, warm up, treat wound, hide, flee.
- **Work (colony):** haul, build, repair wall, farm, guard post, patrol, craft at workshop, trade at market.
- **Social:** talk, share food, comfort, argue, recruit, trade, gossip (spreads memory and reputation), pray/rest together.
- **Conflict:** threaten, steal, ambush, raid, defend, surrender, execute orders.
- **Idle-with-life:** sit by fire, lean, smoke, clean weapon, look around, wander the base. Used when nothing urgent scores high.

New actions are rows in a table: needs satisfied, requirements, duration, animation state, risk.

## How factions emerge (nothing pre-spawned)

1. **Day zero:** spawn individuals and a few families/pairs with traits, skills and relationships. No faction exists.
2. **Bonds form** from shared experience: sharing food, fighting side by side and surviving together raise trust and affection. Betrayal and theft lower them.
3. **Groups form** when 3+ NPCs have mutual trust and a shared need (shelter, food, protection). One becomes the **leader** (highest mix of Conscientiousness, Extraversion and respect from the others).
4. **A group claims a base** (using the existing Bases takeover ladder) and gets a name, colour and territory. It now exists in `FAC` like any faction.
5. **Ideology/style emerges** from the members' average traits and circumstances: high-A groups trade and welcome strangers; low-A, high-scarcity groups raid. Predators band into bandit gangs; helpers into settlements.
6. **Growth and strain:** groups recruit, trade and war. Past about 150 members, or when leadership loses trust, the group **splits** and a new faction forms.
7. **Relations between groups** use the same trust/fear/debt numbers, scaled up, so alliances, trade and war arise from the same rules.

The player is one more person in this system: every faction reacts to what you do (reputation lives in memory and gossip, not a fixed table).

## Free will, within the world we build

- NPCs choose their own goals from their needs, traits and memory. We set the **rules of the world** (resources, danger, day/night, weather, scarcity), not the story.
- We *can* hand specific NPCs a **situation** (a doctor with a sick child, a deserter with stolen ammo) as a starting condition. Their decisions from there are their own. These are authored seeds, not scripts.
- Randomness is in the spawn (traits, skills, relationships, locations), so no two runs match.

## Performance: levels of detail for the mind

Hundreds on screen, thousands in the world. Same idea as model LOD:

| Level | Where | What runs |
|---|---|---|
| **Full** | Near the player / in view | Full decision loop, pathing, animation, conversation. |
| **Simple** | Mid distance / on the map | Slower think rate, abstract movement along routes, needs still tick. |
| **Abstract** | Far away | No bodies. Group-level simulation: food stocks, morale, raids and trade resolved by formula, with individuals rolled up into statistics and "hydrated" back into bodies when the player approaches. |

Rules: stagger thinking across frames, cap thinks per frame, spatial hashing for "who is near me", and no per-NPC allocations in the loop.

## What each thread gets from this

| Thread | Needs from / gives to Colony |
|---|---|
| **Command & AI** (`command/`) | Owns the brain code. Today's `ai.js` is scripted factions; it migrates to this model. Orders (`orders.js`) become one input to the utility scores: a loyal NPC weights the leader's orders highly, a stressed or disloyal one may not obey. |
| **Characters / Animations** | A named state per action (see library). Placeholder bobs and slides are fine now. Needed soon: sit, eat, drink, sleep, talk, haul-carry, repair, cook, smoke, look-around, flee, cower. |
| **Loot & Economy** | Items must expose what needs they satisfy (food → hunger, bandage → health). Markets and trade become NPC actions. Scarcity drives behaviour, so spawn rates matter. |
| **Bases** | Buildings advertise what they offer (bed → sleep, kitchen → cook, workshop → craft, wall → guard). NPCs find the nearest fitting "affordance". Base claiming becomes a group action. |
| **World** | Interiors and props with usable spots (beds, benches, fires). Navigation including doors and gates (`nav.js`). Places NPCs naturally gather. |
| **Core / Foundation** | A fixed small NPC data schema (below), save/load of NPC minds, time-of-day. |
| **Weapons / Combat** | Fear and morale respond to being shot at; conflict actions call existing combat. |
| **HQ** | Engine decision (Godot). Keep this design data-first so it ports. |

## Data contract (proposed; Foundation to confirm)

Extends the current entity fields (`id, zed, fac, x, z, y, lv, hp, max, inv, home, order, tgt`) without breaking them.

```js
e.mind = {
  traits: {O,C,E,A,N},        // 0..1
  needs:  {hunger,thirst,sleep,warmth,health,safety,belonging,status,purpose},
  mood: 0, stress: 0, morale: 0,
  goal: null,                  // {action, target, until}
  mem: [],                     // capped ring buffer of events
  rel: {},                     // otherId -> {trust,affection,fear,debt}
  grp: null, role: null        // group id and role (leader, guard, hauler...)
}
```

Systems are objects, one per concern (`MIND`, `NEEDS`, `ACTIONS`, `SOCIAL`, `GROUPS`), e.g. `const ACTIONS={...}` data table plus `MIND.think(e)`. Check for name clashes before adding globals.

## Build order (phases)

Each phase is small, testable, and ships on its own.

1. **C1 Needs and idle life.** Needs tick; colonists pick from a small action list (eat, drink, sleep, haul, idle-with-life). Nobody stands still. Replaces today's fixed jobs in `economy/colony.js`.
2. **C2 Traits and utility AI.** Big Five at spawn; scoring with personality; commit times; staggered thinking.
3. **C3 Memory and relationships.** Trust/fear/affection, gossip, reputation toward the player.
4. **C4 Day-zero world.** Clean-slate spawn of individuals and pairs across the map with the disaster-research mix of helpers, opportunists and predators. No pre-made factions.
5. **C5 Group formation.** Bonding → groups → leader → claim a base → named faction in `FAC`.
6. **C6 Faction life.** Recruiting, trade, raids, splits (Dunbar), diplomacy from the same numbers.
7. **C7 Mind LOD.** Abstract far-away simulation and hydration.
8. **C8 Authored seeds.** Optional situations for specific NPCs.

## Open questions for Justin

- How hostile should the default world be? (Disaster research says mostly cooperative; games usually feel better with more danger. A difficulty slider that shifts the helper/predator mix is cheap.)
- Permadeath for NPCs, and do their memories and grudges persist across your death/respawn?
- Should NPCs ever have spoken dialogue (barks only, full conversations, or LLM-driven later)?
- How much of the sim should keep running while you are off-map?

## Sources to read (for whoever builds it)

Maslow, "A Theory of Human Motivation" (1943); Big Five / OCEAN personality (Costa and McCrae); Rebecca Solnit, *A Paradise Built in Hell*, and the Disaster Research Center (Delaware) findings on post-disaster cooperation; Robin Dunbar on group size; Tajfel on social identity; game references: RimWorld (storyteller, needs, mood), Dwarf Fortress (personality and memory), Kenshi (factions), The Sims (needs and smart objects), Red Dead 2 (always-busy NPCs).
