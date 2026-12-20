# Dev workflow: tests, ownership, playtests (HQ, Dec 20)
User approved (typed "Yeah.") a faster flow. Goal: fewer idle waits and fewer collisions.

## Which test before a push
| Change | Run before pushing |
|---|---|
| Data only: `docs/**`, `*.json`, `*.tres` data (atmosphere, tuning, regions.json, spawn rates), screenshots | `tests/run.sh fast` (seconds) |
| Code or scenes (`.gd`, `.tscn`, shaders) | `tests/run.sh fast`, then the full city `tests/run.sh` once before merging to `main` |
| Region imports, spawning, navigation, physics | full city smoke, every time |
CI on `main` still runs the full city smoke for every push (it is the real gate). A flaky check is a bug: fix the cause, never loosen it; tell HQ which check flaked and how often.

## Who owns which files (edit others' files only with a message to the owner)
| Folder / file | Owner |
|---|---|
| `animation/` | Animation |
| `atmosphere/`, fog, sky, post, globe shaders (`SHADER_*` in `ui/globe.gd`) | Atmosphere |
| `editor/` features (regions, land, paint, tools) | Map Editor |
| `editor/` polish and glitch fixes (small commits) | Editor · Polish |
| `editor/line_build.gd` + line tool | Sandbags |
| `world/` regions, import, terrain, map_world | World · Regions |
| `world/` containers, interiors, nav, loot spots, physics | World · Systems |
| `enemies/` spawning, tiers, horde, density | Zombies · Spawning |
| `enemies/` brain, special zombies, attacks, animation hooks | Zombies · Behaviour |
| `weapons/` | Weapons |
| `rts/`, `squad/`, recruits, first-minute flow | RTS |
| `ui/` (except `ui/globe.gd`, `ui/regions.json`, `ui/menu.gd`) | UI |
| `ui/globe.gd` mesh/data, `ui/regions.json`, `ui/menu.gd` | Menu |
| `docs/INDEX.md`, `docs/backlog.md`, `CLAUDE.md`, CI workflow | HQ |

## Playtests (user)
User can drop short clips (10-30 s) in Drive `Ground Zero / Playtests`. HQ downloads with `tools/drive_fetch.sh` and reads frames with ffmpeg (stills, no sound). A one-line note on what to look at makes them useful. Screenshots in the HQ chat work immediately.
