# Ground Zero (Godot): architecture and how threads work

The Godot 4.6 project is `godot/`. Licensed Synty files stay in `synty/` (private) and are linked in as `godot/Assets` (git-ignored). Run `godot/setup.sh` once in a fresh checkout: it fetches Godot 4.6.2, makes the link and imports.

## Folders (one owner thread each)

| Folder | Owner thread | What |
|---|---|---|
| `godot/player/` | Animation & Physics | `player.gd`: input, movement, third/first person camera, aiming. `player.tres` stats. |
| `godot/animation/` | Animation & Physics | `arm_ik.gd` (hands on the gun, spine aim, finger curl, FP head hide), `polygon_anims.res` (the baked clip library the game plays), `bake_anims.gd` + `src_*` (converts Synty/Mixamo FBX clips onto the Apocalypse skeleton). |
| `godot/weapons/` | Weapons | `weapon.gd` (held gun: hand targets, hitscan, ammo, recoil, reload), `weapon_stats.gd` + `rifle.tres`, `fx.gd` (muzzle flash, tracer, casings, impacts, gun sounds), `audio/`, `fx_src/`. |
| `godot/enemies/` | Zombies | `zombie.gd`, `zombie.tres`. Zombies only: no friendly or civilian NPCs yet. |
| `godot/world/` | World | `level.gd`: loads the city (or the flat test level), environment, fallback ground; `player_start()`, `ground_at(x,z)`, `open_spot(x,z,clear)`, `spawn_spots(around,n,...)`. `path(from,to)` / `next_point(from,to)`: street navigation (`nav.gd`, baked at load, ~1.5 s; straight line before that). Reach it as `main.level`. `batch.gd` merges identical city meshes into MultiMeshes at load (draw calls 9960 -> 3970 with distance hiding of small props; `GZ_NOBATCH=1` turns it off). `interiors.gd` (I1): Synty's dressed furniture copied into 65 city buildings, solid, MultiMeshed, drawn only within 10/14/25 m of the player plus the building radius (Low/Med/High), furniture casts no shadow; `level.interiors.rooms` = tagged rooms (kitchen, bedroom, living, bathroom, medical, shop, dining, workshop, office, storage, church, misc) and `room_at(pos)` for loot tables, also saved in `world/rooms.json` (regenerate with `dump_rooms.gd`); `GZ_NOINTERIORS=1` turns it off. `clutter.gd` (A-C): ~235 unused Synty vehicles, barricades, junk, camps scattered over street ground from a data table (`TABLE`, seeded: same every run), placed before the navmesh bake so zombies path around them; `GZ_NOCLUTTER=1` turns it off. `nav_links.gd`: vault/climb NavigationLinks across low barriers (~110: classes from `player/vault.gd`; layers walk 1, vault 2, climb 4; `level.path(from,to,mask=3)` uses vault links, pass 7 to include climb; `nav.links` and `nav.link_at(p)` tell a unit when a path point is a hop). `containers.gd` (I2): 1,247 lootable records (furniture + bodies; data, not nodes): `[E] Search <name>` prompt near one, loot action then `inv_ui.open_container`, loot by room tag x building tier (`LOOT`), `searched` state; squad API `containers.nearest(pos, r, unsearched_only)` and `search_now(id, into_inv)`. doors (I6): 34 door pieces are real objects `containers.doors[]` {state closed|open|locked|broken}: plain doors (7) hang on a hinge pivot and swing 90 degrees (collider moves with the leaf), barricaded ones (27) are locked until broken; `open_door(id, from_pos)`, `close_door(id)`, `break_door(id)`, `door_state(id)`, `nearest_door(pos)`; every change re-bakes the navmesh after 2 s. Old note: barricaded doors (27) are breakable: `[E] Break the barricaded door`, `containers.break_door(id)` removes mesh+collider and asks the navmesh for a rebake (`nav.mark_dirty()`); navmesh covers street level up to 46 m and routes round interior furniture (upper floors and roofs: 614 of 958 upper-floor rooms reachable on foot, 29 of 43 multi-floor buildings; 77k polygons, ~11 s to ready; the building interiors carry their own stairs) with 0.25 m cells with a 0.25 m agent radius, 0.2 m vertical cells and a 0.4 m max climb (= actor STEP_HEIGHT) (1 m doorways stay open: buildings enterable by nav went 22/65 -> 60/65; 41k polygons, ~5 s to ready). `zones.gd` (S3, data for docs/world-sim.md): `level.zones` = 100 zones of 64 m {id, center, buildings, containers (ids), streets, density, turf}, `zone_of(pos)`, `neighbours(id)`, first-cut street lanes `street_nodes` {pos, zone, junction, links} from the road tiles (`nearest_street_node(pos)`), containers carry `zone` and `slot`, `containers.contents(id)` / `set_contents(id, dict)` let a far sim loot on paper. `sweep.gd` (I4, RTS room-clear): `level.sweep.rooms(building)` rooms in sweep order (ground floor first, nearest-next) {idx, tag, center, radius, floor, entry (navmesh spot), cleared, containers: [ids]}, `entries(building)` doorway spots, `set_cleared/is_cleared/next_room`; `containers.stand_of(id)` {spot, face}, `state_of(id)` closed|searched|empty|disabled. `map_data.gd` + `map_world.gd` + `art_catalog.gd` (M5): the map as data: `level.map_world.map` is the MapData (same API as the editor stub), 187 geography records (mountains, coast, land plates, backdrops, tunnels; extra.legacy = scene node path) move/scale/hide the real nodes (and colliders) when edited, hand-placed objects spawn by art name (Synty prefab names), file `res://editor/maps/live.json` is loaded at start. `audit.gd` = per-building audit (door/nav/containers). `walk_test.gd` is the walkability survey. |
| `godot/atmosphere/` | Atmosphere | `atmosphere.gd` time of day + street lamps + per-preset post effects (data `atmosphere.tres`, script `atmo_data.gd`); `ambient.gd` beds and far one-shots on the "Ambient" bus; `weather.gd` clear/overcast/rain/storm, rain, wet look, lightning, `atmo_wind` shader global; `halo.gdshader` lamp glow. Keys: `[` `]` `\` time, `'` weather. Pause menu controls via `build_menu(box)`. |
| `godot/ui/` | (shared for now) | `pause.gd` (pause + settings), `bug_report.gd` (F8 reports). |
| `godot/squad/` | RTS | `squad.gd`: the squad member body (auto-fire at the nearest zombie, `hold_fire` switch). Extended by `rts/unit.gd`. |
| `godot/rts/` | RTS | Tab RTS mode. `rts.gd` camera, selection (click, box, shift, double-click), orders, HUD; `command.gd` orders as data + formations; `unit.gd` squad member with path following and selection ring; `rts_check.gd` smoke check. |
| `godot/core/` | shared | `actor.gd` (base for anything that walks: capsule, model, animation player, IK, gravity, step-up), `art.gd` (art keys -> scenes), `character_stats.gd`. |
| `godot/main.tscn`, `main.gd` | shared | Wires the level, player and zombies together; HUD, Tab RTS view. |
| `godot/tests/` | shared | `smoke.gd` + `run.sh`. |

