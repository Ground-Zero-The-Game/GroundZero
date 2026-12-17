# Asset requests (the queue for the Asset Pipeline thread)

Any thread that needs a model adds a row here (or tells HQ, who adds it). The **Asset Pipeline** thread works down the list: prompt → image (FLUX schnell, our style) → 3D (Hunyuan3D-2 on Runpod) → cleanup → `assets/gen/<key>.glb` → status `done`.

**Check first:** if a Quaternius model already covers it (see `docs/assets.md`), use that and mark the row `have`.

Status: `new` · `prompted` · `generated` · `cleaned` · `done` · `have` (an existing pack covers it) · `skip`

| Art key | What it is (one object) | Real size (m, L×W×H) | Asked by | Status | Notes |
|---|---|---|---|---|---|
| veh.technical | Pickup truck with a mounted machine gun in the bed, rusty | 5.3×2.0×2.2 | HQ | new | |
| veh.humvee | Military Humvee, desert tan, no weapon | 4.6×2.2×1.9 | HQ | new | |
| def.sandbagwall | Straight run of stacked sandbags, 3 courses | 2.0×0.6×0.9 | Bases | new | |
| def.jersey | Concrete jersey barrier | 3.0×0.6×0.8 | Bases | new | |
| def.barricade | Wooden barricade of nailed planks | 2.0×0.4×1.2 | Bases | new | |
| gear.platecarrier | Plate carrier vest with pouches | 0.5×0.3×0.6 | Gear | new | static prop version |
| gear.backpack | Tactical backpack | 0.35×0.25×0.5 | Gear | new | |
| gun.huntingrifle | Bolt-action hunting rifle with scope | 1.1×0.07×0.2 | Weapons | new | check `assets/quaternius/guns` first |
| veh.policewreck | Burnt-out police car wreck | 4.9×1.9×1.4 | World | new | |
| item.radio | Handheld military radio | 0.08×0.05×0.25 | Gear | new | |
