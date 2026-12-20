# Animation intake (A9): how new Mixamo clips get into the game

## For the person downloading from Mixamo
Mixamo settings for every clip: **Format FBX Binary (.fbx)**, **Skin: Without Skin**, **30 fps**, keep **"In place" ticked** for walking/running/strafing clips. Use Mixamo only (not Mocap Online).

**Naming matters.** The game decides what a clip is for from its FILE NAME. Mixamo names the file after the clip ("Pistol Idle.fbx"), which already works. If a clip has no gun word in its name, put the gun class first when you save it, for example `Pistol_Walk.fbx`, `Shotgun_Reload.fbx`, `SMG_Run.fbx`, `Sniper_Aim.fbx`, `Revolver_Idle.fbx`, `Melee_Swing.fbx`. A name with no gun word is treated as "unarmed" and is used for everyone who has no clip of their own. Words the game understands (any part of the name, spaces or underscores): idle, walk, run/jog, sprint, crouch, strafe left/right, turn, jump, aim, fire/shoot, recoil, reload, draw/equip/grab, holster/put back, attack/swing/punch/kick/combo/takedown, hit/react/flinch, death/dying, knockdown, get up, vault, climb, loot/pick up/rummage, search/inspect, open door, hammer/repair, carry, wounded/injured/limp, flee/panic/scared, salute/wave/point/gesture/command.

## Shopping list (what to look for in Mixamo, per gun)
Honest note: I could not verify Mixamo's exact clip names from here (the web only showed other vendors' packs), so these are SEARCH WORDS: type the gun word in Mixamo's search box and download the clips that match each line. Every clip you download is matched to a role (the report says which, and whether the game already plays that role), so extra clips are fine.

For each of **rifle, pistol, shotgun, SMG, sniper/bolt, revolver** (rifle and the Pro Rifle clips we already have count as done: idle, walk, run, crouch walk, shoot, death, start run, hit, draw, holster):
1. idle (2 variants if possible) and a crouch idle
2. walk, run, sprint (or jog), crouch walk
3. strafe left, strafe right, walk backward (each with the gun)
4. aim / aiming idle (gun raised) and aim-and-walk
5. fire / shoot (single shot) and, if there is one, recoil
6. reload (and "reload crouch" if offered)
7. draw / equip and holster / put away
8. turn left / turn right (standing)
9. hit reaction (front/back/left/right), death (any 2-3), get up
10. jump / vault / climb over (one set is enough: they work for every gun)

**Melee** (knife, bat, axe, machete, sword): idle, walk, run, swing (2-3 variants), combo, takedown / stealth kill, block if any.

**No weapon (everyone else: civilians, squad without a gun):** idle, walk, run, sprint, crouch idle/walk, strafes, jump, vault, climb, loot / pick up / search / open door / hammer / repair, carry (box), wounded walk / limp, panic / flee / scared run, salute / wave / point / "come here" gestures, death, hit reactions, get up.

## For the developers
1. Put the new `.fbx` files into `godot/animation/src_mixamo/` (private; never committed to a public place).
2. Run `godot/animation/intake.sh`. It bakes every FBX there (and the Synty ones) onto the game skeleton into `polygon_anims.res`, names each clip from its file name, decides loop / in-place from the roles its name fits, and writes `godot/animation/intake_report.md` (length, loops, root motion, roles, and whether the game plays that role yet, or UNUSED).
3. Anything the report lists under "Unmatched clips" needs a rename or a new rule in `ROLE_RULES` (`godot/animation/clip_table.gd`).
4. Run `godot/tests/run.sh` (it fails if a clip is neither mapped to a role nor on the `UNUSED` list) and commit `polygon_anims.res` and the report.

