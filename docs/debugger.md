# Debugger: F8 bug reports to triage

**Privacy first:** the GitHub repo is PUBLIC. Reports hold frames and the user's voice, so they never go to GitHub (no `bugreports` branch, no issue with attachments). They go to a **private Cloudflare R2 bucket** through the bugbox Worker.

## Flow
1. In game press **F8**: the game pauses and records the mic. Say or type what is wrong, press Enter. (Esc cancels. The panel has an "Open reports folder" button.)
2. The game writes one zip to `user://bug_reports/`: `frames/*.jpg` (the last 30 s, 2 per second, 640 px), `screenshot.jpg` (full size, at F8), `state.json`, `note.txt`, `voice.wav` (mono, 11 kHz, max 90 s). It stays under 8 MB.
3. **Interim (no Worker yet, `BUGBOX_URL` empty):** the game opens the reports folder and shows "Drop the zip into Drive: Ground Zero / Playtests". HQ / triage read it there. A Drive upload from the game is not possible without a token inside the game, and the game must never hold a token.
4. **Later (Worker deployed):** the game POSTs the zip to `BUGBOX_URL`. Toast "Report sent" or "Saved locally, will retry" (retries at next launch; sent zips move to `bug_reports/sent/`).
5. The Worker stores `zips/<id>.zip` and `manifests/<id>.json` (id, time, build, typed note, short state) in R2.
6. The hourly triage session reads untriaged reports from the Worker, looks at the frames and note, picks the owner from the table below and sends that thread a `send_message` with the user's words and the key frames. Then it marks the report triaged.

## Worker API (`bugbox/`)
Game: `POST /` zip + headers `X-GZ-Client: gz-bugbox-1`, `X-GZ-Build`, `X-GZ-Note`, `X-GZ-State`. Limits: 8 MB, 5 per minute per IP.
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
1. Interim: F8, type a note, Enter: folder opens, toast shows the Drive hint; unzip: frames (up to 60), screenshot.jpg, state.json, note.txt, voice.wav.
2. Worker: `curl -X POST -H 'X-GZ-Client: gz-bugbox-1' --data-binary @report.zip <url>` gives `{"ok":true,"id":...}`; `curl -H "Authorization: Bearer <key>" <url>/reports` lists it. Over 8 MB gives 413, 6+ a minute gives 429, a missing header gives 403, no/bad Bearer on `/reports` gives 403.
