# Ground Zero: Blender pack (private, do not share)

This holds Synty art we are licensed to use in our own game only. Keep it off public sites and do not send it to anyone outside the project.

**File:** `ground_zero_player.glb` (about 10 MB)

## What is inside
- **Body:** the soldier (Military pack, male 01) with its skeleton ("Armature", 50 bones, the same bone names the game uses: Hips, Spine_01..03, Shoulder_L/R, Elbow_L/R, Hand_L/R, Thigh/Knee/Ankle...).
- **Six guns**, each a separate object parented to the **right hand bone (Hand_R)** exactly the way the game holds it:
  Rifle, Pistol, Shotgun, SMG, Bolt_rifle, Revolver (objects named `Gun_Rifle` etc.).
  Under each gun there are small empties:
  - `Grip_<gun>`: where the right hand holds it (the hand already sits there).
  - `Support_<gun>`: **where the left hand has to go** (the handguard).
  - `Magazine_<gun>`: where the left hand goes during a reload.
  - `Muzzle_<gun>`: the barrel tip (shots leave from here and travel along its forward direction).
  To look at one gun, hide the other `Gun_*` objects (eye icon).
- **59 animations** (Blender calls them Actions, they are also set up as NLA tracks): idle, walk, run, sprint, crouch, strafes, jump, hit reactions, deaths, knockdown, plus the Mixamo rifle clips (Rifle_Idle, Rifle_Run, Walk_With_Rifle, Shoot_Rifle, Rifle_Crouch_Walk, Rifle_Death, Rifle_Start_Run, Rifle_Shielding_Face, Rifle_Rubbing_Eyes, Grab_Rifle_From_Back, Put_Back_Rifle...). In Blender they show with an `_Body` ending (for example `Rifle_Idle_Body`).
- **Not inside, because they do not exist as clips:** aim-down-sights, reload, recoil and the hand-on-gun poses. In the game those are made by code (the arms are pulled onto the gun every frame). You can author them here as new actions (see below); the first-person view uses the same body, there is no separate first-person arms model.

## Open it in Blender (3.6 or newer; tested in 4.0)
1. Start Blender, delete the default cube (select it, press X).
2. **File > Import > glTF 2.0 (.glb/.gltf)**, pick `ground_zero_player.glb`.
3. Press **Z** and choose Material Preview if you want colours. The character is tiny-detail low poly: that is normal.
4. To play a clip: click the Armature (called `Body`), open a **Dope Sheet > Action Editor** and pick an action from the list (for example `Rifle_Idle_Body`). Press space to play.

## What to edit
- Pose a hand on the gun: select the Armature, press **Ctrl+Tab** (Pose Mode), pick `Hand_L`, move it to the `Support_<gun>` empty (turn the fingers into the handguard). The right hand already sits on the grip; you can adjust the arm and the shoulder.
- Change an existing clip: pick the action, move to a frame, pose the bones, press **I** to key them.
- Make a new pose or loop (for example `Rifle_Aim`, `Rifle_Reload`): make a new action in the Action Editor (New button) with a name that has no spaces, and key the bones.
- Keep the skeleton as it is: do not rename, delete or add bones, do not change the armature's scale or rotation, and do not move the `Gun_*` objects away from Hand_R. Edit poses only.
- Frames: animations were captured at 30 frames per second.

## Export back
1. **File > Export > glTF 2.0 (.glb)**.
2. In the export panel: format **glTF Binary (.glb)**, tick **Animation** and **NLA Tracks / Actions** (all actions), tick **Include > Selected Objects** OFF (export the whole scene).
3. Save it as, for example, `ground_zero_edit_01.glb`, and send it to us (or put it in `godot/animation/blender_in/` of the repo).

## How we load it into the game (Godot side, for the developers)
1. Put the exported `.glb` into `godot/animation/blender_in/`.
2. Run: `godot --headless --path godot -s res://animation/import_blender.gd`
   It copies every animation from the file into `godot/animation/polygon_anims.res` (the game's clip library): a clip with the same name replaces the old one, a new name is added, the `_Body` ending is removed, only bone rotations (and the Hips position) are used, so the body cannot stretch.
3. Run the smoke test (`godot/tests/run.sh`) and commit `polygon_anims.res`.
4. New clips (such as `Rifle_Aim`) also need a line in `godot/animation/clip_table.gd` or the weapon/arm code to be used. Tell the Animation thread the clip names.
- Heads up: in the game the arm code (`arm_ik.gd`) pulls both hands onto the gun on top of every clip, so a hand pose made in Blender is only fully respected where we switch that off (planned: a per-clip "keep the clip's hands" switch). Tell us which clips you care most about.

## Checked
The pack was imported into Blender 4.0 (body, 50 bones, 6 guns on Hand_R, 59 actions), re-exported, and loaded back through `import_blender.gd`: all 59 clips replaced, rotations within a few degrees (Blender resamples to 30 fps), and the whole game test (`tests/run.sh`) passed with the round-tripped clips.

## How the pack was made
`godot --headless --path godot -s res://animation/export_blender.gd` (script: `godot/animation/export_blender.gd`). Run it again after the game's guns or clips change.