How the game uses them: the player asks for a clip by role and weapon class (`ClipTable.role_clip`): the gun's own class first, then the rifle's, then the generic clips, then the old code. So a `Pistol_Idle` clip is used automatically the moment the pistol is in hand. Played today: idle, walk, run, sprint, start run, crouch idle/walk, fire (walking with the gun up), draw, holster, hit, death, search (idle fidget), and for squad work actions loot/search/open door/hammer/melee. Also played now (Dec 19 later): authored aim, reload and recoil clips of ANY gun class (`Pistol_Aim`, `Shotgun_Reload`, `SMG_Recoil`... a class falls back to the rifle's clip, then to the code version; aim and reload keep their own hands), strafe clips made for the gun class, turn-on-the-spot, jump (rising) and fall, vault and climb (the move lasts as long as the clip). Mapped but not yet played by game code (the report says so per clip): carry, wounded, flee, salute/gestures and the ambient actions (they wait for the colony needs). Respect the keep-hands flag (`KEEP_HANDS` in `clip_table.gd`) for clips whose own arm pose should win over the gun grip.

## NPC idle variations and ambient actions (`godot/animation/ambient.gd`)
- **Idle pool:** a character standing still for 8-30 s (random) plays a random variation from the pool of its state: relaxed, alert, wounded, tired, afraid, bored. A clip joins the pools whose words its file name holds (`Tired_Yawn.fbx` joins "tired", `Scared_Idle.fbx` "afraid", armed idles join "alert"). Never the same clip twice in a row, blended in and out, cut at once by orders, movement, alerts or damage (`Director.cancel()`). The squad uses it now (`squad.gd`, set `idle_state`); colonists, guards and civilians call the same `Ambient.Director`. Zombies: `Ambient.pool(names, "relaxed" or "wounded", ...)` gives the idle variants, the Zombies thread decides when to use them.
- **Ambient actions** (`AMBIENT` table): sit, lean, drink, eat, talk, look, work, dance, cheer, cry, cold, wave. Each row has the clip words, the state, the trigger (data for the caller: needs, seat, wall, other NPC...) and a duration; `Ambient.ambient_clip(names, key)` finds the uploaded clip, or "" when none exists yet. Add a row for any clip kind that has no role.
- **Report:** `intake_report.md` has a "used where now" column per clip: the game role it plays, the idle pools it joined, the ambient action it serves, or "not played yet" (a role waiting for a game feature to call it: strafes, turn, jump, vault, climb, carry, wounded, flee, gestures; ambient actions wait for the colony needs to trigger them).

## Synty Idles and Emotes (curated, Dec 20)
68 male clips from the Synty `ANIMATION_Idles` and `ANIMATION_Emotes_And_Taunts` packs are baked into the library under names the role and pool rules understand (`Bored_FootTap`, `Drink_Sip`, `Eat_Small`, `Relaxed_Lean_L_Base_Loop`, `Alert_Look_L`, `Cheer_BeatChest`, `Dance_Twist`, `Gesture_Beckon_Finger`, `Roar_High`, ...). To redo or extend: edit the list in `godot/animation/curate_synty.py` (it extracts from `synty/_source-zips/`; the raw FBX go to `animation/src_synty/curated/`, which is git-ignored and never exported), then run `godot/animation/intake.sh`. The bake now drops keys a straight line already gives, so the library stays small (3.5 MB for 127 clips). Female versions: same names with `_Femn`, not baked yet.

**Melee set (Dec 20):** 8 swing clips from the Synty `ANIMATION_Sword_Combat` pack are baked as `Melee_Swing_Light_A/B/C`, `Melee_Swing_Heavy_A/B/C`, `Melee_Stab_Heavy`, `Melee_Stab_Fencing`, plus `Pistol_Draw` and `Pistol_Holster` (the sword draw/sheathe from the hip, used for the pistol on the thigh); list in `curate_synty.py`, section SW. A melee weapon swung standing still in third person plays one on the body (knife = Stab, swing_time >= 0.6 = Heavy, else Light, cycling). A melee weapon hangs on the back and uses the rifle's over-the-shoulder draw / holster clips; the pistol uses Pistol_Draw / Pistol_Holster.

**Tuning as data (Dec 20):** the clip table rows (speeds, start times, idle loops, fidget timing), keep-hands blend times, hit-reaction speed and animation LOD distances are in `godot/animation/tuning/tuning.json` (defaults stay in `clip_table.gd`, `reactions.gd`, `lod.gd`; a key in the file overrides, a missing key keeps the default). Press F4 (dev build) to reload while playing. Code: `animation/tuning.gd`.

**Drive packs wired (Dec 20-21):** 198 clips from the Mixamo packs on the Drive (rifle 8-way, shooter, pistol, melee axe, injured, zombie, farming, basic locomotion male/female) are baked into the library and classified in `godot/animation/clip_meta.json` (class, roles, move direction, gait, tags, contact frame; written by the bake from `animation/classify.gd`). Where each role plays is in `animation/intake_report.md` (column "where"; "not yet played" = still waiting for a game feature). The packs' skeleton is a 38-bone biped (`bip ...`), retargeted with a frame fix and the spine's second bone driving both upper spine bones. Controls added: Q kick, Z taunt, B emote, right mouse with a melee weapon = guard. The library is stored compressed (`Animation.compress`): 335 clips in 2.9 MB.
