# Animation wishlist: clips we still need (living list)

For the user: this is the shopping list for Mixamo (free, FBX Binary, Without Skin, 30 fps, "In place" on for walking/running). Search the word in quotes. Put the files in one Google Drive folder ("Anyone with the link") and send the link. Never use Mocap Online. Name files with the gun word first if the clip is for a gun class (Pistol_Walk.fbx); a name with no gun word counts as unarmed. Rules for the rest are in docs/animation-intake.md.

**How this list works:** every thread adds a line here the moment it needs a clip it does not have (what, why, which project, priority). Animation checks it off when a clip arrives and is used. Priority: **P1** blocks something being built now, **P2** soon, **P3** nice to have. HQ keeps it tidy. Last updated Dec 19.

We already have the Pro Rifle Pack (idle, walk, run, sprint, start run, crouch walk, shoot, death, hit, grab/put back rifle, a few more: 59 clips total, see `godot/animation/intake_report.md`).

Animation also reads `docs/missing-assets.md` (the one shared list for every kind of asset): any row there of kind "animation" is copied or moved here so the user sees one clip list. As of Dec 20 that list has no animation rows.

## P1: squad building orders (I4) and roofs (I6)
- "kick door" / "door breach" / "open door" (kick, push, open slowly)
- "rifle sweep" / "room clear" / "rifle low ready walk" (walking with gun raised, checking corners, 90 degree turns)
- "stack" / "kneel aim" / "crouch lean left / right" (corner peeking, cover)
- "open drawer", "search", "rummage", "look through shelf", "pick up from floor" (kneel + stand, low/mid/high shelf)
- "hammering" / "nailing" / "repair" / "build"
- "carry box" / "carry heavy" idle and walk
- "climb ladder" up/down, "climb over window", "climb wall", "vault over", "jump over" (obstacles), "jump down"
- "prone" idle, "crawl" (belly crawl), "kneel" idle, "kneel aim", "crouch aim"
- "stealth kill" / "takedown" pair (attacker and victim), "knife stab", "choke"

## P1: guns (per class: rifle, pistol, shotgun, SMG, sniper/bolt, revolver)
idle (2 variants), crouch idle, walk, run, sprint, crouch walk, strafe left/right/back, aim idle, aim walk, fire, recoil, reload (+ crouched), draw, holster, turn left/right, hit reactions F/B/L/R, death (3), get up, jump. Only the rifle is complete.

## P2: melee
idle, walk, run, swing (3 variants), combo, heavy swing, block, takedown, kick, push, "bat", "axe", "knife", "machete".

## P2: zombies and bosses
shamble idle variants, "zombie walk" variants (limp, drag leg), "zombie run", "crawl", "lunge" / "attack" variants, "scream" / "roar", "bite", "eat" (feeding on corpse), "climb" wall / pile, "grab ledge", "fall", "stumble", "get up", "bang on door" / "pound", "look around", deaths (headshot, fall back, collapse), hit reactions, stagger; boss: "smash" / "slam", "charge", "throw", "roar big", "boss walk".

## P2: NPC and colony life (idle pool and ambient actions, A9)
ARRIVED (Synty Idles + Emotes, Dec 20, in the library and used by the idle pools / ambient table): eating, drinking, crying, praying, leaning on a wall, stretching, looking around, bored idles, tired idles, afraid / shy posture, cheering, clapping, waving, pointing, salute, nod, shake head, plead, "come here" beckon, shrug, dancing, slumped / wounded posture, angry shake fist.
STILL NEEDED: "sitting" idle (chair, ground, bench), "sit down" / "stand up", "sleeping" / "lying down", "smoking", "talking" (2-3 variants), "arguing", "laughing", "warming hands" / "shivering", "hands up" / "surrender", "cowering" (a real one), "binoculars" / "scanning", "cooking" / "stir", "farming" / "digging" / "hoe", "chopping wood", "mining", "carrying" / "hauling", "trading" / "handshake", "injured walk" / "limping", "drag body", "treat wounded" / "bandage", "panic run".

