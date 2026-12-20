# Street-level fog that blocks sight and saves performance (user, Dec 20)

User, typed: "I want the fog to be like the fog that blocks it and helps with the rendering, and efficiency. Like maybe eye level so you can somewhat vaguely make zombies out in the fog. You'll see it throughout the streets, just a heavy fog, like 6 feet tall from the ground up."

## Look
- A height fog: dense from the ground to about 1.8 m, thinning quickly above (clear by ~3 m). Walking in the street the world dissolves into grey at a distance you choose (data: `fog_visibility_m`, default about 35-45 m at eye level, lower in storms), zombies show as dark silhouettes at 15-30 m and vanish near the end.
- Light: lamps and fires glow in it (bloom/scattering cheap), rain/murk colour from the atmosphere mood data. Day vs night tint.
- In first/third person the player is inside the layer; from the RTS top-down camera you are above it: RTS keeps only its thin ground mist (already done), the fog does not hide the map from above.
- Cheap: a shader height-fog (Godot environment height fog or a custom depth/height term in the sky/fog shader), NOT volumetric. Must pass the Low quality preset.

## Efficiency (the point)
Everything past the fog end is invisible, so it should cost nothing:
- Camera far plane and view-range culling follow `fog_visibility_m` (+ margin), per quality preset.
- Zombies beyond it: no render, lowest animation tier or none, no shadow; crowd tier numbers keep running (rule 11 far = numbers, not nodes).
- Shadows only inside the visible fog distance; lights culled beyond it; particles and ambient props not spawned beyond it.
- Streaming: world chunks/regions beyond the fog end are not loaded or are hidden (helps the stitched giant map).
- Smoke/perf checks: draw calls and frame time with fog on vs off at a fixed spot; assert far zombies beyond fog are not drawn.

## Gameplay
Fog is the visibility rule: sight/detection for zombies can use the same distance numbers (they notice you at fog range, not across the map), hordes can appear out of the fog. Data-driven, hot reloadable (`atmosphere.tres`, F4).

## Owners
- **Atmosphere**: fog look + shader + data + moods, rain/night variants, quality presets. First.
- **World**: view-range culling, shadow/light distance, chunk/region streaming tied to the fog distance.
- **Zombies**: render/animation tier cutoff at the fog end, spawn/despawn at the fog edge so hordes arrive from the fog.
- **RTS**: top-down view stays clear (thin mist only), fog of war unchanged.

## First slice
Atmosphere: height fog at 1.8 m with the visibility distance as data, tuned so a zombie is a vague silhouette at about 25 m; far plane/cull follow it; a perf measurement. Then World/Zombies hook their culling to the same number.

## Look requirements (user, Dec 20, typed)
"Make it look good." "That fog needs to look super dense, and it needs to really shine in the blue lights at night."
- **Super dense**: reads as a thick wall of grey at the end of the visibility distance, not a faint haze; soft layered falloff (no hard edge), slow drift/movement, ground-hugging swirls near the floor (cheap noise scroll), thicker in alleys/low spots.
- **Blue lights at night**: blue lamps and emergency lights (police/ambulance blue, street lamps with the blue option) scatter in the fog: visible glow halos and shafts around each lamp, brighter and larger the denser the fog, light colour tints the fog nearby. Do this cheaply (light-scattering billboards/sprites at lamps or per-light fog contribution, bloom tuned for it), not full volumetrics; lamps are few, so a billboard glow per lamp within the fog distance is fine.
- Capture-worthy: Atmosphere includes a "Foggy Blue Night" mood preset for screenshots and the trailer (steam-page-plan D10).
