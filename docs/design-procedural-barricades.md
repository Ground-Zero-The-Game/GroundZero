# Procedural drag-to-build barricades (user idea, Dec 20)

User, typed: "procedurally generated building. Like sandbags: I don't want three different sandbag styles. I want to drag my mouse and that's where you lay the sandbags. The animation and the sandbag model need to work with that, fluid, realistic and good, generated along the path we're marking."

## Goal
Draw a line (freehand or click-points, like the road tool and the RTS freehand line); the game generates the structure along it from ONE small piece, instead of fixed wall presets. First piece: **sandbags**. Then the same system for: fences, barbed wire, concrete barriers (Jersey), boards/planks over windows, trench lines, tank traps, plain wooden walls.

## How it works
1. **Path**: polyline from the drag, resampled every few cm. Corners get smoothed so bags curve.
2. **Courses (rows)**: bags laid end to end along the path, each course offset half a bag from the one below (running bond), 2-4 courses high (height set by a wheel or a number key), thicker at the base (pyramid profile option).
3. **Per-bag variation**: tiny random yaw/pos/scale/squash and 2-3 materials/tints so it never looks stamped. Seed from the path so it is stable on save/load.
4. **Ends and gaps**: an end cap (use `SM_Prop_Sandbag_Wall_End_01` or a stacked half-bag), optional gap for a door/walkway that auto-breaks the line.
5. **Terrain**: each bag drops to the ground by raycast; courses stack on whatever is below. Works on slopes and across a kerb.
6. **Performance**: one MultiMesh per structure (one draw call), merged collision (capsule/box segments along the path, not one body per bag), nav obstacle carved along the path; hard cap on bags per structure; far = just the merged mesh (rule 11).
7. **Gameplay**: cover value (low/high cover by courses), blocks movement, zombies can climb/break low ones, health per segment, repairable.

## Assets (rule 1)
Synty Military has `SM_Prop_Sandbag_01` (single bag), `SM_Prop_Sandbag_Wall_01..03` and `_End_01`. Use the single bag as the instance; if its shape looks too clean, build a squashed variant in code. Anything missing: row in `docs/missing-assets.md`.

## Two places it shows up
- **Map Editor (dev)**: a "Build line" tool next to the Road tool, shared path code; saved in the map file like roads.
- **In game (RTS / outposts)**: the player drags a line, builders walk the path and place bags one after another (build animation: pick up a bag, carry, lay it; faster with more builders). A ghost preview shows exactly where it will go and what it costs.

## Owners
- **Map Editor**: path tool + generator module `editor/line_build.gd` (pure data → instances), saved as `kind: "line_build"`; shared with RTS.
- **RTS**: in-game drag order, ghost preview, builder job, costs (sandbags/planks as colony resources), cover/health, outposts B6 link.
- **Animation**: builder clips (pick up / carry / place; Mixamo packs when in).
- **World**: collision and nav carve for line structures; zombies breaking/climbing.
- **Weapons/Atmosphere**: bullet hits on bags (dust puffs), minor.

## First slice (before anything else)
Sandbags only, editor tool first (drag line → 2-course bag wall with random variation, one MultiMesh, merged collision, nav carve, saved in the map, undo). Then the in-game drag + builder animation.

## Trenches (user reference: the trench lines in Defilade, Dec 20)
Same drag-a-line idea, but dug into the ground: draw a line and a trench appears along it.
- **Shape:** the ground is lowered along the path (a channel about 1.2-1.5 m deep, 1.5 m wide) with a sloped lip; sides are lined (sandbags, planks, or plain earth), a firing step on the front side, duckboards on the floor, corners and junctions (T, bends, zig-zag traverses) handled by the generator.
- **Gameplay:** a unit inside is low and covered (high cover from the front, hidden from far zombies/enemies), moves along it at normal speed, can climb out at marked points; zombies are slowed and fall in (or are blocked if they come head on); dugout and bunker pieces later.
- **Needs:** World's editable terrain node (Map Editor's terrain brush contract in `docs/map-editor.md`, `map_world.terrain_preview`) plus collision/nav carve along the trench. So trenches come AFTER the sandbag line tool and World's terrain node; until the terrain exists, a "raised parapet" fake (sandbag courses on both sides of the line, floor stays flat) can stand in.
- **Same generator module** (`editor/line_build.gd`): a profile per structure type (sandbag wall, fence, trench), so adding a type means adding a profile, not new tools.
- **Owners:** Map Editor (profile + tool), World (terrain carve, nav), RTS (dig job, cover rules, units in trenches), Animation (dig clip).

## Drawing feel (user, Dec 20: "like the way you draw them" in Defilade)
One continuous mouse drag, no clicking points: hold, drag the path, and the structure builds under the cursor live as you drag (not after); release to confirm, right-click/Esc to cancel. The path smooths as you draw (no jagged mouse wobble), you can keep dragging past a corner, and you can start a new line from the end of an old one to extend it. Same drawing feel for sandbags, fences and trenches. Click-points mode (like roads) stays as an option for precision in the editor.

