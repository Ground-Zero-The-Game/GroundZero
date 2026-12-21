# Editor glitches (Editor · Polish). One line each: what, fixed or open.
- Palette was one flat list of 900 names, first 40 thumbnails only: FIXED (category tabs, sub-folders, search across all, favourites, recent, lazy thumbnails of what is on screen; `editor/palette_panel.gd`, data `editor/catalog.json` from `tools/make_catalog.py`).
- Top bar wider than the window (spinners cut off): FIXED (wraps into rows; side panels start below it)
- Ask panel overlapped the right panel; right panel ran off-screen: FIXED (Ask panel sits between the panels, right panel scrolls)
- No F1 key sheet, no box select, no select-all, no focus-selected, no unsaved-changes prompt, no autosave: OPEN
- Load / Reload map discard unsaved edits without asking: OPEN