## P2: survival mode (S1: lonely start, wary NPCs, hard recruiting)
Lone survivor (the player and early NPCs alone): "nervous look around" / "checking behind", "listening" (hand to ear, head turn), "hiding" crouch-peek idle, "exhausted" / "catching breath" (hands on knees), "shivering" / "cold", "sit down and rest", "eating from a can" and "drinking" while watching, "holding a weapon at the ready, scanning".
Wary or afraid NPCs (strangers who do not trust you yet): "arms crossed" idle, "hand on holstered gun" / "guarding", "backing away" (walk back, gun half raised), "hands up" / "surrender", "scared idle" / "cowering", "suspicious look" (head tilt, step back), "nervous fidget" (shifting weight, rubbing hands), "stand ground" with a weapon pointed low.
ARRIVED for the pair: nod (greet / thanks / small), shake head, wave away, plead, beckon, calm down. STILL NEEDED for the pair (two people, one persuades the other; each clip is one side): "talking persuasively" (open hands, leaning in) and "listening, thinking" (nod, hand on chin, hesitant), "beckon / come with me" and "follow nod", "refuse" (shaking head, waving away) and "accept" (nod, handshake), "handshake" (both sides), "give item" (hand over food or ammo) and "take item".
Each of these also feeds the NPC idle pools by name: use the words "wary", "scared", "tired", "relaxed", "bored" in the file name and the clip joins that state's pool automatically.

## P2: RTS squad barks (command gestures)
ARRIVED: point (forward / left / right), salute, wave, beckon, calm down, shrug, nod. STILL NEEDED: "hand signal" halt / move up / enemy spotted / follow me / hold / clear; "radio" talking.

## P3: player extras
"roll" / "dive", "slide", "land hard", "swim" / "tread water", "use item" (eat can, drink, medkit, bandage), "throw grenade", "flashlight", "build" / "place", "knock down" / "get up from knockdown", "push", "look back", "heavy breathing" idle.

## P3: vehicles
"enter car" / "exit car" (driver, passenger), "driving" idle, "steering", "passenger" idle, "gunner" turret, "ride truck bed", helicopter "sit in" and "board".

## Arrived but not wired (Animation keeps this current; see `godot/animation/intake_report.md`, column "used where now")
As of the Dec 19 intake: all 59 clips we have are played somewhere (player roles, hit/death tables, zombie reactions, squad actions). No uploaded clip is waiting unused.
Wired and waiting for clips (they fall back to code or a stand-in until a file with the right name arrives): aim / reload / recoil for every gun class (`Pistol_Aim.fbx`, `Shotgun_Reload.fbx`...), strafe clips per gun class, turn on the spot, jump, vault and climb (stand-in: the jump clip and a procedural arc). Mapped but the game cannot play them yet (needs a game feature): carry, wounded walk (stand-in: Sway_Drunk_Loop), flee, command gestures, and the sit/lean/drink/eat/talk/dance/cheer/cry/cold/wave ambient actions (they wait for colony needs).
After each intake: cross off what arrived and is used (delete the line), and move anything the report shows as UNUSED or "not played yet" up here.

