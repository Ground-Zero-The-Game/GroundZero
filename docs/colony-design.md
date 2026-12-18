# Colony & Emergent NPC Design (Dec 18)

Owner: **Colony thread** (`GZ · Colony`). Status: design agreed by Justin on voice calls (Dec 18); nothing built yet. See **Decisions**. This doc is the contract for every thread that touches NPCs, factions, bases or loot.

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

## Core principle: a real mind, the player's toolbox (Justin, Dec 18)

This is a **science experiment**, not scripted AI. We do **not** program NPCs to do certain things. We give each one a **sentient mind** (needs, personality, memory, free will) and **access to the same tools the player has**. The tools are simple game functions: `pick_up(item)`, `eat`, `drink`, `go_to`, `open_door`, `loot`, `trade(offer)`, `talk(target, words)`, `team_up(target)`, `attack`, `flee`, `build`, `repair`, `join_group`, `claim_base`. The mind decides which to call and when.

- **One action API for player and NPC.** Anything the player can do goes through the same functions, so NPCs can do it too, and body-swap is trivial (a different caller drives the same functions).
- **Each tool is a small, named, validated function** with preconditions and a result the NPC can observe. No hidden NPC-only cheats (no free resources, no seeing through walls).
- **Observation is limited and honest:** NPCs perceive what a person could (sight, hearing, memory, what others tell them), not the whole world state.
- Utility scoring (below) is the baseline decision layer; a language-model brain can sit on top for near NPCs and choose among the same tools. Either way the **tools are the contract**.
- Emergent behaviour (factions, gangs, trade routes) must come from these tools being used, never from special-cased scripts.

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

0. **C0 Shared action API.** Define the tool functions (pick up, eat, go to, trade, talk, team up, attack...) once, for player and NPC alike; move existing player actions onto them.
1. **C1 Needs and idle life.** Needs tick; colonists pick from a small action list (eat, drink, sleep, haul, idle-with-life). Nobody stands still. Replaces today's fixed jobs in `economy/colony.js`.
2. **C2 Traits and utility AI.** Big Five at spawn; scoring with personality; commit times; staggered thinking.
3. **C3 Memory and relationships.** Trust/fear/affection, gossip, reputation toward the player.
4. **C4 Day-zero world.** Clean-slate spawn of individuals and pairs across the map with the disaster-research mix of helpers, opportunists and predators. No pre-made factions.
5. **C5 Group formation.** Bonding → groups → leader → claim a base → named faction in `FAC`.
6. **C6 Faction life.** Recruiting, trade, raids, splits (Dunbar), diplomacy from the same numbers.
7. **C7 Mind LOD.** Abstract far-away simulation and hydration.
8. **C8 Authored seeds.** Optional situations for specific NPCs.

## Decisions (Justin, voice call, Dec 18)

These replace the open questions. Everything here is Justin's call unless marked.

1. **Difficulty: properly hard.** The default world is reasonably hostile: Project Zomboid, Kenshi and Escape from Tarkov levels of challenge. Hard but doable ("still doable"). The challenge is part of the enjoyment and the reward; the loot system ties into it (surviving and finding good loot is the payoff). A difficulty setting can still exist, but the *default* is hard.
2. **NPC death is permanent.**
3. **A new character is a fresh face.** If you die, by default the whole world restarts. Grudges don't carry to a "new you" because the world resets.
4. **Body-swap (core feature).** You can take over any character in your faction ("plug in"). Your main character carries your name. When the main dies you may **continue as another member of your faction** (the world keeps running, and anyone who hated your faction still does) **or restart the game**.
5. **Every NPC talks.** Fully voiced, dynamic, generative dialogue for every NPC, not just important ones. NPCs talk to each other as well as to the player.
6. **The world runs everywhere, cheaply** (tiered simulation below).
7. **Zombies learn and evolve** (below).
8. **Engine: Godot 4.** Justin chose it on the call ("we're gonna run it in Godot"). Still pending: HQ's one-street Godot test (`GZ · HQ · Main` asked, no answer recorded yet).

## Dialogue and voice (generative)

