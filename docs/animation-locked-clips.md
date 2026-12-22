# Locked weapon set: which clips each class plays (Animation, Dec 22)
Locked set (docs/locked-weapons.md): rifle, pistol, shotgun, bolt rifle (class "sniper"), crowbar, fire axe, machete, bat (class "melee").
Counts below are from `ClipTable.role_clips` on the baked library (`own` = the clip belongs to that class, otherwise it borrows the rifle's or the unarmed one).

| Role | rifle | shotgun / bolt rifle | pistol | melee (all four) |
|---|---|---|---|---|
| idle | 2 own | borrow rifle | 1 own | 3 own |
| walk / run / sprint | 3 / 2 / 1 own | borrow rifle | 1 / 1 own, sprint borrowed | 1 / 1 own, sprint borrowed |
| strafe L / R / back | 4 / 4 / 6 own | borrow rifle | 1 / 1 / 2 own | 1 / 1 / 2 own |
| aim | 2 own | borrow rifle | borrowed (rifle aim) + pistol aim clip | none (swing instead) |
| reload / recoil | Rifle_Reload, Rifle_Recoil | borrow rifle | Pistol_Reload, Pistol_Recoil | none |
| draw / holster | 1 / 1 own | borrow rifle | 1 / 1 own (underarm) | draw borrowed, holster own (over shoulder) |
| crouch idle / walk | 2 / 2 own | borrow rifle | 1 own / walk borrowed | borrowed from unarmed |
| jump / land / turn | 1 / 1 / 2 own | borrow rifle | 2 own / land, turn borrowed | 1 own / land borrowed / 2 own |
| hit / death | 1 / 8 own | borrow rifle | hit, death borrowed | 3 hit own / death borrowed |
| melee swings | - | - | - | 21 own (by weapon weight, see melee_contact in tuning.json) |

Gaps (all recorded in docs/missing-assets.md / animation-wishlist.md): no shotgun pump or bolt-action reload clip (they use the rifle's reload), no pistol sprint, no melee crouch/death of its own, no prone, no authored peek (procedural lean instead).
The set is considered locked: nothing here changes unless a new pack adds a clip for one of the gaps.

## Zombie hit / death variety (Zombies decides when to use them)
`Actions.play(zombie, key)`: zombie_hit_gut / _left / _right (Melee_Standing_React_Large_*), zombie_death_front / _back / _right / _head_front / _head_back (Rifle_Death_*), alongside the Synty Hit_* / Death_* clips and the pack's Zombie_Death / Zombie_Dying that zombie.gd already plays. zombie.gd keeps them in its slim library (KEEP_CLIPS).
