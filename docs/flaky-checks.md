# Flaky smoke checks (World · Systems)
A flaky check is a bug: fix the cause, never loosen it.

| Check | How often | Cause | Fixed |
|---|---|---|---|
| `rts: a unit blocked by a 0.9 m barrier did not vault` | ~1 in 4 city runs | The test wall (StaticBody3D) was moved after it entered the tree and was sometimes missing from physics queries (ray across it hit nothing), so the unit just walked through. Check now places the body before `add_child` and waits until a ray really hits it (recreates up to 4 times), else fails with "wall never showed up". | y (verify over 12 city runs) |
| `a chasing zombie never asked the level for a path` | ~2 in 8 fast runs | Zombie placed facing a random way; on its first think it lost sight (130 deg cone), dropped to `search` with an empty last-known spot, so no path. Test now faces the player and sets the last-known spot. | y |
| `a zombie at the last known spot never gave up` | ~1 in 8 | A far zombie sleeps in dense fog (`fog_end`), or re-sees a lit player at 40 m. Fixed by Spawning (a77d69a6). | y |
| `search_container did not open` | rare | Search tween cancelled when hurt or pushed more than 2 m. Smoke polls up to 3 s and resets hp. | y |
| Town-region check | pack missing | Skips locally; hard fail only with CI set. | y |
| `rts: the recruit did not follow the player` | seen 1 in 15 (fast, under load) | Open: 14.7 m behind after 15 s with `moving true`, empty cmd. Not yet diagnosed. | n |
| `aim did not recover after the burst`, `right hand ... off the gun grip` | seen 1 each in 15 (fast) | Weapons/Animation thread checks; open, reported to HQ. | n |
| `a melee swing did not play a body swing clip (playing '')` | ~3 in 25 CI runs | Test, not game: the swing leaves the legs alone while the body still moves (>0.5 m/s, by design), and the player was still drifting 0.3-0.6 m/s from the zombie's shove, so no body clip started. Reproduced locally (clip never started; velocity 0.63 at the first swing). Test now zeroes the velocity first and records the clips that start (animation_started) instead of reading current_animation 0.05 s later (a short sped-up stab clip can already be over on a slow frame). | y (Weapons) |
| `first person hip: hands off the grips (left 3.6 cm, Rifle)` | ~1 in 25 CI runs | Not reproduced locally in 7 runs. Likeliest: the check took the max over 40 frames while a one-shot (hit flinch, gesture, draw) was still moving the arms. Test now waits for no switch, no reload and no one-shot before sampling, and the failure message prints the clip, the one-shot and hp so the next occurrence names its cause. | n (watching) |
