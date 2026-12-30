# Editor glitches (Editor · Polish). One line each: what, fixed or open.
- Palette was one flat list of 900 names, first 40 thumbnails only: FIXED (category tabs, sub-folders, search across all, favourites, recent, lazy thumbnails of what is on screen; `editor/palette_panel.gd`, data `editor/catalog.json` from `tools/make_catalog.py`).
- Top bar wider than the window (spinners cut off): FIXED (wraps into rows; side panels start below it)
- Ask panel overlapped the right panel; right panel ran off-screen: FIXED (Ask panel sits between the panels, right panel scrolls)
- F1 sheet, select-all, focus, unsaved prompt, autosave: FIXED. Box select (drag on empty ground) and active-tool highlight: FIXED.
- Load / Reload map discard unsaved edits without asking: FIXED (second press confirms)
- Buttons without tooltips; Undo/Redo/Delete/Duplicate silent when there is nothing to do: FIXED (tooltips on the top bar, plain-word messages)
- Camera started and stopped abruptly; wheel zoomed straight ahead in fixed 2 m steps: FIXED (eases in and out; wheel zooms toward the cursor, bigger steps higher up, never through the ground)
- Undo / redo of a biome stroke left the "Show trees" preview stale: FIXED (preview rebuilds; smoke now covers undo and redo of biome strokes and template placement)
