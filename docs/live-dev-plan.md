# Live development: talk to Claude inside the game, see changes without restarting (HQ, Dec 20)
User (typed, "Yeah, 100%"): wants to hop in the game, ask Claude to change something, and see it change on screen without restarting. The map/base editor ties into this.

## Security rule (unchanged)
The game NEVER holds a GitHub token or a Claude/API key. Everything goes through a Cloudflare Worker (`gz-bugbox`) that holds the secrets. Needs the Cloudflare token via `request_credential` (user, optional, not done yet).

## Three layers, build in this order
1. **Live data (no restart, no Claude needed): do first.** Tuning values and content as `.tres`/JSON (weapon stats, zombie difficulty, loot tables, weather weights, crowd tiers, map objects) reload while playing: file watcher in a dev build + a Debug "Reload data" key (ResourceLoader CACHE_MODE_REPLACE, then emit `Data.reloaded`). Systems read data through one place so they pick up changes. The map editor already edits placed objects live, so map/base edits are instant by nature; make its changes save + reload without leaving the game. Owner: Map Editor + World (data readers), each thread's tuning goes through data.
2. **Fast patch (restart in seconds, keeps your place): L1 in backlog.** CI builds a small .pck on every green main (no Synty/Polyart/Sonniss files); the game's Update button downloads it, auto-saves, restarts and resumes at the same spot. Owner: UI + CI. Needs the Worker/patch hosting (Cloudflare).
3. **Talk to Claude in the game.** The "Ask Claude" box (editor, F10) writes a request (text + screenshot + position) to the Worker queue; a Claude session (HQ or the Debugger's triage) reads the queue, edits the repo (data first, code if needed), pushes; CI makes the patch; the game gets "Update ready" or, for data-only changes, applies them live via layer 1. Voice later (his phone call assistant already exists). Latency target: data-only change visible in ~1-3 min; code change in ~5-10 min with a quick restart. Honest limit: Claude runs in the cloud, so a change is never truly instant; layer 1 makes the common ones feel live.

## Order of work
A. Map Editor: data hot reload + "Reload data" key + save/reload map objects without leaving the game (spec first, small).
B. UI/CI: L1 patch pipeline + Update button resume (blocked on Cloudflare token for hosting).
C. Debugger/HQ: Worker queue + request pickup loop (blocked on token).
D. Move tuning knobs into data files, thread by thread (rule: any number a human might want to change lives in a .tres).

## Layer 1, part A spec (Map Editor thread, Dec 20): data hot reload + live map
**What a system does to take part:** read its numbers from a `.tres` (or JSON) through `ResourceLoader.load(path)` / the usual `preload`, then connect once: `main.data_reload.reloaded.connect(func(paths: Array) -> void: ...)` and re-read what it cached when its path is in `paths`. Nothing else.
- **`DataReload` node** (`godot/editor/data_reload.gd`, child of main as `main.data_reload`). Dev builds only (`OS.has_feature("editor")`, debug build, or env `GZ_DEV=1`); a release export never polls.
- **Watch:** a 1 Hz timer (not per frame) checks modification times of `.tres`, `.res` and `.json` files in the watched folders (default: weapons, enemies, player, atmosphere, rts, squad, editor/maps, editor/templates; others via `watch_dir(path)`), a slice of 60 files per tick. A changed `.tres` is reloaded with `CACHE_MODE_REPLACE` (existing references see the new values), then `reloaded(paths)` fires once per tick.
- **Reload key:** action `reload_data` (default **F4**) and Pause > Debug "Reload data": reloads every watched resource, then emits `reloaded`.
- **Live map (B):** the editor listens to the same signal. A changed map file (saved in the editor, or edited by Claude and applied by a patch) rebuilds the map objects in place, time-budgeted over frames; no restart, and play mode shows the objects too (solid, with their colliders). Ctrl+S in the editor writes `editor/maps/live.json`; the game loads it at start.
- **Not in scope:** the Worker and the patch pipeline (layers 2 and 3). Ask Claude still writes local files only.

## Status (HQ, Dec 20 ~17:00 UTC)
- Cloudflare API token ALREADY CREATED by the user (named "Ground Zero ..."; he rolled it once). Do not ask him to create another. It must go ONLY into the cloud environment's Network secrets for host `api.cloudflare.com` (environment menu > Edit), never in chat (the request_credential form failed: HQ session too long). A NEW session (Debugger or fresh HQ) picks it up; then set up the Worker + R2 per docs/debugger.md and this plan, set CI `PATCH_UPLOAD_URL`/`PATCH_UPLOAD_TOKEN`, tell UI the public BASE_URL (ui/updater.gd).
- Game side of updates is finished (UI, tools/test_update.sh). Layer 1 data reload is finished (Map Editor, F4).
