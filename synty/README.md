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