## Requests from threads (append below)
- [P1] zombie crawl (prone, dragging on the arms, loop) + fall-to-prone, why: a zombie with a shot-off leg now holds the last frame of Death_F_01 and moves its arms by IK, Zombies, 2026-12-19
- [P1] zombie shamble walk and zombie run (stiff, dragging foot, arms out, loops), why: all zombies reuse the human Walk_F/Run_F with a procedural hunch, Zombies, 2026-12-19
- [P2] zombie one-arm attack (swipe with the left or right arm only), why: a zombie that lost an arm should attack one-handed, Zombies, 2026-12-19
- [P2] boss smash (two-handed overhead slam) and boss roar/taunt, why: Brute/Blobber boss tier needs its own attack, Zombies, 2026-12-19
- [P2] zombie idle variants (head twitch, swaying, scratching, looking around, 3-4 loops), why: idle zombies all play Sway_Drunk_Loop, Zombies, 2026-12-19
- [P2] zombie bite/feeding on a corpse (crouched loop), why: zombies that reach prey should feed, Zombies, 2026-12-19
- [P3] zombie climb over a pile / pull up a wall (Z9/Z17), and a stagger-and-fall backwards from a shotgun blast, why: horde piles and heavy hits, Zombies, 2026-12-19
- (threads add: `- [P?] clip, why, thread, date`)
- [DONE Dec 20] Melee swing (machete, bat, axe, knife): Synty sword-combat clips (Melee_Swing_Light A-C, Melee_Swing_Heavy A-C, Melee_Stab_Heavy/Fencing) now play on the body when you swing standing still in third person (player._melee_body); arms still follow the weapon swing. Weapons, 2026-12-19
- [DONE Dec 20 stab] knife stab = Melee_Stab_*; the stealth takedown from behind still needs its own clip. Weapons, 2026-12-19
- [DONE Dec 20] two-handed chop = Melee_Swing_Heavy_*. Weapons, 2026-12-19
- [P1] Reload, pistol (mag out, mag in, slide release), standing and crouched. Pistol, SMG and revolver all use the rifle reload clip today. Weapons, 2026-12-19
- [P2] Reload, pump shotgun, one shell at a time (shell load loop plus a pump). Weapons, 2026-12-19
- [P2] Bolt-action cycle (after each shot: lift, pull back, push, lock) and a bolt rifle reload (rounds into the open action). Weapons, 2026-12-19
- [P2] Revolver reload (open cylinder, eject, load six). Weapons, 2026-12-19
- [P3] Draw / holster per gun class (rifle sling raise, pistol from hip), played when switching guns. Today the gun just dips and rises. Weapons, 2026-12-19
- [P3] Throw grenade / molotov (underhand and overhand). Not built yet; needed when throwables arrive. Weapons, 2026-12-19
- [P1] rifle room-clear sweep (weapon up, slice the corner, step-and-aim loop) and stack-at-door (crouched wait with hand on the shoulder), why: I4 building clear uses a plain reach clip for "clear!", RTS, 2026-12-19
- [P1] open drawer/cabinet (crouch, pull, rummage, push shut) in low/mid/high versions, why: I4 loot walks to a container and plays loot_low/mid/high from Actions.play placeholders, RTS, 2026-12-19
- [P2] door kick open (rifle), why: clearing rooms should open doors with a kick, RTS, 2026-12-19
- [P2] hammer a plank onto a window frame (standing, two-handed swing loop), why: I4 barricade stages use the sword swing placeholder, RTS, 2026-12-19
- [P2] zombie lunge / leap attack, zombie get up (from knockdown), zombie pounding a door, zombie death falls (2-3 variants), why: all zombies play human clips today (from docs/missing-assets.md), Zombies, 2026-12-20
- [P2] boss charge (run at the player), boss throw (hurl a prop), boss walk (heavy), why: bosses reuse scaled zombie clips (from docs/missing-assets.md), Zombies, 2026-12-20
- [P3] baked zombie walk cycle for the far crowd (a vertex-animation texture), why: the crowd is one static pose with shader sway; this is a bake of a walk clip, not a new clip, Zombies, 2026-12-20

- [DONE Dec 20] Recruit gestures: `Player.gesture(key)` and `Survivor.gesture(key)` play beckon / nod / wave / refuse / plead / point / salute / shrug / calm (Synty emote clips, picked by `Ambient.gesture_clip`). Talking to a survivor: player beckons, survivor nods (or refuses while cooling off); a gift gets a nod. Squad command gestures (point/salute) can call the same function.

