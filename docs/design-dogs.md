# Dogs: companions and zombie dogs (user, Dec 20)
User: "Dogs are definitely going to be in the game. Companions and zombie dogs." Direction only; nothing before the Steam slice.

## What we have (checked Dec 20)
- Quaternius **Ultimate Animated Animals** (CC0, animated glTF): `assets/quaternius/ultimate-animals/` has **Husky, ShibaInu, Wolf**, Fox, Deer, Stag, horses, cow, bull, donkey, alpaca. These are the old browser-sandbox copies; the game would import into `godot/` (Godot reads glTF directly; they carry their own clips: idle, walk, gallop, attack, death).
- Quaternius Farm Animals (`farm-animals`, FBX): no dog in the file list.
- Synty packs in `synty/`: only props (dog house, dog bowl). No Synty dog model found. Style mismatch: Quaternius is low-poly flat; our characters are Polyart/Synty. Fine for slice; a Synty-style dog pack is a "nice to have" (add to missing assets).
- Dog bark sounds already in the Sonniss bundles.

## Design
- **Companion dog** (survivor type): recruit/find a dog, follows the squad, barks at zombies (early warning, shows as ping), attacks lone zombies lightly, can be sent to fetch/scout; needs food (beans/scraps) and can be hurt/killed (sad, matters). Fits colony "trust" and hold-E recruit flow (RTS).
- **Zombie dog** (enemy type): fast, low health, low damage, hits in packs, hears/smells better than people (wider alert radius), no ranged attack. Same tint/decal approach as zombies (rotted skin, eyes). Counts against crowd tier rules (far = numbers, not nodes).
- Both share one dog skeleton/animation set (walk, trot, run, idle, sit, bark, attack, hurt, death).

## Owners
Zombies (zombie dog AI/stats via data), RTS (companion recruit/orders/barks as pings), Animation (map the glTF clips, retarget needs none since same skeleton), World (import under `godot/assets/`, sparse checkout path if needed), Atmosphere (bark sounds/audio via Sonniss).
First step when it's time: Animation + World import Husky/ShibaInu, one data-driven `dog` unit with a companion and a zombie variant; smoke test spawns one of each.

## Wolves (user, Dec 20)
- Wolves too, not just zombie dogs. Quaternius `Wolf.gltf` (animated) exists; also Synty "Forest Animals" zip has `SM_Wolf_01..03` (static, no skeleton: props only, check).
- Wolves = living wildlife enemy outside the city (woodland/mountain regions): packs, fast, flee/attack, drop meat. Separate from zombie dogs; infected wolves can come later.
- No zombie animal model exists in any pack. Zombie dog/wolf = dog/wolf model + rotted tint, exposed-bone decals, sick eyes (shader/material swap), no new asset needed for the slice.
