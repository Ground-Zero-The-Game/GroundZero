# Synty POLYGON packs (PRIVATE, licensed)

Bought by the project owner (Synty store). **Never publish these files**: not in a public repo, not on the public web link (`synty` is in `.assetsignore` so Cloudflare does not serve it), not shared outside the project. Only packed game builds may contain them.

Download rule: Godot version if offered, else FBX SourceFiles, else Unity (Sidekick packs). Never Unreal.

| Folder | Pack | Format | Notes |
|---|---|---|---|
| apocalypse-godot | POLYGON Apocalypse | Godot 4.6.2 project (`.tscn` prefabs, `.res` meshes) | Has `Assets/Synty/PolygonApocalypse/Scenes/Demo_City.tscn`: the ruined downtown from the store screenshots. Lightmap unwrap caches left out. |
| alpine-mountain-fbx | POLYGON Nature Biomes: Alpine Mountain | FBX + textures | For later regions. |
| town-godot | POLYGON Town | Godot 4.5.1 project | Houses, suburb: the starting area. |
| city-zombies-fbx | POLYGON City Zombies | FBX + textures | Zombies and survivors (blood colour via texture alts). |
| boss-zombies-fbx | POLYGON Boss Zombies | FBX + textures | Giant mutants: the Brute (backlog Z11). |
| woodland-map-fbx | POLYGON Woodland Apocalypse Map | FBX + textures | A ready map; needs Apocalypse + Alpine Mountain (both here). |
| military-godot | POLYGON Military | Godot 4.6.2 project | Soldiers, guns, vehicles, helicopters, base gear. |
| military-warehouse-fbx | POLYGON Military Warehouse | FBX + textures | Warehouse interiors and storage. |

## Source zips (uploaded Dec 18, kept as downloaded in `_source-zips/`)

Same licence rules: private, never published. Extract only the clips a build needs.

| Zip | Contents | Use |
|---|---|---|
| ANIMATION_Base_Locomotion_SourceFiles_v3 | 171 clips each Masculine/Feminine on the Polygon rig (+ Sidekick copies): idle, walk, run, sprint, crouch, shuffle, turn, in-air, start/stop transitions | Player and NPC movement |
| ANIMATION_Bow_Combat_SourceFiles_v1 | Bow aim/shoot (Neutral), hits, deaths, crouch rolls; bow, arrow, quiver models | Hit and death reactions; bows later |
| ANIMATION_Sword_Combat_SourceFiles_v5 | Attacks, blocks, dodges, hit react/stagger/knockdown/stun, deaths | Melee, hit reactions |
| ANIMATION_Idles_SourceFiles_v3 | 165 stances and actions per gender | NPC life |
| ANIMATION_Emotes_And_Taunts_SourceFiles_v1 | 70 emotes per gender | NPC life |
| SIMPLE_Forest_Animals_SourceFiles_v2 | Bear, boar, deer, fox, rabbit | Wildlife |
| SIMPLE_Farm_Animals_SourceFiles | 6 farm animals | Farms |
| POLYGON_Particle_FX_SourceFiles_v2 | 56 low-poly effect meshes (FBX/OBJ) and 27 textures: bullet trail, shell, spark, smoke, fire, debris etc. No ready-made particle systems | Build Godot effects from these meshes and textures |

No gun (rifle/pistol) or zombie animation pack here yet.

## Added Dec 19 (from the owner's Google Drive "Ground Zero" folder; private, never published)

| Folder | Pack | Notes |
|---|---|---|
| police-station-fbx | POLYGON Police Station | FBX + textures, interiors for loot/armory (I1/I2). |
| nightclubs-fbx | POLYGON Nightclubs | FBX + textures, interiors/venues. |
| office-fbx | POLYGON Office Pack | FBX + textures, office interiors. |
| construction-fbx | POLYGON Construction | FBX + textures: scaffolds, cranes, barriers, base-building/barricade parts. |
| particle-fx-fbx | POLYGON Particle FX Pack | FBX/textures for effects (rain, smoke, fire, sparks). Generic Godot 4.5.1 effects zip not yet received. |
| prison-map-fbx | POLYGON Prison Map | A ready map (fortified base ideas). |
| quad-bike-fbx | POLYGON Quad Bike | Vehicle. |
| interface-apocalypse-hud | INTERFACE Apocalypse HUD | UI sprites: weapons, armor, ammo, resources icons, HUD frames, FX. Controller-prompt icons left out (Icons_Input). |
| interface-military-combat-hud | INTERFACE Military Combat HUD | UI sprites: icons (inventory, status, stats, map, special, weapons, resources), HUD, FX. Badges, weapon mods, samples and controller prompts left out for size. |

Left in Drive, not unpacked (not needed yet): Modern Menus, Sci-Fi/Pirate/Samurai/Viking/etc packs, Town v8, Nature, Tropical Jungle, Palm City, Cyber City, the two Animation packs (Base Locomotion, Idles). Ask HQ to pull any of them.

| interface-modern-menus | Synty INTERFACE Modern Menus (SourceFiles v1): Sprites (ModernMenus shapes/buttons/panels, Icons_ModernMenus_Flat, General, FX, Fonts, Cursors) + keyboard/mouse prompts (Core/Icons_Input_MouseKeyboard). Removed: FBX, Textures, the coloured Icons_ModernMenus set (38 MB), console/gamepad icons. Pulled Dec 20 from the Drive "Ground Zero" folder for the UI thread. Private; never in the patch or on the public site. |
