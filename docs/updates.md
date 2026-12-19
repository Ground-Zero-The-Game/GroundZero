# In-game updates (L1)

The game can fetch the newest code/data patch and restart itself back where you were. Owner: UI thread (game side), CI (patch build).

**Flow.** On every push to `main`, CI exports `patch-<ver>.pck` (preset "Patch" in `godot/export_presets.cfg`) plus `latest.json` `{"version","file","sha256"}`. `tests/patch_check.gd` proves the patch holds no Synty/Polyart/Sonniss art, audio or baked animation before anything is published. The game (`ui/updater.gd`) reads `latest.json` 3 s after start and every 5 min; a newer version shows a toast and an **Update** button in the pause and main menus. Pressing it: save (`user://save.json`), download, SHA-256 check, stage to `user://patch.pck`, relaunch. At start `ui/boot.gd` (project main scene) calls `Patch.boot()`, which mounts the patch over the base files, then loads `main.tscn`; `main.gd` sees the resume flag, loads the save, skips the menu.

**Safety.** The installed game is never replaced. Bad hash / failed download / failed save: toast, old game keeps running. A patch that is not newer than the base build is deleted at start. A patch whose start crashed (flag left behind) is deleted at the next start, with a toast.

**What a patch can change:** scripts, `.tres` data, shaders, `.tscn`, json. **Not** models, textures, audio, fonts, `polygon_anims.res`: those need the full itch build. `ui/patch.gd` and `ui/boot.gd` run before a patch is mounted: keep them tiny and stable.

**Setup needed once.** Set the base URL (`BASE_URL` in `ui/updater.gd`, or `GZ_UPDATE_URL`, or `[update] url` in `user://settings.cfg`) to an unlisted public path that serves `latest.json` and the `.pck` over HTTPS. CI uploads with HTTP PUT to `vars.PATCH_UPLOAD_URL` using secret `PATCH_UPLOAD_TOKEN` (skipped while unset): point these at whatever the hosting accepts (a Cloudflare Worker + R2 bucket, say). The game holds no keys.

**Save v1 holds:** player, inventory, time, weather, objectives, squad (position, health), living zombies (position, health, model). Not yet: AI state, bases, world changes.
