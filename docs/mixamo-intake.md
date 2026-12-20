# Mixamo intake plan (Animation thread, Dec 20): hundreds to ~1000 clips, every character rigged on Mixamo

Status: PLAN ONLY (HQ held the retarget trial and all other animation work). Nothing here is built yet. The existing Mixamo rifle bake (`animation/bake_anims.gd`, `src_mixamo/`, 12 clips) is the starting point.

## 1. What the user does, what I do

User (on Mixamo):
1. Upload each character FBX once, let Mixamo auto-rig it, download it **with skin**, FBX Binary, **T-pose** → `Characters_with_skin/<CharacterName>.fbx`.
2. For each animation: download **without skin**, FBX Binary, 30 fps, **no keyframe reduction**, tick **In Place** for anything that walks, runs, strafes or turns. One clip per file.
3. Drop everything into the Drive folder (layout below) and tell HQ the folder name.

Me: pull with `tools/drive_fetch.sh`, bake, measure, name, test, report what arrived and what is missing. Sources are never committed or shipped (section 7).

## 2. Drive layout (under Ground Zero/Assets/)

```
Mixamo/
  Characters_with_skin/
    CasualMale.fbx   CasualFemale.fbx   <one with-skin FBX per character, name = the game's character name>
  Animations_no_skin/
    Rifle/    Rifle_Idle.fbx  Rifle_Walk_Forward.fbx ...
    Pistol/   Shotgun/   SMG/   Bolt/   Revolver/   Melee/
    Unarmed/  (locomotion, crouch, vault, climb, loot, search, open door, hammer, carry)
    Reactions/ (hit by side/part, knockdowns, get up, deaths)
    Idles/    Emotes/  (relaxed, bored, tired, afraid, wounded; wave, nod, point, beckon, cheer, cry ...)
    Zombie/   (walk, run, crawl, attack, scream, idle variants, deaths)
    Other/
  _manifest.csv   (optional: file, class, role, loop, in_place, notes: only for exceptions)
```
Folders are for people. The game decides from the **file name** (below), never from the folder, so a misfiled clip still works.

## 3. Naming rule (same as `docs/animation-intake.md`, one extra line)

File name = clip name. Keep Mixamo's own title (`Rifle Run.fbx` → `Rifle_Run`). The weapon class word (`Rifle`, `Pistol`, `Shotgun`, `SMG`, `Sniper`/`Bolt`, `Revolver`, `Melee`/`Sword`/`Axe`/...) goes first or anywhere; no class word = "unarmed" = used for everyone who has no clip of their own. Role words (idle, walk, run, sprint, crouch, strafe left/right/back, turn, jump, aim, fire, reload, draw/holster, attack/swing, hit, death, get up, vault, climb, loot, search, ...) are already understood by `ClipTable.ROLE_RULES`. New: **`Zombie`** is a class word so zombie clips never get picked for people (the Zombies thread then uses the `zombie` class pool).

## 4. Skeleton: how `mixamorig:*` becomes the game's skeleton

All Mixamo auto-rigs share one skeleton with the same bone names and the same T-pose rest rotations (only bone lengths differ). So:

- **Characters:** a one-time prep step renames the character's bones from `mixamorig_Hips`, `mixamorig_Spine`, `...Spine1`, `...Spine2`, `...LeftArm`, `...LeftForeArm`, `...LeftUpLeg`, `...LeftFoot`, `...LeftToeBase` ... to the game's names (`Hips`, `Spine_01`, `Spine_02`, `Spine_03`, `Shoulder_L`, `Elbow_L`, `UpperLeg_L`, `Ankle_L`, `Ball_L`, ...). `MX_MAP` in `bake_anims.gd` is already this table for the 22 main bones; the prep adds fingers (`LeftHandIndex1` → `IndexFinger_01_L` ...) and the toe tip. Done in code on the imported skeleton, the mesh skin follows the renamed bones, so `arm_ik.gd`, weapon sockets (`Hand_R`), holsters (`Spine_03`, `UpperLeg_R`) and every test keep working unchanged. The game's extra bones (`Eyes`, `Eyebrows`, `Jaw`, `Root`, `Prop`) are simply absent on these characters; code that needs them already null-checks, I will confirm by smoke test.
- **Clips:** because every Mixamo character has the same rest rotations, a Mixamo clip needs **no retargeting** onto a Mixamo character: bake once to native rotations (what `_bake_mixamo` does minus the delta/swing math), one library for all of them. Only the Hips position differs with character height: a tiny per-character `hips_scale` (character hips rest height / reference hips rest height) applied to the Hips position by the existing arm IK modifier, so no per-character copy of any clip.
- **The old Polygon (Apocalypse / Synty) bodies** keep the retarget path (swing-fixed, `docs/animation-audit.md`). If every character is moved to Mixamo, the Polygon path and `polygon_anims.res` can be retired later; until then both libraries exist and a character picks its library by skeleton family.
- **Trial first:** Casual Male (and Female, whose FBX export is already in the private repo) through the full path: prep → bake 10 clips → run the grip smoke check, the vault and climb checks and one render. If the arm IK frames (`_ref_hand`, the T-pose finger direction) disagree with Mixamo's rest, that shows up here, cheaply.

