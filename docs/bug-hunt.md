# Bug hunt list (shared)
One row per bug: id, where, how to reproduce, owner thread, status (`open`, `fixed`, `wontfix`). Scripted first/third person run: `godot --headless --fixed-fps 60 --path godot -s res://tests/playthrough.gd 2>&1 | grep -E "PT |SCRIPT ERROR|ERROR:"` (about 100 s; walks and sprints the city, jumps, crouches, cycles weapons 1-5 with fire and reload, melee, FP/TP/RTS toggle, pause menu, damage and death).

| id | where | how to reproduce | owner | status |
|---|---|---|---|---|
| BH1 | `sim/crowd_render.gd:62` build_mesh: "The source mesh must have its skin registered with a valid skeleton." | boot the city (any run, headless), engine error right after "GZ spawn ok" | Zombies / Crowd | open |
| BH2 | Military pack materials: "ext_resource, invalid UID ... using text path instead" (PolygonMilitary_0x_A_mat.tres, Glass_mat), ~10 warnings at load of the squad | any boot; the sliced copy in `godot/Assets/Synty/PolygonMilitary` (tools/slice_military.sh) keeps the original UIDs | HQ / Core (slice script) | open (cosmetic; re-import fixes UIDs) |
| BH3 | `ui/bug_report.gd:48` "Couldn't open directory user://bug_reports" at boot | first run on a fresh profile (folder not created before listing) | UI | open (create the folder before listing) |
| BH4 | stuck-in-geometry check: sprinting straight along some headings from the start area is blocked within 1 m (leg 2: 0.5 m at (-8.8, 0, -33)) | `tests/playthrough.gd` leg 2 | World (probably a wall or prop, not a bug) | note |
| BH5 | melee weapon (key 2) reports ammo 1 -> 1 after swings | playthrough "weapon key 2": slot 10, ammo unchanged (expected for melee) | Weapons | note |
| BH6 | one 1.1 s frame hitch when the melee weapon (key 2) is swung/equipped in FIRST PERSON (not in third person run: worst frame 19 ms) | `PT_FP=1 godot --headless --fixed-fps 60 --path godot -s res://tests/playthrough.gd` prints `PT spike 1114 ms during: melee` | Weapons (likely first-use model/resource load: preload or pre-warm the melee viewmodel) | open |

Checked and fine in the headless run (Dec 20, Atmosphere): 67 m of sprinting, jump, crouch, weapons 1-5 equip and fire (ammo drops), reload, view toggle FP/TP, Tab RTS and back, pause menu opens and pauses, damage and death; worst frame 19 ms, no frame over 250 ms. Not covered yet: entering a building, looting a container, the gear screen, real mouse/camera clipping inside rooms, audio on a real device.

## Buildings, looting, inventory, editor (Map Editor thread)
# Bug hunt (shared list, Dec 20)
One row per bug. Newest at the bottom. Status: `open`, `fixed` (say where), `wontfix`. Several threads append here: merge carefully, keep ids unique (prefix by thread: BH-ME = Map Editor/buildings/loot, BH-AT = Atmosphere).
Scripted checks live in `godot/tests/bug_hunt.gd` (buildings, doors, containers, loot tables, inventory, save/load; run: `godot --headless --fixed-fps 60 --path godot -s res://tests/bug_hunt.gd`, about 2 minutes) and the editor checks in `godot/editor/editor_check.gd` (part of the smoke test).

| id | where | how to reproduce | owner thread | status |
|---|---|---|---|---|
| BH-ME-1 | `world/containers.gd` `_make_hinge` | 5 city doors (`SM_Bld_Door_01` id 6 at (36.9, 1.6, -205.3); `_02`,`_03`,`_05`,`_09` ids 22-25 near (-56, -190) and (-31, -213)) show "[E] Open the door" but never open and stay solid. Cause: the door node IS the MeshInstance3D and `find_children` only looks at descendants, so no mesh is found, no hinge is built, `pivot` stays null and `open_door` returns false. Fix: in `_make_hinge` start the AABB loop with the node itself when `n is MeshInstance3D`. Run `bug_hunt.gd`. | World | open |
| BH-ME-2 | `world/containers.gd` container placement | 28 of 1247 lootable containers have no collision ground within 3 m below them (floating or outside the walkable world). Run `bug_hunt.gd` (needs the list of ids printed: add a print in `_containers` if you want them). | World | open |
| BH-ME-3 | `world/interiors.gd` rooms | 14 of 1648 room centres have no floor collision within 2.5 m below (rooms with an open or missing floor: a fall risk if a spawn or NPC target lands there). | World | open |
| BH-ME-4 | loot tables, `world/containers.gd` `LOOT`/`KINDS` | The loot tags `dining`, `bathroom`, `church` and `misc` never occur on any container in the city (`KINDS` has no bathroom cabinet, dining sideboard or pew), so those four tables are dead data; bathrooms never give bandages or painkillers. | Loot & Economy / World | open |
| BH-ME-5 | loot, `SM_Bld_Industrial_Large_01 (1)` | 8 containers in this one building hold identical contents (`scrap` x3); the per-container seed (`id|name`) rolls the same on same-named furniture with similar ids, so rows of shelves read as copy-pasted. Add the building name and position to the seed. | Loot & Economy | open |
| BH-ME-6 | `ui/save.gd` | Not saved at all (known, in the file header): doors, searched containers and loot taken, bases. After Continue every door and container is reset (looted houses refill). Position, hp and inventory round-trip correctly (checked). | UI / World | open |
| BH-ME-7 | `ui/inventory.gd` | Checked: weight cap, slot cap, stack split and over-removal all behave. No bug found. | UI | ok |
| BH-ME-8 | map editor | Place, delete, undo, redo, duplicate, rotate, scale, templates, slots, regions (overlap, 90 degree turns), zones, routes, save, reload, regenerate-keeps-pinned, play-test zombies, capture hide/show: all covered by `editor_check.gd`. Known limits, not bugs: no multi-select box yet (shift-click works); res:// save path only works from the editor project, not an exported build. | Map Editor | open (limits) |
