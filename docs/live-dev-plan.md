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
