# What the player can vault in the real city (Dec 19, P-vault)

Tool: `GZ_NOMENU=1 godot --headless --path godot -s res://tests/vault_survey.gd` stands 0.9 m in front of every barrier-like prop in the city and clutter (both faces), asks `player/vault.gd`, and prints a table per kind with the reasons it fails. Numbers are approximate: it stands at the bounding box face, so odd shapes (L-shaped fences, round cars) sometimes count as "nothing within reach" although a real player walking up would vault them.

After the fix (several look-ahead heights, top found on the face and just behind it): fences 171/217, railings 15/16, barriers 61/78, roadblocks 10/11, shop counters 5/6, cars 28/51, tables 11/18, tires 6/14, benches 5/14, barricades 24/130, crates 5/12.
Before the fix the probe looked only at knee height with one ray: chain-link fences, railings and cars above their wheels were invisible to it (fences 168/217 was already ok, railings were 0/16, cars 27/51, benches 2/14).

What genuinely cannot be vaulted (by design of the height classes): lower than 0.45 m (the normal step-up handles it; 47 of the barricade pieces are small), higher than 2.1 m (about 24 of 130 barricades, shipping containers, dumpsters, building walls), a landing that is not ground within 2.4 m (thick things, props pressed against a wall), no headroom above the top.

For World: every prop in these groups has a collider (checked), so no tagging is needed for them to be vaulted. Wanted from World, if the design wants it:
- a `vault_class` meta ("vault" / "climb" / "none") on props where the automatic height reading is wrong (very tall barricade pieces that should be climbable, decorative planters that must not be vaulted);
- keep barricade/fence colliders as one solid per segment (gaps work now, but a solid is cheaper and more reliable);
- the survey lists wrecks (`SM_Veh_*`) at 2.6-4.8 m: they are tall by design, fine.
