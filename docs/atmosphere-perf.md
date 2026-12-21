# Atmosphere: what costs frame time, and how to check it (F3)

Press **F3** in game for the overlay (FPS, frame ms, render cpu/gpu ms, draw calls, triangles). Pause menu > Settings: Graphics Low / Medium / High. Test the same spot at golden hour, at night (`[` `]` keys or the time slider) and in a storm (`'` key), at each preset, and write the numbers here.

| Effect | Low | Medium | High | Cost note |
|---|---|---|---|---|
| Street lamp glow (one MultiMesh) | on | on | on | 1 draw call, tiny |
| Real lamp lights (nearest, no shadows) | 2 | 3 | 6 | per-light shading cost |
| SSAO, SSIL (volumetric fog now off everywhere) | off | SSAO only | both | the heaviest post effects |
| God rays (screen pass) | off | 8 taps | 14 taps | one fullscreen pass, 2 reads per tap |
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

## Distance fog (A10 redo, Dec 19)
Fog is now cheap depth fog: opaque from `fog_end` on, camera far clip = fog end x 1.15, volumetric fog is off in every preset (Settings > Graphics > Fog: Volumetric is an opt-in). Fog end at the player camera: Low 130 m, Medium 230 m, High 400 m (`fog_end_by_quality` in `atmosphere.tres`), times the *Fog distance* slider (50-150%), shorter in fog/rain, plus 8 m per metre of camera height above 4 m so the RTS camera is not fogged out. The shared value is `main.get_meta("fog_end")` (metres) for World's visibility ranges and LOD.
Measured in the software renderer (same street view, golden hour, Medium; draw calls / triangles in the frame): fog end 1670 m (no effective cull): 2200 calls / 3.65 M; 225 m: 2325 / 3.64 M looking along the street; looking toward the sun over open ground: 1759 calls / 2.54 M at 225 m (about 24% fewer calls, 30% fewer triangles than unculled). Real GPU frame times still to be filled in with F3.

## A12 street fog (Dec 20)
Height fog layer (Godot environment height fog, no volumetrics): full density to `fog_dense_m` 1.8 m, gone by `fog_top_m` 3 m, eye-level visibility `fog_visibility_m` per preset [60, 68, 70] m, clear out to `fog_clear_m` 30 m (user, Dec 20) then building to a wall (shorter in rain/fog/storm). Depth-fog backstop (cull/far plane) = visibility x `fog_backstop_mult` 1.0. The layer breathes slowly (`fog_drift`, Calm slider scales it). Camera above 4 m fades the layer out (gone at 12 m), so RTS stays clear. All data in `atmosphere.tres`, F4 reloads.
Same spot (start camp, 14:00, clear, software renderer, Medium): street fog off (old distance fog, end 180 m) 1361 draw calls / 7.01 M prims; street fog on (end about 86 m) 1058 draw calls / 5.04 M prims: -22 % calls, -28 % triangles.
Hooks for other threads: `main.get_meta("fog_end")` (metres, backstop: nothing beyond is visible, use for cull/shadow/streaming/tier cutoffs) and `main.get_meta("fog_visibility")` (eye-level visibility, use for zombie render/detection range). Both are set at start; read `get_node("Atmosphere").fog_end_eff` / `.fog_vis_eff` for live values.
Debug keys (Atmosphere): `[` `]` scrub time, `\` golden hour, `'` weather, **F5** street fog off/light/full (F6-F11 belong to the editor/UI, F4 reloads data).

## Biome look hook (for World's biome profiles)
`atmosphere/biome_look.gd` (class BiomeLook, a Resource) holds one biome's atmosphere data: default hour, weather weights, colour grade (sat/contrast/exposure multipliers), fog tint, fog visibility per preset, fog clear radius, offered moods. `atmosphere/biomes/temperate.tres` is the launch map's profile (temperate coastal woodland, golden hour start, 30 m clear then thick by 60-70 m). World: `get_node("Atmosphere").set_biome(load("res://atmosphere/biomes/<name>.tres"))` when a map loads; `set_biome(null)` restores atmosphere.tres. New biome = new .tres. The moods list is data only for now (menu filtering not wired).

## Fire blast (napalm / explosion look)
`atmosphere/blast.gd`, data in `atmosphere.tres` `blasts` (kinds `napalm`, `explosion`: radius, light range/energy/colour, flash decay, burn glow and time, burning patches). One OmniLight (no shadows) lights the street orange, a one-shot fireball and smoke plume, up to 6 burning patches; 2 pooled slots built on first use, nothing runs while idle. Trigger: `get_node("Atmosphere").blast(world_pos, "napalm")` (debug key `;` fires one 18 m ahead). Listen to `get_node("Atmosphere").blaster.blasted(pos, radius, kind)` to scatter/burn the crowd and cars. Needs from others: Weapons call `blast()` when a napalm round/grenade lands (and pass the kind), Zombies/RTS connect `blasted` to knock back and ignite units inside `radius`, World may swap in burning vehicle models at `pos` (this only draws light, fire and smoke).
