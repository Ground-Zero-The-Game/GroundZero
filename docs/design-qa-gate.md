# QA playthrough as a release gate (user, Dec 21)

User's words (typed): when things are pretty much ready to ship and he hasn't seen them, a thread can ask for a playthrough of its update. If the thread is not satisfied with the result, it updates and runs it back through the playthrough. The playthrough only runs through it and reports; the first thread does the editing until it is approved.

## Flow
1. A feature thread finishes a change, its own tests are green and it is on its branch/main.
2. It sends QA a **request**: what changed, what to exercise (scenario name or a short script), pass criteria (measurable), branch/commit.
3. QA runs the playthrough (headless, several seeds) and replies with a **report**: PASS / FAIL, per-criterion result, seeds and repro steps for failures, errors found. QA does NOT edit the feature, it only tests and reports. (It may add or fix its own test scripts under `godot/tests/qa/`.)
4. FAIL: the requesting thread fixes at the cause and requests again. Loop until PASS.
5. PASS: the thread tells HQ "QA passed" with the report link; HQ may then call the build ready for the user.

## Rules
- QA runs ONLY on request (no constant running): cheap, and the thread's cost is bounded by loops.
- Detectors are measurable only (script errors, stuck entities, out of bounds/NaN, frame/step budget, goals that never complete, pop-in near the player, missing meshes). Looks/feel are never judged by QA: those go to the user via clips.
- A flaky result is reported as flaky with the seeds, never silently retried until green.
- Reports go to `docs/qa-reports/<date>-<feature>.md`; open findings that belong to nobody go to `docs/qa-findings.md`.
- Cheaper run (user's wish): QA thread uses the smallest model tier or runs as a scheduled/one-shot job per request, not as a long-lived session. HQ decides with the user.

## First scenarios (HQ suggestion)
- Horde arrival: Creative mode, extra squad 1, stand in the street 60 s; no pop-in within 45 m, attackers <= N, no deep body overlap, step time in budget.
- RTS squad: order across a 0.9 m barrier, vault, reach waypoint.
- Player locomotion: diagonal run, no foot slide.
- Weapons: draw/stow keeps the sling transform.

## Look review by QA (user "Yeah.", Dec 21): nobody marks their own homework
After the back-sling miss (docs/investigation-back-sling-review.md) the QA thread also does the LOOK review of every visible change.
- **Who:** the QA thread, session `session_01E8CLS13HQbkJpvb9y8yiYB` (GZ · QA · Playthroughs), on request only.
- **Request (visible work):** the owning thread renders a contact sheet (several angles/states; e.g. back/side/3-4, walk/run/aim/crouch for gear and animation; day/night and near/far for lighting; before/after for UI), commits it under `docs/shots/review/<feature>-<date>.png` on its branch, and messages QA: what changed, branch/commit, the sheet path, what "good" means.
- **QA looks at the sheet** (it can open images) and checks: floating parts, clipping through the body, parts sticking out or wrong scale, missing textures, z-fighting, unreadable UI, lighting that contradicts time of day, comic/out-of-style assets (user prefers a grounded, realistic mood), plus the measurable playthrough checks. It replies **OK** or **BOUNCE with notes** (what is wrong, where in the sheet).
- **Gate:** visible changes go to `main` only after **QA OK** (data-only/invisible changes are exempt). The author fixes and re-requests until OK. QA never edits the feature.
- **Limits, said plainly:** the cloud renderer is software GL (rough, ~1 fps), so QA judges placement, clipping, scale, obvious lighting/readability problems, not fine aesthetics or feel. The user still judges look and feel from builds and clips. HQ spot-checks QA sheets.
- **Cost:** QA runs only per request, so cost scales with changes made; HQ may move it to a cheaper tier later.
