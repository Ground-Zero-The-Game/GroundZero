# The Google Drive asset folder ("Assets")
User, Dec 20: every thread gets assets from the asset packs on this Drive first (rule in CLAUDE.md), and anything missing goes on `docs/missing-assets.md`.

**Folder (public link, readable by any session, no login):** https://drive.google.com/drive/folders/1zydEHQhQCDzkEmoozaxIq-8vR4HTw07i

**Download one pack:** `tools/drive_fetch.sh <id> synty/<name>.zip` then unzip into its own folder under `synty/` (private; the Synty licence forbids publishing). Large zips download in seconds. Never commit or publish them; only import the files the game uses (see `godot/ui/art/icons/import_icons.py` for the pattern).

**List the folder again** (new packs get added): `curl -sL <folder url>` and read the `_DRIVE_ivd` JSON in the page, or ask HQ.

Packs on the Drive (Dec 20, 40 zips). Ones already unpacked in `synty/` are the Apocalypse and Military interface packs, Apocalypse/Military/Town Godot packs, city/boss zombies, etc. Not yet unpacked, relevant for UI: **INTERFACE_Modern_Menus** (frames, bars, cursors, glow, keyboard/mouse/gamepad input icons), **INTERFACE_SciFi_*** (3 packs).

| File | Drive id |
|---|---|
| ANIMATION_Base_Locomotion_SourceFiles_v3 (2).zip | `1V-kXNLI-m8c5PCe6pRbdCoGcERR4Qa4i` |
| ANIMATION_Idles_SourceFiles_v3 (1).zip | `1Um87DjslUiqEmrdzKzACeHCIxUbJ77_4` |
| INTERFACE_Apocalypse_HUD_Source_Sprites_v3.zip | `15815EVe52Bis8jcqq468kKgrezxelqTW` |
| INTERFACE_Military_Combat_HUD_Source_Sprites_v2.zip | `133cgQ85QsXCldss4MF6dEc4-04LGtZnJ` |
| INTERFACE_Modern_Menus_SourceFiles_v1.zip | `1JAMO-jQ5_MqCgPIuSoONqomzAZ-bhITt` |
| INTERFACE_SciFi_Menus_SourceSprites_v1.zip | `1X9Ra_M5rOqhEqkQMnQuZl4MWIXD1RkLD` |
| INTERFACE_SciFi_Screens_SourceSprites_v1.zip | `1CCgbM5kEwGHhHnUMgFVhG48ArGm62UJJ` |
| INTERFACE_SciFi_Soldier_HUD_Source_Sprites_v2.zip | `1JwoQAJ2SuFnaj6HSh-bxFAQCgK70m97y` |
| POLYGON_Construction_SourceFiles_v5.zip | `1kLssBKBNHRpHEnoUoyTlV7tRIWHjHKcH` |
| POLYGON_CyberCity_SourceFiles_v4.zip | `1pA-13TmGi1ZPv3iCWnXuA6UFcjPSkj-x` |
| POLYGON_NatureBiomes_TropicalJungle_SourceFiles_v3.zip | `1qXa11US_omE5qdU5LKShgLmDxfnUVvqx` |
| POLYGON_Nature_SourceFiles_v3.zip | `1ckyNI1SXPTizd9hnvyKd1botJnm8v2KW` |
| POLYGON_Nightclubs_SourceFiles_v4.zip | `1LWu4ufdbippqKtNdi_aeqt0rhvIPzdOt` |
| POLYGON_Office_SourceFiles_v4.zip | `1U2TY0rClpJeWvWHx-hJfiL0U_-bgGJL_` |
| POLYGON_Palm_City_SourceFiles_v3.zip | `17S2pgVihNL6b2jgUKxS5hWrGkBUJNEsA` |
| POLYGON_Particle_FX_SourceFiles_v2 (1).zip | `1FloVw2dUDfcM1wCoN5zWCKyCnGq2X0iH` |
| POLYGON_Pirate_Godot_4_5_1_v1_0_1.zip | `1lUml7lLlnBFI9h3APjdI5C3_g3q3Tq2K` |
| POLYGON_Pirate_Isles_Map_SourceFiles_v1.zip | `15ZyF5xAy2euPdD8_Hmys9onNyKKV3zx8` |
| POLYGON_Pirate_Pack_SourceFiles_v5.zip | `1cf5xpBxuRMdY_sZIUMjReQtbdu7llbuJ` |
| POLYGON_Police_Station_SourceFiles_v4.zip | `1PYCdyBFJcvIIIzgmaPsGpwQsg0R95LBy` |
| POLYGON_Pride_Weapons_Godot_4_6_2_v1_0_0.zip | `1z5xpwJ65KCSUaxRGGsfMs5TECfGmXz0K` |
| POLYGON_Pride_Weapons_SourceFiles_v1.zip | `1Zbtf-i_DP_nH2aNmfCVoBzT1isd6LJ7p` |
| POLYGON_Prison_Map_SourceFiles_v1.zip | `1M6e6jcmiSpYd4ov4EXd8JOvHBAu8QiIH` |
| POLYGON_Pro_Racer_SourceFiles_v3.zip | `1eXmvaUcFRoi456HoSr0FhR9iiZlxv04k` |
| POLYGON_Prototype_SourceFiles_v4.zip | `1XPqFWdo1VqB3y6bRM2MWvJ9PIvnqyPLF` |
| POLYGON_Pumpkins_SourceFiles_v2.zip | `1zyiyZtNOlUaAjDLS5S8e0FYgYmRwlUPv` |
| POLYGON_QuadBike_SourceFiles_v2.zip | `1lyI8au0GfJGiRrASpCkK0Fm67J2Sek_w` |
| POLYGON_Samurai_Empire_SourceFiles_v1.zip | `1gqXwF4xkfV3fDXOM7u2DZSs2TcMnwFyf` |
| POLYGON_Samurai_SourceFiles_v2.zip | `1UOCI-R1KD8khqdpQg8wUB3nwzXFVvMwt` |
| POLYGON_Santa_Godot_4_6_2_v1_0_0.zip | `1PyKvCwsDw7o75z3g9Tgf7hvVE3Ew7FE0` |
| POLYGON_Santa_SourceFiles_v2.zip | `1Wn7tRH8DmJorGIaC0iFNV6C_eVYUDsMV` |
| POLYGON_SciFi_City_Godot_4_6_2_v1_0_2.zip | `1EraRM6pF_TlZL107iUDCk3G0WvYRUmsY` |
| POLYGON_SciFi_City_SourceFiles_v5.zip | `1178A_YB6gyqT0mfdMhfX8Bnt3Z5Z7a5g` |
| POLYGON_SciFi_Horror_SourceFiles_v2.zip | `1VQwoVZq9rB9YGxd1dxgdlqePlm7o-dPv` |
| POLYGON_SciFi_Outpost_Map_SourceFiles_v1.zip | `1edFmR-6xC2LQQGPgcYjI-hnJzUOZTBRD` |
| POLYGON_Sci_Fi_Frontier_SourceFiles_v1.zip | `15jjRoFQbwqgnQukdvWuP1CKBKrgE4Bxl` |
| POLYGON_Town_SourceFiles_v8.zip | `13wTKJV3bh15n__gz6NFwJf_3gpgjJPzl` |
| POLYGON_Valentines_SourceFiles_v1.zip | `1nVqanmbNmihMEO6HULx59V8A6sVdTRKL` |
| POLYGON_Viking_Realm_SourceFiles_v3.zip | `1ZBuyctYYQST0L9TJA6j7O6UMMvgtuP-T` |
| POLYGON_Vikings_Source_Files_v3.zip | `1QkDcCytjgcVHBFBu5FAbv_ZF0hqEINM_` |

## Sound folder (Ground Zero/Sound), Drive ids (HQ, Dec 20)
Sonniss GDC 2026 Game Audio Bundle (royalty-free for games; raw files stay private, never in the Patch or public site; see docs/audio-sources.md):
- 16khMGJF-gABaMnS-DT_CXpDqaCRllpuA  Sonniss.com-GDC2026-GameAudioBundle1of5.zip
- 1kx0JEpGax2ibBa92alRScvK1HgmKyeC8  ...Bundle2of5.zip
- 1uDTeEiTjs36mN-3nzBzXOqbOyiRSaAzH  ...Bundle3of5.zip
- 1qvrfqYLOHy0MRKSw3ksU2PVPdNKPB05I  ...Bundle4of5.zip
- 1PmDmAfRnGtHXzVGZEJoYpE22FJ9sOEw4  ...Bundle5of5.zip
Zips are large: unzip into a scratch dir, search file names (rain, thunder, dog, bark, city, ambience, gun, melee, zombie, footstep, door, impact), copy only the few files you use into the game folder, delete the rest.
