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