## RTS move-line ghost poses (HQ, Dec 21): what exists / what is missing
EXISTS: standing aim (Rifle_Aiming_Idle, Rifle_Idle_Aiming, Pistol_Aim), crouch idle (rifle: Rifle_Idle_Crouching; pistol: Pistol_Kneeling_Idle; unarmed: Idle_Crouching, Farm_Kneeling_Idle), crouch aim (rifle only: Rifle_Idle_Crouching_Aiming, role aim_crouch), crouch walk 8-way (rifle).
MISSING (needed by the ghosts): corner peek / lean left and right with the weapon up (rifle, pistol), prone idle, prone aim, belly crawl (human), pistol crouch aim, unarmed crouch aim. Until they arrive the ghost can use: crouch aim (rifle) for "behind low cover", Rifle_Aiming_Idle for "standing aim", and a standing aim with the ghost turned/offset sideways for a peek.
- [P1] Cover peek: lean/peek around a corner, rifle up, left and right (a short loop or a single held pose is enough), why: RTS move-order ghosts and units behind full cover/corners use an offset standing aim as a stand-in, RTS, 2026-12-21
- [P2] Prone: prone idle + rifle aim prone (and the transition), why: ghost and unit pose behind very low cover and in tall grass, RTS, 2026-12-21

DONE Dec 22 (procedural, no clips in the packs): corner peek / lean left and right = spine roll + camera/gun slide, hold [ and ]; `arms.lean` (radians, + left) is public so RTS ghosts can pose peeking units. STILL MISSING: prone idle/aim/crawl (human), authored peek clips (the procedural lean is a placeholder), pistol/unarmed crouch aim clips (the class crouch idle plus the arm IK aim is used).

BOARD-UP (Dec 22): `Actions.play(actor, "board_up")` (standing, 4 s) and "board_up_low" (kneeling) exist as stand-ins (axe light blows / dig pack); a real hammering-a-plank clip is still wanted (user is hunting one in the Drive).

DONE Dec 22: PRONE is procedural (no human prone clips): key Y toggles lying down (ArmIK.prone 0..1 tips the hips flat, head lifts; low camera, crawl speed 0.45x crouch). `arms.prone` is public for RTS ghosts. Limits: the capsule stays 1.8 m tall (cannot go under low things), no belly-crawl leg motion, legs use the plain idle pose. Authored prone/crawl clips still wanted.

## Shotgun pump / bolt-action reload (HQ, Dec 30)
Searched: Drive Animations folder packs (11 zips) and the Synty/Mixamo clips on disk: no reload, pump, bolt, lever or chamber clip exists (not even `Rifle_Reload`/`Rifle_Recoil`; every gun reloads by code in `weapons/weapon.gd`). Stand-in: code motion per `reload_style` in the weapon .tres ("pump" shotgun: gun dips, forend hand loads each shell, then a pump stroke; "bolt": gun drops and pushes out so the stock clears head and shoulder, trigger hand lifts to the bolt, pulls back, pushes forward). PLACEHOLDER; sheets in docs/shots/review/reload_*_3angles.png.
Wanted (Mixamo-style, Pro_Rifle skeleton, hands kept, in place): `Shotgun_Reload_Shell` (one shell, loops), `Shotgun_Pump` (rack after the last shell), `Shotgun_Aiming_Idle`, `Rifle_Bolt_Action_Reload` (open, eject, load 5 from the top, close), `Rifle_Bolt_Cycle` (one bolt stroke between shots), `Rifle_Lever_Cycle` (lever rifle). Named so `ClipTable` picks them up for classes shotgun and bolt.
| reload, shotgun (per-shell insert + pump) | Weapons feel check Dec 30: the stand-in shows no reload motion; the left hand hangs at the hip while the right arm holds the gun out. Wanted: left hand brings a shell to the loading port, 3-4 s loop-able insert, then a pump. See docs/shots/reload_feel_shotgun_bolt.png (top row). | Weapons | open |
| reload / bolt cycle, bolt rifle | Same sheet (bottom row): the long rifle swings up across the shoulder and head during the reload. Wanted: rifle stays at the chest, right hand works the bolt, left hand swaps the magazine. | Weapons | open |
