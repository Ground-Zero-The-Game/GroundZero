# Debugger: F8 bug reports to triage

**Decision (Dec 21, the user's own call): reports go to a PUBLIC repo, `Ground-Zero-The-Game/GroundZero-Reports`.** His voice and screens are public. The main repo is never touched by the game. No Cloudflare, no Worker.

## Flow
1. **The game records all the time** (on by default; a small red "REC" shows top right; pause menu > Debug has a switch). It keeps the last 30 s of screen (2 frames a second, 640 px) and the last 30 s of microphone (mono, 11 kHz) in MEMORY ONLY, through the pause menu and the RTS view. Nothing is written or sent until you press F8.
2. Walk through the problem and talk it through. Press **F8** (no pause, no text box): one zip in `user://bug_reports/` with `frames/*.jpg`, `screenshot.jpg` (full size), `voice.wav` (30 s), `state.json`. About 3 MB.
3. **Upload (direct to GitHub, in `ui/bug_report.gd`):** commit `reports/<id>.zip` to the Reports repo, then open an issue labelled `bug` (build, state summary, link to the zip). Toast "Report sent". The token is a fine-grained token for the Reports repo ONLY (Contents + Issues write). It is NOT in git: CI writes it to `godot/bug_token.txt` from the secret `REPORTS_TOKEN` just before the exe export and deletes it right after (so the public patch never holds it). Worst case someone with the exe spams the Reports repo; the main repo is unreachable with it.
4. **Fallback:** no token in the build (a dev run) or offline: the zip stays in `user://bug_reports/` (pause menu > Open bug reports folder) and retries at the next launch. Sent zips move to `bug_reports/sent/`.
5. In the Reports repo, `.github/workflows/transcribe.yml` runs Whisper (`faster-whisper`, base.en, on CPU) on `voice.wav` and comments the transcript on the issue. Claude cannot listen to wav files. Not verified until the first real report.
6. The hourly triage session (it first attaches the Reports repo with `add_repo`) reads new `bug` issues without `triaged`, reads the transcript comment, looks at the screenshot and frames, picks the owner from the table below, sends that thread a `send_message` (the user's words, symptom, suspected cause, frame names), then comments the owner on the issue and labels it `triaged` + the owner label. The owner thread fixes it, pushes to main of the GroundZero repo and comments and closes the report issue.

## One-time setup (the user, 3 steps)
1. GitHub: create the repo `Ground-Zero-The-Game/GroundZero-Reports` (public). Done: it exists, with the workflow and README.
2. GitHub > Settings > Developer settings > Fine-grained tokens > Generate. Resource owner Ground-Zero-The-Game, repository access **only GroundZero-Reports**, permissions Contents = Read and write, Issues = Read and write. Copy it (never paste it in chat).
3. Main repo GroundZero > Settings > Secrets and variables > Actions > New repository secret, name **REPORTS_TOKEN**, paste the token. The next build contains it.

## Owner table (kept current by Debugger)
| Symptom / clue | Owner label | Thread |
|---|---|---|
| gun, ammo, aim, recoil, muzzle, viewmodel, melee | weapons | Weapons |
| clip names, T-pose, sliding feet, blending, camera bob | animation | Animation |
| zombie does not spawn / wrong number / wave timing / spawn points | zombies-spawning | Zombies · Spawning |
| zombie AI, chase, attack, damage, hordes | zombies-behaviour | Zombies · Behaviour |
| terrain, city, collision, falling through map, doors, buildings | world | World |
| lighting, sky, time of day, lamps, fog, weather, post-processing | atmosphere | Atmosphere |
| map editor tools, placing/saving map objects | map-editor | Map Editor |
| RTS camera, selection, squad orders, command UI | rts | RTS |
| HUD, menus, F8/pause/perf/gfx panels, settings | ui | UI / Foundation |
| test failures, repeat repro, regressions | qa | QA |
| anything else | other | ask the user |
Thread ids: `list_sessions` (titles start `GZ · Godot ·`). If none exists for an owner, tell the user (do not guess another thread).

## How to test
1. In game: wait 30 s, press F8: the game does not pause; the toast says "Report sent" (or the local-save text in a dev run). Unzip a report: up to 60 frames, screenshot.jpg, voice.wav (about 30 s), state.json.
2. In the Reports repo: a new `reports/<id>.zip` on main and an issue labelled `bug`; within a few minutes a transcript comment.
3. Smoke test: `_bugrec` in `godot/tests/smoke.gd` checks the buffers are about 30 s, the zip has frames + wav + state, and saving does not pause.
