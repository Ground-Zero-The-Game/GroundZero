# Debugger: F8 bug reports to triage

**Privacy first:** the GitHub repo is PUBLIC. Reports hold frames and the user's voice, so they never go to GitHub (no `bugreports` branch, no issue with attachments). They go to a **private Cloudflare R2 bucket** through the bugbox Worker.

## Flow
1. **The game records all the time** (on by default; a small red "REC" shows top right; pause menu > Debug has a switch to turn it off). It keeps the last 30 s of screen (2 frames a second, 640 px) and the last 30 s of microphone (mono, 11 kHz) in MEMORY ONLY, through the pause menu and the RTS view. Nothing is written or sent until you press F8.
2. Walk through the problem and talk it through. Press **F8** (no pause, no text box): the game writes one zip to `user://bug_reports/` with `frames/*.jpg` (the last 30 s), `screenshot.jpg` (full size, at F8), `voice.wav` (the last 30 s), `state.json`. Toast "Saved". About 3 MB, under the 8 MB limit. The pause menu's Debug tab also has "Send bug report" and "Open bug reports folder".
3. **Interim (no Worker yet, `BUGBOX_URL` empty):** the toast says: pause menu > Open bug reports folder, drop the zip into Drive: Ground Zero / Playtests. A Drive upload from the game is not possible without a token inside the game, and the game must never hold a token. Claude cannot listen to `voice.wav`; there is no simple offline transcriber in Godot, so until the Worker exists the user's words reach triage only if they also say them in chat. Not blocking.
4. **Later (Worker deployed):** the game POSTs the zip to `BUGBOX_URL` (toast "Report sent", or "Saved locally, will retry"; unsent zips retry at next launch, sent ones move to `bug_reports/sent/`).
5. The Worker stores `zips/<id>.zip`, runs **Workers AI Whisper** on `voice.wav` and stores `transcripts/<id>.txt` plus `manifests/<id>.json` (id, time, build, short state, transcript) in R2. A transcription failure never loses the report (`transcript_error` is set).
6. The hourly triage session reads untriaged reports from the Worker, reads the transcript, looks at the screenshot and frames, picks the owner from the table below and sends that thread a `send_message` with the user's words (transcript) and the key frame names. Then it marks the report triaged.

## Worker API (`bugbox/`)
Game: `POST /` zip + headers `X-GZ-Client: gz-bugbox-1`, `X-GZ-Build`, `X-GZ-State`. Limits: 8 MB, 5 per minute per IP.
Triage (header `Authorization: Bearer <TRIAGE_KEY>`): `GET /reports` (untriaged manifests), `GET /reports/<id>/zip`, `POST /reports/<id>/triaged` with `{"owner":"..."}`.

## One-time setup (the user; needs Cloudflare API access first)
Blocker: the Cloudflare API token (host `api.cloudflare.com`) must be saved by the user in the environment's **Network secrets** (never in chat). Then a new session creates R2 bucket `gz-bugbox` and the Worker `gz-bugbox`. By hand instead:
1. Cloudflare dashboard > Storage > R2 > Create bucket `gz-bugbox` (private, the default).
2. Workers & Pages > Create > Import a repository > GroundZero, name `gz-bugbox`, **Root directory `bugbox`**, deploy command `npx wrangler deploy`.
3. Worker > Settings > Variables and Secrets > Add **Secret** `TRIAGE_KEY` = a long random string. Also save the same string as a Network secret (Bearer) for the Worker's host so the triage session can send it.
4. Open the Worker URL: it says `bugbox ok`. Give the URL to Debugger (goes into `BUGBOX_URL`, then rebuild the exe).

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
1. In game: wait 30 s, press F8: the toast shows the Drive hint, the game does not pause; unzip: up to 60 frames, screenshot.jpg, voice.wav (about 30 s), state.json. The smoke test (`_bugrec` in tests/smoke.gd) checks the buffers are about 30 s, the zip has frames + wav + state, and saving does not pause.
2. Worker (the Whisper step is unverified until deployed): `curl -X POST -H 'X-GZ-Client: gz-bugbox-1' --data-binary @report.zip <url>` gives `{"ok":true,"id":...}`; `curl -H "Authorization: Bearer <key>" <url>/reports` lists it. Over 8 MB gives 413, 6+ a minute gives 429, a missing header gives 403, no/bad Bearer on `/reports` gives 403.
