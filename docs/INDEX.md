# Ground Zero: notes index and open-asks tracker

**Start here.** Every note, design doc and open user ask is listed once, with owner and status. HQ keeps this current. Rule: any new idea from the user gets a row here in the same turn it is heard (so nothing falls through the cracks), and a thread that finishes something flips its row to DONE.

Status words: **NOW** (being built), **NEXT** (queued, has an owner), **DIRECTION** (vision only, do not build), **BLOCKED** (waiting on something), **DONE**.

## 1. Open asks (user, newest first)
| Ask | Where written | Owner | Status |
|---|---|---|---|
| God mode (invincible player and squad) while in the editor / developer mode, plus a Debug menu toggle | this row | Map Editor (hook), Weapons/Zombies (damage path) | NOW |
| Editor builds the launch map: move mountains, roads, regions that really spawn, saved map = game map | backlog "FRONT OF THE LINE", M5, `map-editor.md` | Map Editor + World | NOW (mountains, roads, launch map, Apocalypse region done; Town, Police, Woodland imports NEXT) |
| Mixamo pipeline: user rigs each character, downloads ~1000 clips Without Skin into Drive `Mixamo/` | `mixamo-intake.md`, `animation-intake.md` | Animation (plan done), user supplies files | BLOCKED on user files |
| Retarget/bending/sliding fixes | `animation-audit.md` | Animation | DONE, needs eyes in a build |
| Boss zombies get their own animations later | `zombie-horde.md`, backlog Special zombies | Zombies + Animation | DIRECTION |
| Military contact: Black Hawk drop, soldier favour, advisors, airstrikes | `design-military-contact.md` | HQ (later several) | DIRECTION |
| Zombie horde: variants, walk smooth, deaths, far hits, spawn spread, heights 1.73-1.88 m | backlog S2, `zombie-horde.md`, `bug-hunt.md` | Zombies | NOW |
| Weapons on body / melee / FP hands | `locked-weapons.md`, `animation-audit.md` | Weapons + Animation | DONE (back/thigh holster, grip, FP scale); user to judge |
| Live development: data reload, Update button, Ask-Claude box | `live-dev-plan.md`, `updates.md`, `debugger.md` | Map Editor, UI, HQ | L1 data reload DONE; updater BLOCKED on Cloudflare hosting |
| Cloudflare Worker + R2 (bug box, patches) | `debugger.md` | HQ/Debugger | BLOCKED: token in environment Network secrets, new session |
| GitHub Actions billing (builds not starting since ~18:07 UTC Dec 20) | this file | User | BLOCKED: fix Billing & plans for the org |
| Steam page + 10 day plan | `steam-page-plan.md` | All threads, HQ | NOW (D1-D10, Dec 21-30) |
| Gear screen (paperdoll) | backlog G1 | UI | NOW |
| Looting, buildings functional, doors, roofs | backlog I3, I4, I5, I6 | World + RTS | I5 DONE, I4 DONE (room-clear/loot on real containers and doors); I3/I6 doors/containers in bug list |
| Outposts, recruiting, survival start | backlog S1, `rts-men-of-war.md` | RTS | outpost claim/upgrade DONE, recruit prototype DONE; S1 DIRECTION |
| RTS line-draw / cover-ghost polish | backlog R2, R6 | RTS | built; DONE unless the user reports defects |
| Trailer shots needing a GPU (outpost radial, roofs in Forward+) | `steam-page-plan.md` | needs a session with a GPU (Map Editor capture helper F6/F7) | BLOCKED: no GPU in cloud |
| Progression vision + zone difficulty | backlog "Progression vision" | World | DIRECTION (slice = steps 1-2) |
| Design feel (no parkour, squads on foot, scarce ammo) | backlog "Design feel" | HQ | DIRECTION |
| Dense street crowds, crowd tiers, perf rules | backlog S2, `performance-rules.md`, `optimization.md` | Zombies + World | NOW |
| Reference skills (7 guides) | `reference-skills/README.md` | All | DONE (reference only) |
| Tiny UFO easter egg | backlog A11 | Atmosphere | NEXT (low) |
| Base building (B6), factions, vehicles, animals | backlog B6, `colony-design.md` | later | SHELVED |
| Recheck `player/vault.gd` probes under Jolt (hit order, normals) | this row | Animation | BLOCKED on World `gz-jolt` reaching main |
| Bug lists | `bug-hunt.md` | all, Atmosphere hunts | NOW |

## 2. Document map
- **Master list and rules:** `backlog.md`, `threads.md` (who owns what), `../CLAUDE.md` (rules, budget, security).
- **Vision/design:** `vision-notes.md`, `colony-design.md`, `world-sim.md`, `world-layout.md`, `map-design.md`, `rts-men-of-war.md`, `zombie-brain.md`, `zombie-horde.md`, `design-military-contact.md`.
- **Engineering:** `ARCHITECTURE.md`, `performance-rules.md`, `optimization.md`, `atmosphere-perf.md`, `sim-to-godot.md`, `brain-*.md`.
- **Tools and live dev:** `map-editor.md`, `live-dev-plan.md`, `updates.md`, `debugger.md`, `runpod.md`, `reference-skills/`.
- **Assets:** `assets.md`, `asset-requests.md`, `missing-assets.md`, `animation-wishlist.md`, `animation-intake.md`, `mixamo-intake.md`, `animation-audit.md`, `drive-assets.md`, `audio-sources.md`, `vault-survey.md`.
- **Release:** `steam-page-plan.md`, `updates.md`, `bug-hunt.md`.
- **Pictures:** `shots/` (screenshots), `concepts/`.

## 3. Do-not-forget list (security and rules)
- No Synty, Polyart, Sonniss or raw Mixamo in the public patch/site (`tests/patch_check.gd`).
- Game never holds a GitHub token or Claude key; all through the Cloudflare Worker.
- Rule 1: placeholder + row in `asset-requests.md` / `missing-assets.md`.
- Sonnet only, tests green before push, performance rules.
- Only Ground Zero material; Drive: Ground Zero folder only.
