'use strict';
// All tunable numbers live here (data, not code), so the lab can sweep them.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.DATA={
 // needs rise 0..1 per game second; tier = Maslow level (lower tiers override higher when urgent)
 needs:{
  hunger:{rate:1/72000,tier:0},   // ~12h game time from fed to starving
  thirst:{rate:1/21600,tier:0},
  sleep:{rate:1/57600,tier:0},
  safety:{rate:0,tier:1},          // set by perception of threats, not time
  belonging:{rate:1/28800,tier:2},
  purpose:{rate:1/43200,tier:3}
 },
 starveDmg:0.0003,                   // hp/sec when hunger or thirst >= 1
 regen:0.0005,
 speed:1.4, runSpeed:3.6, reach:1.6, talkR:6, sightR:28, hearScale:1,
 items:{
  apple:{food:.3,w:.2}, ration:{food:.7,w:.5}, bottle:{drink:.5,w:.5}, bandage:{heal:.3,w:.1},
  knife:{weapon:12,w:.5}, rifle:{weapon:22,w:3}, jacket:{warmth:.3,w:.8}, coat:{warmth:.45,w:1.2}, shirt:{warmth:.1,w:.2}, wood:{fuel:true,w:1}, pistol:{weapon:25,w:1}, scrap:{w:.5}, berries:{food:.2,w:.1}
 },
 placeKinds:{ well:{offers:['drink']}, water:{offers:['drink']}, fire:{offers:['rest','social']},
  forage:{offers:['forage']}, house:{offers:['shelter','sleep','rest']}, grocery:{offers:['shelter','rest']}, pharmacy:{offers:['shelter','rest']}, gunshop:{offers:['shelter','rest']}, hardware:{offers:['shelter','rest']} },
 // body temperature: e.temp 0=freezing .5=comfy 1=overheating. ambient is 0..1 too (weather, day/night, rain).
 temp:{comfy:.5,band:.12,lag:1/1800,wetRate:1/600,dryRate:1/1800,wetChill:.15,shelterPull:.55,fireWarm:.3,fireR:5,shelterR:8,insMax:.8,dmg:.002,fireBurn:1800,rainChance:.25,rainLen:3600},
 barricade:{hp:3,max:9},   // hp one board-up adds to an opening; max per opening
 doctrine:{retreatHp:.35,boardUp:1,period:12,maxDist:140},   // the training bot's habits (tuner knobs)
 durations:{takedown:.4,open_container:4,barricade:5,forage:6,search:10,give:2,wear:3,take_off:2,light_fire:6,eat:3,drink:2,pick_up:1,drop:1,loot:4,rest:8,sleep:30,talk:5,trade:6,treat:6,attack:1},
 noise:{search:10,shot:60,door:12,fight:25,voice:8,footstep:3},
 loot:{scale:1,restockHours:48,restockFrac:.2},   // loot.scale multiplies building stock; restock = how often/how much buildings refill
 forage:{sites:12,regrowHours:12,yield:2},         // bushes/fields people can pick from; they regrow
 start:{food:2},                                   // max starting food items per person
 thinkEvery:3, commit:12, memCap:40, thinksPerTick:8,
 // starting mix from disaster research: mostly helpers, a few opportunists, very few predators
 mix:{helper:.8,opportunist:.17,predator:.03}
};