- Every NPC has its **own voice**, fully dynamic and generative, driven by the scenario. Nothing is pre-written lines.
- Each NPC's AI brain can say whatever it needs to reach its goals (ask for food, bargain, lie, warn, recruit, threaten, comfort). We give it **guardrails** (setting, knowledge limits, personality, what it may know and want), then let it speak.
- **AI-to-AI conversation is first class.** NPCs greet, trade, argue and gossip with each other in the zombie apocalypse while chasing survival goals. Then the player walks into the middle of it.
- Conversations feed the same systems as everything else: they change trust, memory and reputation and can start trades, alliances or fights. Speech is an *action* in the utility AI, not decoration.
- **Cost caveat (from the voice assistant, needs real planning):** a live language-model brain plus voice for every NPC costs money and compute. Plan: only NPCs near the player run live voice and language; others use cheaper tiers (below). Needs a budget, latency and fallback plan (cached or template barks when offline or out of budget) before we promise "every NPC talks" at scale.
- Pitch from Justin: "every NPC in this game is sentient and thrown into a zombie post-apocalypse... they program human needs into these NPCs and give them free will." This is the game's hook and the marketing video. Keep it honest and demonstrable.

## How survivors decide to trust each other

- **Reciprocity (tit-for-tat):** start cautious, give a little, and trust grows each time the other pays it back. Betrayal cuts trust sharply and is remembered.
- **Fast first impressions:** is the stranger armed, sharing food, or similar to me (same group, look, behaviour)? Weight by the observer's traits (high Agreeableness trusts faster, high Neuroticism slower).
- Feeds `rel[otherId].trust`, scaled up to group-to-group trust for factions. Gossip spreads reputation, so trust can move without direct contact.

## Tiered simulation (the world is "math" when you're away)

Justin's idea: NPCs far from the camera still exist and live, as numbers. They aren't spawned or rendered. They make simple yes/no economic decisions (trade X for Y? raid? move?). When you come near, they become physically present and continue from where the maths left them. This is how Bannerlord handles armies and caravans. We add a middle tier:

| Tier | Where | Body | Mind | Voice |
|---|---|---|---|---|
| **Math** | Far away, off-screen | None | Statistical/abstract: needs tick, binary economic and travel decisions, group-level events resolved by formula | None |
| **Simple** | Mid distance | Cheap representation, simple movement | Slower think rate, no live language model | Template barks at most |
| **Full** | Around the player / in view | Full body and animation | Full utility AI plus language brain | Full generative voice |

- **Hydration:** switching Math → Simple → Full must restore position, task, needs, mood, relationships and what they were doing. Dehydration writes it back. This is the hard part; design the state so it is *the same record* at every tier.
- The whole world keeps running everywhere. That answers "how much runs off-map": all of it, at low cost.
- Everything stays deterministic enough to debug (seeded randomness per NPC).

## Evolving zombies (artificial natural selection)

- Zombies are **a shell of a human with one desire: brains** (eat people). Deliberately dumb, simple ones-and-zeros brains. But **they learn.** Every NPC, zombies included, can learn and self-correct.
- **Genes per zombie:** speed (walk → sprint), size, strength, when it hunts (day vs night), sensing range, and group behaviour (band together).
- **Selection:** zombies that feed the most pass their traits on. The horde adapts to how players play. Examples Justin wants: they start walking and later sprint; one that ate ten people becomes huge; they learn that **attacking at night works better** (easier to break in), so they start banding up.
- The longer the game runs, the smarter and more adapted they become. This is a difficulty ramp that comes from the simulation, not a timer.
- Design cautions: keep it **readable** (player can tell why zombies changed), **bounded** (caps on speed and size so it stays fair and fun), and cheap (genes are a few numbers; evolve per group or per generation, not per frame). Tie "feeding" into the same needs system.
- Fits the Math tier: unseen zombie populations evolve by formula.

## Brain thread and the simulation lab (Justin, Dec 18)

**Proposal: a new thread called `Brain`** that owns the minds behind every NPC and zombie (needs, traits, memory, decisions, the shared action API, zombie genes) and the tooling to test them. Colony stays the design and faction/colony side; Brain is the engine room.

