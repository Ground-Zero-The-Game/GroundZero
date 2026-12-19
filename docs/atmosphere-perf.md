# Atmosphere: what costs frame time, and how to check it (F3)

Press **F3** in game for the overlay (FPS, frame ms, render cpu/gpu ms, draw calls, triangles). Pause menu > Settings: Graphics Low / Medium / High. Test the same spot at golden hour, at night (`[` `]` keys or the time slider) and in a storm (`'` key), at each preset, and write the numbers here.

| Effect | Low | Medium | High | Cost note |
|---|---|---|---|---|
| Street lamp glow (one MultiMesh) | on | on | on | 1 draw call, tiny |
| Real lamp lights (nearest, no shadows) | 2 | 4 | 8 | per-light shading cost |
| Volumetric fog, SSAO, SSIL | off (plain fog) | on | on | the heaviest post effects |
| God rays (screen pass) | off | 10 taps | 20 taps | one fullscreen pass, 2 reads per tap |
| Dust motes / ash / blown leaves | 0 | 120 / 70 / 23 | 260 / 150 / 50 | GPU particles |
| Fires: firelights / embers | 1 / no | 2 / yes | 4 / yes | fires hidden beyond 90 m |
| Rain drops | 350 | 900 | 1800 | GPU particles, only while raining |
| Fog (A10): height mist, sun-less haze, volumetric grid size | plain fog + mist | volumetric 40x48 cells | volumetric 64x64 cells | the volumetric grid is the cost: Settings > Graphics > Fog (Auto / Off / Simple / Volumetric) lets a weak PC switch it off |
| Vignette | off | on | on | one fullscreen quad |
| Sky sphere (sun, moon, stars) | on | on | on | only drawn away from golden hour |
| Lit windows | on | on | on | ~half the buildings, one small mesh each |

If a preset is below 60 FPS on a weak PC, trim in this order (all numbers are in `godot/atmosphere/atmosphere.tres`): `godray_by_quality`, `fx_by_quality`, `lights_by_quality`, `rain_by_quality`, `lit_windows_share`.

## Results (fill in on a real GPU)
| PC | Preset | Golden hour | Night + lamps | Storm |
|---|---|---|---|---|
| | Low | | | |
| | Medium | | | |
| | High | | | |

Not measured yet: the cloud sandbox only has a software renderer.

## Calm atmosphere (A10)
Settings > Graphics: *Calm atmosphere* slider (default 25%) scales how fast fog banks, dust, ash, blown leaves, smoke columns and star twinkle move; *Reduce motion* pins it to about 4%. Weather changes blend over 25 s (was 8 s) and the auto day cycle defaults to 20 real minutes per day (was 5).
