# Debugger: F8 bug reports to triage

**Flow:** F8 in game, say or type what went wrong, Enter. The game saves a zip in `user://bug_reports/` (last 10 s of frames, `state.json`, `note.txt`, `voice.wav`) and POSTs it to the **bugbox** Worker. The Worker commits the zip to the `bugreports` branch (never main) and opens an issue labelled `bug`. An hourly triage session reads new `bug` issues, comments with owner and suspected cause, adds the owner label and `triaged`, and briefs the owning thread. Toast: "Report sent" or "Saved locally, will retry" (unsent zips retry at next launch; sent ones move to `bug_reports/sent/`). The repo must stay **private** (frames and voice).

## One-time setup (user)
1. GitHub: Settings > Developer settings > Fine-grained tokens > Generate. Resource owner: Ground-Zero-The-Game. Repository access: **only** GroundZero. Permissions: Contents = Read and write, Issues = Read and write. Copy the token (do not paste it in chat).
2. Cloudflare dashboard > Workers & Pages > Create > Import a repository > GroundZero. Project name `gz-bugbox`, **Root directory `bugbox`**, deploy command `npx wrangler deploy`. Deploy.
3. The new Worker > Settings > Variables and Secrets > Add > Type **Secret**, name `GITHUB_TOKEN`, paste the token > Deploy.
4. Copy the Worker URL (`https://gz-bugbox.<you>.workers.dev`), open it in a browser: it must say `bugbox ok`.
5. Tell Debugger the URL (it goes into `BUGBOX_URL` in `godot/ui/bug_report.gd`, then rebuild the exe).

## Labels
`bug` (set by Worker), `triaged` (set by triage), owner label: `weapons`, `zombies`, `world`, `animation`, `ui`, `other`; `needs-user` when no owner thread exists.

## Routing table
| Symptom / file clue | Owner label | Thread (title starts `GZ · Godot ·`) |
|---|---|---|
| gun, ammo, aim, recoil, muzzle, viewmodel | weapons | Weapons |
| zombie behaviour, AI, damage, horde | zombies | Zombies |
| terrain, city, collision with buildings, falling through map, lighting | world | World |
| clip names, T-pose, sliding feet, blend, camera bob | animation | Animation |
| HUD, menus, F8/pause/perf/gfx panels | ui | Foundation (`godot/main.gd`, `godot/ui/`) |
| anything else | other | ask the user |
Look up the live thread with `list_sessions`; if none exists, comment and label `needs-user`.

## Triage task
Hourly scheduled task, a fresh Sonnet session each run (prompt in the task itself; cheap exit when no untriaged `bug` issue). Instant wake-up is **not** possible: `watch_url` webhooks only accept deliveries from the artifact service, not GitHub or a Worker.

## How to test
1. `curl -X POST -H 'X-GZ-Client: gz-bugbox-1' --data-binary @some.zip <worker url>` (use a real report zip): expect `{"ok":true,"issue":N}`, a new issue and a file under `reports/` on `bugreports`.
2. In game: F8, type a note, Enter: toast "Report sent". Switch the network off: "Saved locally, will retry"; relaunch online: it sends.
3. Limits: >8 MB gives 413, 6+ posts a minute from one IP gives 429, a missing `X-GZ-Client` header gives 403.
