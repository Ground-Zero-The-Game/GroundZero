# Porting the 2D simulator to Godot (what is data, what is logic)

The simulator (`brain/`, play it at `brain/play.html` via `node tools/serve.js`) is the rules lab. Winners get ported to the Godot game. Rule: **numbers and tables are data files Godot reads as they are; behaviour is small logic to re-implement once.**

## Data: Godot reads the same files (JSON now; convert to `.tres` with a tiny script later)
| File | What it holds |
|---|---|
| `brain/data/weapons.json` | damage, range, accuracy, fire rate, noise per weapon |
| `brain/data/sounds.json` | noise loudness table (shot, run, door, glass...) |
| `brain/data/zombie.json` | zombie senses, speeds, bite, gene means/sd/caps, mutant chance and cap, night and light multipliers |
| `brain/data/lines.txt` | 1,000 dialogue lines (50 situations x 4 moods x 5) with stable ids |
| `brain/data/map.json` | exported town plan (roads, lake, buildings) |
| `brain/data.js` (`BRAIN.DATA`) | needs rates, item values, loot/forage/restock, temperature, personality mix. To be split into JSON when ported |
| `brain/params.js`, `targets.json` | the tuner's knobs and what "good" means (tuning stays in the lab; Godot gets the winning values) |

## Logic: re-implement once in GDScript (small, no rendering)
| File | What it does | Size |
|---|---|---|
| `brain/act.js` | the action API: one table of tools (pre-check, effect) used by player and NPC alike | medium |
| `brain/perc.js` | what an NPC can see, hear, remember | small |
| `brain/mind.js` | utility scoring: needs x traits x memory -> best action | medium |
| `brain/zombie.js` | hearing, last-known spot, chase/search/wander, genes roll, darkness and lit-target sight | small |
| `brain/squad.js` | order handling and formation spread (move, attack-move, attack, hold, stop) | small |
| `brain/lab.js` `tick` | the fixed-step update order: weather/needs/temperature -> zombies -> squad -> minds | small |
| `brain/talk.js` | pick a line by situation + mood, avoid repeats | tiny |

## Does not port (lab/viewer only)
`play.html`/`play.js` (canvas UI), `batch.js`, `tuner.js`, `viewer.html`, `tools/*`.

## Contract notes
- Same seed = same run (seeded RNG per run and per person); keep that in Godot for debugging.
- Time: sim seconds; day = 86400 s; noon at day fraction 0.5.
- Everything lives in plain records (a person is `{x,z,hp,needs,traits,mem,rel,inv,order...}`), so a Godot `Resource`/Dictionary maps 1:1.