**Honest wording for the game (agreed):** don't claim "sentient". Say the NPCs are **autonomous and unscripted**: each has its own needs, memories and goals and decides for itself. (Justin liked this.)

**Cost plan for talking (voice assistant's advice, to confirm):**
- Thinking (needs, trust, decisions, zombie genes) runs on simple maths: effectively free, no language model.
- Only dialogue needs a language model. Cheapest: a small local model plus a light local voice on the player's PC, so no per-conversation cost to us. Run it only for the few NPCs near the player; distant "conversations" are just trust going up or down.
- Optional later: a setting like "NPC voices: local or enhanced (cloud)". Cloud costs per use, so keep it opt-in.
- Needs a real check (GPU requirements, model quality, voice latency) before we promise anything.

**The simulation lab (headless experiments):** run the world with no graphics, many times, and learn from the results.
- **Headless, seeded sim.** The simulation must run without rendering: pure data, one `tick(dt)`, seeded random numbers per run, so any run can be replayed exactly. The existing JS `core/sim.js` may already be close; in Godot, use headless mode. Rule for all threads: **sim code must never depend on drawing.**
- **Fast-forward.** Use the Math tier (above) and large timesteps so a game-week runs in seconds. Thousands of *runs* is realistic (parallel across cores, overnight, in the cloud). Thousands of *full-detail* games per second is not; low-detail maths-only runs can be very fast.
- **Metrics log.** Each run records: faction count and timing, deaths and causes, trades, thefts, raids, hunger collapses, average trust, zombie gene averages, time to first faction, survivors at day N.
- **Analysis loop.** Run N seeds, aggregate (consensus and outliers), then an AI (Claude) reads the report, spots problems ("everyone starves by day 3", "no faction ever forms", "zombies hit max speed by day 10"), proposes parameter or rule changes, and re-runs to check. Balancing is data-table tuning: need decay rates, trait mixes, scarcity, zombie gene caps.
- **Automatic tuning:** sweeps and evolutionary search over parameters toward targets (e.g. "first faction by day 2-4, 30-60% survive week one").
- **Replays:** save seed plus log so interesting or buggy runs can be watched later, optionally in a tiny low-graphics view.
- **Neural networks, honestly:** we don't need them to get the behaviour. Utility AI plus tuned parameters gives readable, debuggable minds. Small neural nets or evolved parameter sets are a good fit for **zombie genes** and could later learn tactics (e.g. night attacks) via the lab. Start simple; add learning where the lab shows we need it.

**Rough effort (guess, not a quote):** a minimal headless harness with a metrics log and a seed runner is about one to two focused sessions once the sim is separable from rendering. A first complete mind (C0-C2) that surprises us is several sessions. Budget stays tight, so one task per session as per CLAUDE.md.

## Resolved and still open

Resolved: all four earlier questions (see Decisions).

Still open:
- Voice and language-model provider, cost per NPC-hour and offline fallback.
- Where the player's "main character with your name" and faction membership live in the data (a faction roster with a controlled-by-player flag).
- Whether the world restart keeps any meta-progression (unlocks, cosmetics) between restarts.
- Permadeath edge cases: injuries, revival, and whether killing a leader always splits the faction.
- How zombie evolution is exposed to the player (codex, rumours, visible changes).

## Build order additions

Add to the phases above:
- **C9 Body-swap:** control any faction member; continue-or-restart on main character death.
- **C10 Tiered sim:** Math/Simple/Full with hydration (supersedes the short "Mind LOD" in C7).
- **C11 Zombie evolution:** genes, selection, night-hunting and banding.
- **C12 Generative dialogue:** guardrailed language brain and voice, nearest NPCs first, AI-to-AI talk, budget and fallback.

## Sources to read (for whoever builds it)

Maslow, "A Theory of Human Motivation" (1943); Big Five / OCEAN personality (Costa and McCrae); Rebecca Solnit, *A Paradise Built in Hell*, and the Disaster Research Center (Delaware) findings on post-disaster cooperation; Robin Dunbar on group size; Tajfel on social identity; game references: RimWorld (storyteller, needs, mood), Dwarf Fortress (personality and memory), Kenshi (factions), The Sims (needs and smart objects), Red Dead 2 (always-busy NPCs).
