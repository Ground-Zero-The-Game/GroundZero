# UI art rule (user, Dec 20)
Every change that needs assets (icons, frames, fonts, sprites, sounds) takes them from the asset packs on the user's Google Drive, which are mirrored in `synty/` (private, licensed: read `synty/README.md`). Do not draw, generate or download substitutes when a pack has the asset.
- Look in the packs first (icons: `synty/interface-apocalypse-hud`, `synty/interface-military-combat-hud`). Import only what the game uses (`icons/import_icons.py`), never a whole pack.
- If a pack truly lacks something, say so to HQ so it can be pulled from the Drive; a code-drawn stand-in (like `icons/make_glyphs.py`) is a temporary placeholder and gets replaced when a pack asset is found.
- Licensed PNGs/fonts never go into the public update patch (the Patch preset excludes them; `tests/patch_check.gd` enforces it).
