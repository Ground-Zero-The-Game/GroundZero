# Missing assets and animations (one list for every thread)
User, Dec 20: every change that needs assets looks in the asset packs on the Google Drive first (mirrored in `synty/`). Anything a thread needs that the packs do NOT have goes on this list, whether it is an asset, a sound, an icon, a font or an animation. Do not invent a substitute and move on silently: add the row here (placeholder allowed, marked as such), and tell HQ so it can be pulled from the Drive or requested.

How to add a row: one line, newest at the bottom. Status: `open` (nobody has looked) · `in-drive` (found on the Drive, to import) · `requested` (asked of the Asset Pipeline / Animation thread; see `docs/asset-requests.md` for models, `docs/animation-wishlist.md` for clips) · `done` (imported, say where) · `placeholder` (a stand-in is in the game).

| Kind | What | Needed by | Asked by | Status | Notes / where the stand-in is |
|---|---|---|---|---|---|
| icon | flashlight | inventory (item `flashlight`) | UI | placeholder | code-drawn glyph `godot/ui/art/icons/flashlight.png` (make_glyphs.py); replace from a Drive icon pack |
| icon | key | inventory (item `key`) | UI | placeholder | code-drawn glyph, same script |
| icon | nails | inventory, barricading | UI | placeholder | code-drawn glyph, same script |
| icon | tired status | needs HUD | UI | placeholder | code-drawn glyph `status_tired` |
| icon | suppressed status | HUD | UI | placeholder | code-drawn glyph `status_suppressed` |
| icon | crouch stance, stop command | HUD, RTS bar | UI | placeholder | code-drawn glyphs `stance_crouch`, `cmd_stop` |
| icon | bandage (distinct from medkit) | inventory | UI | placeholder | reuses the medkit icon |
| font | Oxanium (military HUD pack) | all UI | UI | open | pack ships it in `synty/interface-military-combat-hud/SourceFiles/Fonts`; not wired yet, UI uses Inter |
| icon | editor tool buttons (select, place, road, region, zone, route, undo, redo, save) | map editor top bar | Map Editor | placeholder | text buttons (`editor/editor.gd`); swap to icons from the interface/HUD pack |
| model | world-region preview (a whole pack map seen from above) | map editor, World regions | Map Editor | placeholder | flat coloured plate + label (`Palette._region_plate`); needs one top-down render per pack map, made by a tool |
| model | zone, route and marker symbols (spawn, loot, note, slot stages) | map editor | Map Editor | placeholder | colour swatches and plain boxes (`Palette.MARKERS`, `Palette.ZONES`) |
| model | build-slot stage visuals (window planks, door barricade, sandbag line: empty, half, full, broken) | build slots (M3), base builder | Map Editor | open | height-and-colour box per stage today; real stage meshes from the Apocalypse/Military barricade and sandbag props |
| icon | palette thumbnails for props and buildings | map editor | Map Editor | placeholder | rendered on demand from the Synty scenes into `user://editor_thumbs/`, 40 per list; a baked sheet would be cheaper |
| model | openable door (frame + hinged leaf, open/closed/locked/broken variants), per door size | doors (I6), every building | World | open | the city has only static `SM_Bld_Door_Barricaded_*` (27) and open doorways; breakable barricades work today (`world/containers.gd`), real hinged doors need a leaf prefab with a hinge pivot (check the Town / Police / Office packs for `SM_Bld_Door*`) |
| model | stairs, ladders, fire escapes for roof access | roof navigation (I6), upper floors | World | open | only 1 stair prop exists in the city data; 44 of 65 furnished buildings have 2-8 floors the navmesh does not reach; need a ladder and a stair prop per building height class (check Construction / Prison / Office packs) |
| model | roof parapet / cover edge pieces, roof hatch | roofs the squad can stand on | World | open | none; buildings have no walkable roof collider yet |
| model | open-state furniture (drawer pulled out, cabinet door open, fridge open) | lootable containers | World | open | containers are data records; searching only opens the panel, the furniture does not change; stand-in: none |
| model | toilet, shower, bathroom fixtures | bathroom rooms | World | open | the interior dressing has a sink and a bathtub but no toilet; 4 bathroom rooms in the city |
| model | indoor light fixtures (ceiling lamp, wall lamp, flashlight cone) as light sources | indoor lights | World | open | none placed; the city has 2 real lights, interiors are lit by the sun and ambient only |
| model | far impostors / low-poly LODs for the 65 buildings | draw distance, potato rules | World | open | the Synty buildings have a single LOD; far buildings are fully drawn until the fog distance hides them |
| model | zombie-proof barricade stages for building windows and doors (planks half/full) | M3 build slots | World | open | see the Map Editor row above; the city has barricaded doors as one fixed state |
| sound | door open/close/break, drawer/cabinet search, loot rustle, indoor ambience | doors, containers, interiors | World | open | silent today |