Shared files (`core/`, `main.gd`, `tests/`, the workflow): keep changes small and say so in the commit message.

## Rules

1. **Typed GDScript**; scripts reference each other with `preload` constants.
2. **Numbers live in `.tres` data**, not code.
3. **Models by art key** (`core/art.gd`). `Art.visual(key)` also strips the physics bodies Synty prefabs carry.
4. **Small scripts, one job each.**
5. **Hands are placed on the weapon by IK**; a new gun needs hold points in its `.tres`, not new clips.
6. **Synty files are never published.** Builds go to the private Actions artifact and the private itch.io draft only.
7. **Look at motion as a frame strip, not one screenshot.** A frozen clip looks fine in a single frame. Render with `--fixed-fps 60`.

## Branches and merging (several threads at once)

- `main` is the playable game. Every push to `main` runs the smoke test, exports Windows and uploads to itch.io (channel `windows`), which is what the user plays.
- Each thread works on its own branch `gz-<thread>` (for example `gz-weapons`) and only in its own folder.
- To ship a step: `git fetch origin main && git merge origin/main`, run `godot/tests/run.sh fast` and then `godot/tests/run.sh` (both must print `SMOKE OK`), then `git push origin HEAD:main`. If the push is rejected, merge `origin/main` again and repeat. Small steps, often.
- Commit the `.gd.uid` file Godot creates next to every new script (`git status` must be clean before you push).
- Never push to `main` with a failing or skipped smoke test. If you add a feature, add a check for it to `tests/smoke.gd`.
- CI also runs the smoke test on every `gz-*` branch push (no itch upload there).

## Version numbers

The HUD shows `v<VERSION>.<build>`, for example `v0.3.61`. `godot/VERSION` holds the first two numbers (bump the second for a milestone); the last is the CI run number, so every build is unique. Launch is 1.0; everything before it stays 0.x.

## Not done yet

- Player, weapon and zombie are built in code, not saved as their own `.tscn` scenes.
- Aim, fire and reload have no clips (procedural IK motion). Zombies reuse the human walk.
- No hit zones, limb damage or gore beyond a few chunks; zombies do not use `level.path()` yet.

## RTS controls (godot/rts/, Tab view)
LMB select (drag = box, shift = add, double-click = all on screen) | RMB ground = move, on a zombie = attack, shift queues | **F + click** attack-move | H hold | X stop | P patrol (click waypoints, Enter/RMB to start) | U ambush | C crouch | **G** cycle formation (line, column, wedge, circle) | WASD/arrows/MMB pan, Q/E rotate, wheel zoom. Stances (aggressive, defensive, hold fire, stealth) are buttons on the bottom bar and rows in `rts/rts.tres`. The 2D sim's F-for-formation / A-click scheme differs on purpose: here A is camera pan.
