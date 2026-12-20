# Animation retarget audit (Dec 20)

Why: the user said the baked animations look wrong (limbs bend and twist, characters slide). This audit measures every clip in `polygon_anims.res` (137 clips) against its source FBX, and the feet against the ground.

Tools: the numbers come from throwaway scripts (pose the source skeleton and the baked clip on the character at the same time, compare). The fixes are in `animation/bake_anims.gd`; `intake.sh` re-runs them.

## 1. Limb and spine direction (source pose vs baked pose on the character)

For 14 segments (spine x3, neck, upper and lower arms, upper and lower legs, feet) the angle between the source bone direction and the baked bone direction, sampled every 0.1 s.

**Synty clips (125 clips): all within 0.9° worst case.** The retarget (global rotation delta onto the character's rest pose) is faithful for the Synty rig: the two rigs rest in the same directions (bone roll axes differ by 90-180°, which the global-delta method cancels).

**Mixamo rifle clips (12 clips) had a constant offset**, not a per-frame error: the Mixamo rest pose is not the Apocalypse rest pose (more S-curve in the spine, arms 4-5° off, feet 8° off). Delta retargeting keeps that offset in every frame, so the torso bent and the feet pointed the wrong way. Fix: after the delta, each bone is swung so its direction matches the source bone's direction (`_bake_mixamo`, "swing fix"), twist stays from the delta.

| Clip | Before: mean angle | After |
|---|---|---|
| Grab_Rifle_From_Back | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Put_Back_Rifle | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Crouch_Walk | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Death | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Idle | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Idle_1 | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Rubbing_Eyes | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Run | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Shielding_Face | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Rifle_Start_Run | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Shoot_Rifle | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |
| Walk_With_Rifle | 4.6° (worst 11.3° at Spine_03) | 0.1° (worst 0.8°) |

Largest offsets before the fix (Rifle_Idle): Spine_01 11.3°, Spine_03 11.3° (opposite directions: an S-bend in the torso), feet 7.8°, upper arms 5.0°, forearms 4.0°. After: all under 1°.
Render: `docs/shots/retarget_rifle_idle_before_after.png` (top row before, bottom row after; side and front).

## 2. Foot slide

The game moves the character at a ground speed and plays a locomotion clip at `speed / ref`. The clip's `ref` must be the speed its planted foot moves at, otherwise the feet skate. Before: Mixamo clips had the root-motion speed as `ref` (correct to 2%: walk 2.14 vs 2.18 measured, run 3.64 vs 3.68), but the Synty clips had **no ref at all**, so the game used hard-coded guesses.

| Clip | Ref the game used | Planted-foot speed (measured) | Slide before |
|---|---|---|---|
| Walk_F (now used by melee / unarmed) | 2.14 (the rifle walk's) | 1.44 | feet 33% too slow |
| Run_F (squad, zombies, melee / unarmed) | 4.0 (player), 4.2 (zombies), 3.8 ground speed at 0.95x (squad) | 2.58 | feet 35-39% too slow |
| Sprint_F | 6.2 | 7.24 | 14% too fast |
| Run strafes and back-run | 4.0 | 2.87-3.13 | 25-30% too slow |
| Walk strafes and back-walk | 1.5 | 1.43-1.45 | fine |
| Crouch strafes | 1.4 | 1.41-1.44 | fine |

Fix: the bake now measures the planted-foot speed of every travelling clip (stance frames of the ankle) and stores it as the clip's `speed` meta; the player's strafe / back-run path, the squad's run and the zombies' `walk_clip_speed` / `run_clip_speed` (1.45 / 2.6) use it. A smoke check requires a sane foot speed on the main locomotion clips.
Not changed: how fast the characters move (design speeds), only how fast the legs cycle. Running legs cycle faster now (a 5 m/s run plays Run_F at about 2x).

## 3. Not fixable by the bake

- **Idle poses with a rifle** (Rifle_Idle etc. are Mixamo: they hold the rifle for a Mixamo body; the arm IK pulls the hands onto the gun, so a small disagreement remains in the forearm twist). Nothing more to fix in the bake; judged only by eye.
- **Fingers** are not baked (skipped); the hands rely on the code's finger curl.
- New Mixamo clips: Mixamo rigs per character, so each skinless clip must be downloaded for the same character; the bake needs the `mixamorig_` bone names (see `animation-intake.md`).
