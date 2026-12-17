# Assets: what we have and who uses it

**Rule: one look for the whole game.**
1. Anything that isn't a person comes from **Quaternius** first (`assets/quaternius/`, CC0: free to use and sell, no credit needed).
2. If Quaternius doesn't have it, Claude builds it **in the same style**: flat shading, simple shapes, the same muted palette.
3. People and zombies are **Polyart by Denys Almaral** (`assets/polyart/`, Sketchfab Free Standard: use in the game, never share the raw files, keep the repo private).
4. One colour grade and one lighting setup go over everything (muted colours; night look W7), so it all reads as one game.

All models are `.glb` or `.gltf` (one `.obj` pack is noted). Load them with `THREE.GLTFLoader` (`vendor/GLTFLoader.js`; `vendor/SkeletonUtils.js` clones animated models).

**See a pack:** `node tools/assetview/shot.js assets/quaternius/survival out.png` renders every model in a folder as one picture.

## Quaternius packs (`assets/quaternius/<folder>`)

| Folder | Models | What's in it | Thread |
|---|---|---|---|
| `modular-streets` | 25 | Road pieces, crossings, signs, street lights | World |
| `buildings` | 10 | Town buildings | World |
| `suburban-houses` | 6 | Suburban houses (`.obj`) | World |
| `ultimate-buildings` | 102 | Modular textured buildings, for nicer neighbourhoods | World, Bases |
| `house-interior` | 123 | Bathroom, kitchen, beds, sofas, doors, windows, lamps, plants | World (interiors), Bases |
| `furniture`, `furniture-2` | 31 | More furniture | World, Bases |
| `survival` | 53 | Axes, backpack, cans, medkits, radio, jerry can, tent, guns, torches | Loot & Economy |
| `food` | 103 | Food items | Loot & Economy |
| `guns` | 55 | ARs, AKs, SMGs, pistols, revolvers, shotguns, snipers, knives, scopes, suppressors, grips | Weapons |
| `animated-guns` | 6 | First-person guns with animations | Weapons |
| `cars` | 6 | Cars (`.obj`) | World |
| `public-transport` | 12 | Buses, van, ambulance, taxi | World, Quests (bus roof) |
| `animals` | 5 | Fox, birds, chick, fish, whale | World |
| `farm-animals` | 7 | Cow, horse, pig, sheep, llama, dog, zebra (animated) | World, Loot & Economy |
| `nature` | 13 | Simple trees and rocks | World |
| `stylized-nature` | 68 | Trees, bushes, flowers, grass, rocks (textured) | World |
| `downtown-city` | 153 | Downtown City MegaKit: modular city blocks, brick, trim, roofs, street decals (textured; heavier, use with care) | World |
| `base-characters` | 2 + hair | Universal Base Characters: realistic-proportioned male and female bodies, hairstyles, beards, eyebrows | Characters (option vs Polyart) |
| `furniture-2019` | 20 | Furniture pack (2019 version) | World, Bases |
| `junk-food` | 16 | Snacks, drinks, fast food | Loot & Economy |
| `simple-nature` | 13 | Simple trees, rocks, bushes | World |
| `ultimate-animals` | 12 | Animated deer, stag, wolf, fox, horses, cow, bull, donkey, alpaca, dogs (hunting, W8) | World, Loot & Economy |
| `zombie` | 2 | Quaternius zombie (style reference; our zombies are Polyart) | Characters |
| `tanks` | 4 | Tanks | Command & AI |
| `train` | 14 | Steam locomotive, cargo and passenger wagons, high-speed train, rails (the train quest, Q6) | World, Quests |
| `animation-library`, `animation-library-2` | 3 | Universal Animation Library 1 and 2: a rigged mannequin and hundreds of animations (walk, run, crouch, shoot, die…) | Characters |

## Not downloaded yet

Ultimate Crops and the newest Ultimate Furniture (optional).

## Polyart (`assets/polyart/`)

Male and female bodies with idle, walk, jog and run; the zombie pack (10 zombies, one animation set); the people sample pack. Colours are too bright: re-grade to muted (backlog C3).