## Status (Sandbags thread, Dec 20): first slice on main
- `godot/editor/line_build.gd`: generator. `LB.build(raw_pts, profile, seed, ground_callable)` returns pure data (bags, collision boxes, nav quads, cost, count); `LB.node(data)` makes one MultiMesh plus one StaticBody3D of box segments; `LB.Draw` is the one-drag state (smoothing, extend, cancel). Profiles in `LB.PROFILES` (sandbag now: 3 courses, 2-wide base, running bond, seeded per-bag variation, slope follow, cap 900 bags). Fence and trench = new profiles.
- `godot/editor/line_tool.gd`: the editor tool. Key 8 or "Line 8": hold left button and drag (live), release confirms, right-click or Esc cancels, Shift+press near an old line's end extends it (one undo step). Saved as `kind: "line_build"`, `extra {pts, profile, seed}`.
- RTS reuse: call `LB.build` + `LB.node` for the ghost, `LB.Draw` for the drag, `data.cost` for the price, `data.nav`/`boxes` for carve. Bag tint rides on instance colour.
- Update: profiles `jersey` (concrete barrier, 2 m pieces) and `wire` (wired barricade, 3.1 m) added; `courses` option (keys `[` `]` in the Line tool, stored in `extra.courses`); `\` cycles profile. Fixed: bags now tilt UP the slope (was down). Not done: trench (needs World terrain cut), corner pieces, door gaps, on-screen look check.

## Usage note for the RTS thread (generator API)
`const LB := preload("res://editor/line_build.gd")`. Drag: `var d := LB.Draw.new(); d.start(Vector2(x,z))`, then `d.move(Vector2)` on every mouse motion (returns true when a point was added), `d.finish(end_point)` on release (returns `[[x,z],...]`), `d.cancel()`. Ghost and final: `var data := LB.build(d.raw, "sandbag"|"jersey"|"wire", seed, ground_callable, courses, gaps)`; `LB.node(data)` gives one MultiMesh plus one StaticBody3D (set `collision_layer = 0` on the ghost's `Collision` child). `data.bags` are in build order (course 0 first), `LB.bag_xform(bag)` is each bag's transform (reveal them with `visible_instance_count` if you build your own MultiMesh), `data.cost` is the price, `data.count`/`length`/`truncated`, `data.boxes` merged collision, `data.nav` footprint quads to carve. Doors: pass `gaps: [[from_m, to_m]]` (arc length); `LB.arc_of(pts, point)` finds the arc length of a clicked point. Editor stores the same fields in `extra {pts, profile, seed, courses, gaps}`. Screenshots: `docs/shots/sandbag-line-*-dec20.png`; render with `tests/line_shots.gd` (xvfb, see editor_shots.gd header).
- Dec 20 update: Ctrl+click on a line in the Line tool cuts or closes a 1.4 m door gap. Looked at on screen: bags read right (about 0.64 m long, courses in running bond, 3 courses about 0.6 m high next to a van); not yet done: corner pieces and end caps, trench.
- Dec 21: **trench** profile. `editor/trench.gd` lowers the terrain cells (kind "terrain", `extra.heights`) under the line by 1.2 m (0.75 m half-width floor, 1 m smooth banks), one undo step together with the line; the line then stands sandbag lining (6 courses) on both sides on the carved floor and has two thin collision walls (the carved terrain is the floor). No terrain cell under the line = no carve, a lining-only parapet. Key `\` cycles to "trench". Extending a trench carves only the new stretch. Not done: corner pieces, end caps, firing step, duckboards, zombies falling in; not looked at on screen.
- Dec 22: trench now has a firing step (2-course sandbag row on one inner side), low end caps (2 courses across both ends) and duckboards (a flat ribbon on the floor; placeholder, row in `docs/missing-assets.md`). On-screen check done: `docs/shots/trench-top-dec22.png`, `trench-angle-dec22.png` (carved terrain mesh min -1.2 m confirmed, lining and floor sit in it). Corners are handled by the path smoothing (bags follow the curve), no separate corner piece.
- Dec 22: profiles `fence` (wood panel `SM_Prop_Fence_Wood_Straight_01`, 2.5 m; pieces that start at their origin use `"origin": "start"`) and `barbed` (`SM_Prop_Wire_01` coils, 3 m). `\` cycles all profiles. Stage-by-stage look sheets (drag at 1/3, 2/3, released): `docs/shots/line-stages-{fence,barbed,jersey,all}-dec22.png`, made by `tests/line_stages.gd`. Smoke now says "icon exists but is not imported: run godot --import" instead of a bare "no icon".
- Dec 22 (QA bounce on the trench): lining is now 8 courses, so it stands 0.4 m above the ground as a parapet. The trench is a revetted cut: from OUTSIDE it reads as a low sandbag parapet (the ground meets the wall), the depth shows from above and inside. New sheet `docs/shots/trench-sheet2-dec22.png` (low view along the floor, 10 m top-down, end cap, wall close-up, cross view, zig-zag); `tests/trench_shots.gd` makes the close-ups. Terrain mesh min -1.2 m confirmed by script. Wire barricade stages: `line-stages-wire-dec22.png`.
