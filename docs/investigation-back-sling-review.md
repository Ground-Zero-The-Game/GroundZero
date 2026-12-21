# Investigation: why the melee-on-back looked bad and nobody flagged it (Dec 21)

User saw docs/shots/back_sling_all.png and melee_back_sling_after.png: "looks horrendous, why would that be deemed okay?"

## What happened (from git history and thread reports)
- 17:48 Weapons: melee audit, per-weapon holster data (diagonal across the back).
- 18:19 Rifle on back + pistol on thigh (holster_show). 18:35 draw/holster clips.
- 23:43 Animation: "placement solver" (handle near shoulder, diagonal, tip at hip, scaled to fit) for every melee + rifle.
- 23:46 Weapons: melee slung diagonally (crowbar no longer past the hip).
- 23:52 Animation: one shared sling system, smoke checks "stays put" and draw/stow clips.
Five passes by two threads in six hours, each touching placement numbers, each reported as done.

## Why it was not flagged
1. **The rule told them not to look.** CLAUDE.md Rule 1 ("No art passes... no screenshot-tweak loops. One screenshot to prove it works is enough") was written on Dec 17 to save budget. Threads read it as "do not judge how it looks". The sling is exactly a thing that must be judged by eye.
2. **The checks measure numbers, not looks.** Smoke asserts the weapon transform is unchanged and the clips play. Nothing asserts "inside the body silhouette", "no clipping through arm/leg", "tip not above the head".
3. **Review by the author only.** Animation made the sheet and judged it themselves; nobody else opened it.
4. **HQ did not look either.** I relayed "sling is on main" to the user at 23:52 from the thread's text report. I opened the screenshots only after the user complained. That is my miss.
5. **Overlap of two owners.** Weapons (holster data) and Animation (attach/solver) both changed placement, so each assumed the other had judged the look.

## What my reading of the screenshots shows (so it is on record)
- Weapons float like loose sticks: no strap, sheath or loop, shaft does not touch the body.
- Bat (sheet 1, frame 2) sticks above the head; crowbar/spear tips stick out past the shoulder.
- Walking/aiming frames: crowbar hangs beside the hip/thigh and clips through arm and leg, not flat on the back.
- Rifle and melee cross in a messy X.

## Fix and process change
- Animation redoing the carry as a design pass with a reviewed contact sheet (back, side, 3/4, walk, run, aim, crouch) per weapon class; Weapons supplies length-aware holster data.
- **New rule (look review):** anything the user will see gets rendered from several angles, the author LOOKS at it and fixes obvious problems before saying done; the thread sends HQ the contact sheet, and HQ opens it before telling the user "done". Rule 1 stays about not spending effort on art polish, but it never excuses obviously broken placement, clipping or floating parts.
- Add measurable checks where possible (weapon mesh AABB inside a body-relative box; tip height limits; no overlap with arm bones).
- QA gate (docs/design-qa-gate.md) stays for measurable things; looks go through the contact-sheet review above.