## 5. How clips get role names, loop, in-place and speed

- **Role / class:** from the name, as above. `animation/intake_report.md` lists every clip with its role and anything unmatched, so a bad name is caught the day it arrives.
- **Loop:** by name (`idle`, `walk`, `run`, `sprint`, `crouch`, `strafe`, ... or a `Loop` word), already in `ClipTable.is_loop`. Exceptions go in `animation/clip_overrides.json` (loop on/off, forced role, trim start/end, speed): data, reloadable with F4.
- **In place:** the user ticks "In Place" on Mixamo. If a travelling clip still arrives with root motion, the bake removes the forward drift as it does today (`locomotion` branch).
- **Ground speed / no sliding:** the bake measures the planted-foot speed of every travelling clip and stores it as the clip's `speed` (done Dec 20, `_stamp_foot_speeds`); the player, squad and zombies scale the clip by move speed / that. A Mixamo walk made at "1.4 m/s" will therefore not skate.
- **Mirrors:** Mixamo's "Mirror" option or a code-side mirror (swap L/R tracks) gives left/right strafes and turns from one clip. Later, only if wanted.

## 6. Size and loading budget for ~1000 clips

Today: 137 clips = 3.5 MB (rotation keys at 30 fps with redundant keys dropped by `_simplify`), about 25 KB per clip. 1000 clips ≈ 25-40 MB baked.
- **Split into libraries by use, load on demand** (`AnimationLibrary` per pack, `ResourceLoader.load_threaded_request`):
  - `core` (always): locomotion, aim, fire, reload, hit, death, vault/climb for the player's four weapon classes + unarmed: about 150 clips, 4-5 MB.
  - one pack per weapon class (loaded when that class is in the loadout), `reactions`, `idles_emotes` (loaded when NPCs/ambient need them), `zombie` (the Zombies thread already uses slices of about 60), `npc_work`.
  - Resident budget: 8 MB of animation data. A character plays from the libraries it needs, not all.
- **Smaller files:** tighten `_simplify` (angle epsilon per bone class, 0.25° on the limbs, 0.1° on the spine), drop finger tracks on clips that do not need fine fingers, 30 → 24 fps resample for slow idles. Measure per library and record in `docs/optimization.md`.
- **Where the baked libraries live:** NOT in the patch `.pck` and not in git history churn. Baked in CI (or locally) from the Drive sources, shipped only in the full build. Dev machines fetch the baked libraries from a `Baked/` folder on the Drive, or run `animation/intake.sh`. Hot reload while playing works on the small `core` library.

## 7. Keeping raw Mixamo out of the patch and the export

- New raw sources go to `godot/animation/src_mixamo_drive/` (git-ignored) or are read straight from `synty/mixamo/` (private repo, as the other packs). Existing `animation/src_mixamo/` (12 rifle clips) stays as is, already excluded from exports (`animation/src_*/*`).
- Export presets: `exclude_filter` already holds `animation/src_*/*` and `Assets/*`; add `Mixamo/*`, `Characters_with_skin/*`, `Animations_no_skin/*`.
- `tests/patch_check.gd` now also fails the patch check on any path containing `mixamo`, `animations_no_skin` or `characters_with_skin` (done now, one line). It already blocks `.fbx`, `.res` (baked libraries), and `polygon_anims`.
- Mixamo licence: free for use in games, not redistributable as stand-alone assets: the Drive folder stays private to us, the repo copies stay in the private repo, only baked results ship in the game build.

## 8. Order of work once HQ releases the hold

1. Pull Casual Male + Casual Female + 10 clips (rifle idle / walk / run / strafe L R back, aim, reload, a melee swing) → prep + bake + smoke + one contact sheet. Decide: Mixamo family as the main skeleton, yes or no.
2. If yes: the character prep script, the `core` library, the hips scale, then class packs in the order the user downloads them.
3. Retire the Polygon retarget path once no character uses it.

## 9. What I need from the user (short)

1. The Drive folder name and the layout above (or tell me yours and I adapt).
2. One with-skin T-pose FBX per character, name = the game's character name. Casual Male and Female first.
3. For each clip: Without Skin, 30 fps, no keyframe reduction, In Place for locomotion, name with the weapon class word.
4. A priority list: which weapon classes and which roles first (my suggestion: rifle, pistol, melee, unarmed core; then shotgun, SMG; then idles/emotes; then zombies).
5. Tell me which characters are zombies (they use the `Zombie` clips) and which are people.
