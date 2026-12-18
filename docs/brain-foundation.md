# Brain foundation: the survival needs (Justin, Dec 18)

Kept simple on purpose. We update this list as we go.

| Need | How it works now (`brain/`) |
|---|---|
| **Thirst** | Rises over time. Drink from a bottle or a well. 0 = fine, 1 = dying. No water quality yet. |
| **Food** | Rises over time. Eat apples or rations. No nutrition, vitamins or calories. |
| **Temperature** | One body value: 0 freezing, 0.5 comfy, 1 overheating. Set by weather and day/night, clothing layers, rain wetness, fire and shelter. Cold: put on a jacket or coat, light a fire (needs wood), walk to a lit fire, go indoors. Hot: take layers off, go to shade or indoors. |
| **Sleep** | Rises over time. Rest at a bed. |
| **Health** | Falls from fighting, starving, thirst, freezing or overheating; regrows slowly when fed and comfy. Bandages heal. |

Later (not built): heater (power or fuel), wet clothes drying faster by a fire, sickness, air/smoke, more clothing slots, water quality, nutrition (deliberately not now).
Everything is numbers in `brain/data.js`; run `node brain/lab.js --seeds 1..6 --days 3` to see deaths by cause.

## The simulator (Justin, Dec 18: "this is the whole game now")
The thread is now **Simulator** (folder `brain/`). We build the whole game as a headless 2D simulation first, adding one system at a time (loot, bases, factions, zombies, trade...), and put 3D on top later. It is **not** wired into the game.

- **Map:** `brain/data/map.json` is the game's own town plan (roads, lake, 29 buildings) exported once with `node brain/tools/export-map.js`. Re-export when World changes the map.
- **Buildings and loot:** each building has stock by kind (grocery: food and water, pharmacy: bandages, gunshop: guns and knives, hardware: wood and scrap, houses: a bit of everything). NPCs find buildings by sight, walk to the door and search them (takes time, makes noise). Lake shores and wells give water.
- **People:** start outdoors with their own food and maybe water or a layer; act only on what they saw, heard, remember or were told.
- **Run one:** `node brain/lab.js --seeds 1..5 --days 3 [--replay brain/out/r.json]`
- **Watch:** `node tools/serve.js`, open `http://localhost:8080/brain/viewer.html`, choose a replay file.
- **Overnight:** `node brain/batch.js --runs 1000 --days 3 --people 40` (uses all CPU cores; about 12 s per 3-day run per core). Writes `brain/out/report.md` (survival, causes of death, when things first happen, auto-spotted problems), `runs.jsonl`, and replays of the best, worst and most violent runs.
- **Same seed = identical run**, so any replay can be recreated.

Known from the first batches: loot runs out around day 2 and nothing renews, so most people starve. Next: a renewable food source (farming, foraging, hunting), then bases and groups claiming buildings, zombies, trade between groups.

## Personality and emotions (Dec 18)
Every person now has 14 traits (0..1): the Big Five (openness, conscientiousness, extraversion, agreeableness, neuroticism) plus **risk, loyalty, grudge, curiosity, greed, honesty, patience, leadership, jealousy**. Archetype (helper / opportunist / predator, 80/17/3) only shifts the starting averages, so everyone differs.
- **Emotions** fear, anger, joy: set by events (being attacked, seeing a death, getting a gift), fade over about 15 game minutes. **Stress** comes from unmet needs plus fear; stressed, impatient people act more impulsively.
- How traits steer choices (`brain/mind.js`): greed holds back sharing, loyalty boosts sharing and team-ups with group mates, honesty and patience hold back violence, risk and jealousy push it, grudge sets how long revenge lasts, curiosity drives exploring and searching, fear makes people run, the group leader is the member with the most leadership.

## Dialogue (Dec 18)
- `brain/data/lines.txt`: **1,000 lines** = 50 situations x 4 moods (warm, wary, desperate, hostile) x 5 variations. Each has a stable id like `ask_food.desperate.2`.
- `brain/talk.js`: the speaker's mood comes from their own state (anger, fear, stress, trust in the listener, nature), then a line is picked (not repeating recent ones). Speech is logged as an event with the line id, text, mood and voice slot (0..11), so a replay shows who said what.
- Wired now: greetings, small talk, gossip, asking for and offering food/water, thanks, trade offers/accept/decline, threats, robbery demands, attack cries, hurt, begging for life, gloating, fleeing, grief, finding loot, empty buildings, group invites/accept/decline, lighting fires, hunger/thirst/cold/heat/tired/rain/lonely mutters, gunshots, grudges. Not wired yet (lines exist): surrender, comfort, forgive, theft accusations, leader orders, obey/disobey, shelter planning, relief.
- **Voices later:** `node brain/tools/export-lines.js` writes `brain/out/lines.csv` (id, situation, mood, text) for a bulk ElevenLabs run; the game plays audio by id, picking the speaker's voice slot.
