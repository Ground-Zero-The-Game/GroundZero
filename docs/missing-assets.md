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
| model | baseball bat (wood) | melee weapons | Weapons | in-drive | Apocalypse pack has SM_Wep_Bat_Wood_01 and it is in use (`melee.bat`); a nicer bat or a metal bat variant is optional |
| model | machete | melee weapons | Weapons | in-drive | Apocalypse SM_Wep_Melee_Machete_01 in use (`melee.machete`) |
| model | shovel / spade, pipe | melee weapons | Weapons | open | Apocalypse has SM_Wep_Spade_01 and SM_Wep_Pipe_01 (the "metal bar" uses the pipe); a shovel weapon is not set up yet, no stand-in |
| model | sledgehammer | melee weapons (HQ list) | Weapons | open | not in the packs checked out here (construction pack has hammers); no stand-in, claw hammer used instead |
| model | real gun meshes for rifle, pistol, shotgun (Military pack look) | weapons | Weapons | in-drive | Military pack meshes are registered as `gun.rifle.mil`, `gun.pistol.mil`, `gun.shotgun.mil`, not yet swapped in (needs hold-point tuning); the Apocalypse guns are the stand-ins |
| model | gun attachments: scopes, grips, lasers (muzzle suppressor exists) | weapons | Weapons | in-drive | Apocalypse and Military packs have SM_Wep_Mod_Attach_* parts; only the suppressor is wired (`weapons/attachment.gd`) |
| sound | melee swing whoosh and body hit thud | melee | Weapons | done | Sonniss GDC 2026 files in `weapons/audio/melee` (see audio-sources.md); the synthesised ones remain only as a fallback for weapons without sound data |
| sound | casing bounce (brass tink), hit-marker tick and kill thud | guns | Weapons | placeholder | synthesised in `weapons/fx.gd` |
| sound | per-gun reload and draw sounds for pistol, SMG, revolver, bolt rifle, shotgun pump | guns | Weapons | placeholder | rifle/AK clips and the pistol clips from the Snake pack are reused for several guns (`weapons/audio`) |
| sound | suppressed shot per calibre | guns | Weapons | placeholder | filtered from the 7.62 and .22 recordings (the pack has none) |
| animation | melee swing, stab, overhead chop; per-class reloads; bolt cycle; draw/holster; grenade throw | weapons | Weapons | requested | listed with priorities in `docs/animation-wishlist.md`; stand-ins are the procedural swing pose and the rifle reload clip |
| icon | item icons for knife, machete, cleaver, baton, metal bar, pipe wrench | inventory | Weapons | placeholder | copies of the axe and bat icons (`godot/ui/art/icons`) |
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
| sound | nothing open: dog bark, rain-on-roof and city hum now come from the Sonniss bundles (docs/audio-sources.md); a real distant gunfire close-up and a UFO hum are the only stand-ins left (generated/slices) | ambience | Atmosphere | done | |
| sound | UFO hum | weird sky event | Atmosphere | placeholder | generated sine with tremolo (`ufo_hum.ogg`) |
| model | real footprint (metres) of the pack maps used as world regions: Town, Prison, Police Station, Woodland, Alpine | map editor, `Palette.REGIONS` | Map Editor | open | sizes in the table are guesses; measure each pack map scene (AABB) once it is imported and put the numbers in the table; the FBX-only packs (prison, police, woodland, alpine) are not imported into godot/ yet |
| note | Drive check (Dec 20) for sky, weather, water, audio packs | Atmosphere | Atmosphere | open | the 40 Drive zips have no sky/weather/rain/audio pack; Particle FX (already used) is the only effects pack. POLYGON_Nature (`1ckyNI1SXPTizd9hnvyKd1botJnm8v2KW`) may hold water/cloud meshes: not downloaded yet, check before building water mist |
| animation | sitting / sleeping / talking / laughing / smoking / cold shiver / surrender hands-up / hand signals (halt, move up, enemy spotted) / carry / limp walk / drag body / bandage / cooking / digging / chopping | NPC idle pools, ambient actions, squad barks | Animation | open | the Synty Idles + Emotes packs (Dec 20, baked) cover eat, drink, cry, pray, lean, stretch, look, bored, cheer, dance, wave, point, salute, nod, plead, beckon; these are NOT in them; listed in `docs/animation-wishlist.md` for Mixamo |
| animation | zombie-specific idles (head twitch, sway, scratch) | zombie idle variations | Animation | placeholder | the Idles pack gives only human tired/wounded/bored loops (Wounded_Posture_Slumped_Loop, Tired_Sway_Drunk_Loop) for zombie idles |
| animation | rifle room-clear sweep, stack-at-door crouch wait, door kick | squad clears buildings (`rts/job.gd`) | RTS | requested | rows in `docs/animation-wishlist.md`; stand-ins: Actions.play `open_door` for "clear!" |
| animation | open drawer/cabinet (low/mid/high) and rummage | squad loot (`rts/job.gd`) | RTS | requested | stand-ins: Actions.play `loot_low/mid/high` (crouch, rubbing eyes, grab) |
| animation | hammer a plank onto a window frame | squad barricade | RTS | requested | stand-in: `hammer` (a sword swing) |
| animation | stealth takedown: quiet strike from behind, struggle from the front | RTS stealth takedown order | RTS | open | stand-in: `stealth_kill` (a sword swing); takedown is instant at 1.5-3.5 m |
| model | wooden plank / board for window and door barricades, in 2 stages (half, full) | barricade order (`RTS.slot_planked`) | RTS | placeholder | art key `prop.planks`: a brown box |
| model | melee weapon models (knife, bat, machete) with `weapon_class = melee` | RTS takedown prefers a melee unit | RTS | open | no melee weapon `.tres` exists yet; takedown uses the nearest unit |
| sound | hammering on wood, drawer opening, door kick | squad building jobs | RTS | open | silent today |
| icon | outfit (jacket), pants (cargo pants) item icons | gear screen / inventory | UI | placeholder | both use the generic `armor` glyph; need clothing icons from a Drive pack |
| model | separate pants and boots meshes, a vest/plate-carrier mesh, a lot of outfit variety | gear screen | UI | placeholder | step 2 is DONE with what the packs have: helmets/mask/packs/shoulder+thigh armour as bone attachments, outfits as whole-body swaps (Hunter, Sheriff, Wanderer, Biker). Pants/boots only change via the outfit body; the vest shows shoulder plates only. See godot/ui/gear_visuals.gd |
| animation | a calm idle for the gear-screen figure (no rifle) | gear screen | UI | placeholder | plays `Rifle_Idle`; want a relaxed standing idle |
| model | radio on a table (outpost claim) | RTS outpost (art key prop.radio_table) | RTS thread | open | placeholder boxes in rts.gd establish_outpost |
| model | real footprints of Construction, Nightclubs, Office, Military Warehouse, Apocalypse (640 m guess) pack maps | `Palette.REGIONS` | Map Editor | open | same as the Town/Prison/Police row: sizes are guesses until each pack map is imported and measured |
