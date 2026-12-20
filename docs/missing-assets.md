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
| sound | zombie voices: groan, idle moan, alert/scream, attack grunt, pain, death, crawl rasp, mutant roars | zombie voices (`enemies/zombie_sounds.tres`) | Zombies | placeholder | CC0 clips from freesound/opengameart recorded in `docs/audio-sources.md`; replace with a Drive sound pack |
| sound | flesh/bone impact and limb-tear sounds | shot reactions, dismemberment | Zombies | open | reuses the gun impact set |
| animation | zombie shamble walk, run, crawl, lunge, bite, climb, get up, door pound, deaths | all zombies | Zombies | requested | humans' Walk_F/Run_F plus a procedural hunch and bone springs; rows in `docs/animation-wishlist.md` P2 |
| animation | boss smash, charge, throw, big roar, walk | Boss Zombies pack | Zombies | open | bosses reuse the zombie clips scaled up |
| model | crowd zombie in several poses / vertex-animation texture | far crowd (`sim/crowd_render.gd`) | Zombies | placeholder | one baked City zombie in a walking pose, shader sway; wants a baked walk cycle in a vertex-animation texture |
| model | zombie colour variants (skin/clothes) | City zombies | Zombies | open | only `PolygonZombie_Texture_01_A.png` is used; Alts 02-04 exist in the pack and are not wired |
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
| model | rain streaks and ground splash/ripples | weather (rain) | Atmosphere | placeholder | GPU particle boxes in `godot/atmosphere/weather.gd`; the Particle FX pack has no rain or splash; wanted: rain streak texture + splash ring sprite |
| texture | forked lightning bolt | storms | Atmosphere | in-drive | `PolygonParticles_Lightning_02.png` is in the Particle FX source files (synty/particle-fx-fbx); today storms only flash the sky; to wire |
| model | water surface, water mist/fog sheet, shoreline foam | lake/canal mist | Atmosphere | open | no water mask or water pack found; mist is height fog only |
| model | sky: painted dome variants (dawn, dusk, night, overcast) with clouds and stars | time of day | Atmosphere | placeholder | the Synty dome has one baked sun disc (hidden away from golden hour); sky sphere (sun, moon, stars, horizon glow) is shader-made in `skyfx.gd` |
| model | sun shaft / light ray meshes | god rays | Atmosphere | in-drive | `SunShafts.fbx`, `SM_LightRay*.fbx` exist in the Particle FX pack; plain quads used instead (cheaper to import, same effect) |
| model | flame and smoke meshes | fires | Atmosphere | in-drive | `SM_Flame_FX.fbx`, `SM_Particle_Smoke_01.fbx` in the Particle FX pack; not swapped in yet (billboard particles work) |
| sound | dog bark, a real city-hum loop, rain on roofs / near-rain detail | ambience | Atmosphere | open | already covered by Sonniss (`godot/atmosphere/audio/sonniss`, see docs/audio-sources.md): rain+thunder, storm night city, distant firefight, winds, crickets, drone. Gunfire/hum generated files are unused fallbacks. Still to check: Drive `Ground Zero/Sound/` (need its folder link/ids from HQ) |
| sound | UFO hum | weird sky event | Atmosphere | placeholder | generated sine with tremolo (`ufo_hum.ogg`) |
| note | Drive check (Dec 20) for sky, weather, water, audio packs | Atmosphere | Atmosphere | open | the 40 Drive zips have no sky/weather/rain/audio pack; Particle FX (already used) is the only effects pack. POLYGON_Nature (`1ckyNI1SXPTizd9hnvyKd1botJnm8v2KW`) may hold water/cloud meshes: not downloaded yet, check before building water mist |
