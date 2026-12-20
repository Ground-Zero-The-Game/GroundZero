# Missing assets and animations (one list for every thread)
User, Dec 20: every change that needs assets looks in the asset packs on the Google Drive first (mirrored in `synty/`). Anything a thread needs that the packs do NOT have goes on this list, whether it is an asset, a sound, an icon, a font or an animation. Do not invent a substitute and move on silently: add the row here (placeholder allowed, marked as such), and tell HQ so it can be pulled from the Drive or requested.

How to add a row: one line, newest at the bottom. Status: `open` (nobody has looked) · `in-drive` (found on the Drive, to import) · `requested` (asked of the Asset Pipeline / Animation thread; see `docs/asset-requests.md` for models, `docs/animation-wishlist.md` for clips) · `done` (imported, say where) · `placeholder` (a stand-in is in the game).

| Kind | What | Needed by | Asked by | Status | Notes / where the stand-in is |
|---|---|---|---|---|---|
| icon | flashlight | inventory (item `flashlight`) | UI | placeholder | code-drawn glyph `godot/ui/art/icons/flashlight.png` (make_glyphs.py); replace from a Drive icon pack |
| icon | key | inventory (item `key`) | UI | placeholder | code-drawn glyph, same script |
| icon | nails | inventory, barricading | UI | placeholder | code-drawn glyph, same script |
| icon | tired status | needs HUD | UI | placeholder | code-drawn glyph `status_tired` |
| icon | suppressed status | HUD | UI | placeholder | code-drawn glyph `status_suppressed` |
| icon | crouch stance, stop command | HUD, RTS bar | UI | placeholder | code-drawn glyphs `stance_crouch`, `cmd_stop` |
| icon | bandage (distinct from medkit) | inventory | UI | placeholder | reuses the medkit icon |
| font | Oxanium (military HUD pack) | all UI | UI | open | pack ships it in `synty/interface-military-combat-hud/SourceFiles/Fonts`; not wired yet, UI uses Inter |
