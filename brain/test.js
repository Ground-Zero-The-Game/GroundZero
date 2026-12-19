'use strict';
// Headless checks for the zombie and squad slice. Run: node brain/test.js
for(const f of['rng','data','datafiles','world','talk','perc','act','mind','zombie','squad','lab'])require('./'+f);
let fails=0;const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)fails++};
// 1. genes stay inside caps, mutants exist but are few
{const w=BRAIN.WORLD.make(1,{people:0,zombies:2000});const C=BRAIN.ZCFG;let bad=0,mut=0;for(const z of w.zeds){for(const k in C.genes)if(z.genes[k]<C.genes[k].min||z.genes[k]>C.genes[k].max)bad++;if(z.genes.mutant)mut++}
 ok(bad===0,'2000 zombie genes inside caps');ok(mut>0&&mut<=C.mutant.max,`mutants exist (${mut}) and are capped at ${C.mutant.max}`)}
// 2. noise: zombie at origin, shot 30 m away is heard, door 8 m heard, door 40 m not
const heard=(kind,d)=>{const w=BRAIN.WORLD.make(2,{people:0,zombies:0,items:0,places:0,wells:0});w.zeds=[];BRAIN.ZED.spawn(w,1);const z=w.zeds[0];z.x=0;z.z=0;z.genes.hearing=1;z.state='wander';BRAIN.WORLD.noise(w,d,0,kind,null);BRAIN.ZED.tick(w,.1);return z.state==='search'};
ok(heard('shot',30),'shot 30 m away is heard');ok(heard('door',8),'door slam 8 m away is heard');ok(!heard('door',40),'door slam 40 m away is NOT heard');ok(!heard('shot_suppressed',30),'suppressed shot 30 m away is NOT heard');
// 3. night shrinks sight; a lit target is seen further than an unlit one at night
{const w=BRAIN.WORLD.make(3,{people:1,zombies:1,items:0,places:0,wells:0});const z=w.zeds[0],p=w.ents[0];p.x=1000;
 w.t=.5*86400;const day=BRAIN.ZED.sightRange(w,z,p);w.t=0;const night=BRAIN.ZED.sightRange(w,z,p);const f=BRAIN.WORLD.place(w,'fire',p.x,p.z);const lit=BRAIN.ZED.sightRange(w,z,p);
 ok(night<day*.7,`night sight (${night.toFixed(1)}) well below day (${day.toFixed(1)})`);ok(lit>night*1.5,`lit target seen further at night (${lit.toFixed(1)} vs ${night.toFixed(1)})`)}
// 4. squad kills a zombie that approaches; same seed twice is identical
function scenario(seed){const w=BRAIN.WORLD.make(seed,{people:10,zombies:60,squad:4});w.t=.5*86400;BRAIN.SQUAD.order(w,w.squad,{type:'attackmove',x:60,z:10,formation:'wedge'});for(let i=0;i<6000;i++)BRAIN.LAB.tick(w,.1);
 return{zk:w.metrics.zedKills||0,squadAlive:w.squad.filter(u=>u.alive).length,zAlive:w.zeds.filter(z=>z.alive).length,ev:w.events.length}}
const a=scenario(5),b=scenario(5);ok(JSON.stringify(a)===JSON.stringify(b),'same seed -> identical run '+JSON.stringify(a));ok(a.zk>0,'squad killed zombies ('+a.zk+')');
// 5. O1-O4: clear a building with zombies inside, loot it, board it up; barricade holds zombies out until bashed
{const w=BRAIN.WORLD.make(11,{people:0,zombies:0,squad:4,squadAt:{x:0,z:0}});w.zeds=[];const b=w.places.find(p=>p.rect&&p.kind==='house'&&p.stock&&p.stock.length>1);
 BRAIN.SQUAD.spawn&&0;w.squad.forEach(u=>{u.x=b.door.x+(Math.random()*0);u.z=b.door.z+3});
 // put two zombies inside
 const rng=w.rng.fork(1);for(let i=0;i<2;i++)w.zeds.push({id:w.nextId++,zed:true,x:b.x+i,z:b.z,alive:true,genes:{speed:1,size:1,strength:1,sight:1,hearing:1,night:1,mutant:''},hp:1,max:1,state:'wander',last:null,age:0,look:0,wx:b.x,wz:b.z,sT:0,atkAt:0,nid:0,rng:rng.fork(i)});
 w.t=.5*86400;const wood0=w.squad.reduce((s,u)=>s+(u.inv.wood||0),0);w.squad.forEach(u=>u.inv.wood=3);const stock0=b.stock.length;
 BRAIN.SQUAD.order(w,w.squad,{type:'barricade',place:b.id});for(let i=0;i<6000&&w.squad.some(u=>u.order.type!=='hold');i++)BRAIN.LAB.tick(w,.1);
 ok(BRAIN.WORLD.zedInside(w,b).length===0&&b.cleared,'O1: building cleared of zombies inside (room by room)');ok(b.stock.length<stock0&&(w.metrics.sqLoot||0)>0,'O3: containers looted ('+(w.metrics.sqLoot||0)+' items)');
 ok((b.barr||[]).filter(v=>v>0).length>=3,'O4: openings boarded ('+JSON.stringify(b.barr)+')');
 // barricade holds: a zombie chasing someone inside is stopped at the wall, then bashes through
 const z=w.zeds[0];z.alive=true;z.hp=1;z.x=b.rect.x0-6;z.z=b.z;const inside=w.squad[0];inside.x=b.x;inside.z=b.z;inside.order={type:'hold'};w.squad.slice(1).forEach(u=>u.alive=false);z.state='chase';z.target=inside;
 let held=0;for(let i=0;i<300;i++){BRAIN.ZED.tick(w,.1);if(z.x<b.rect.x0)held++}ok(held>80,'zombie held outside the sealed building for >8 s before breaking in ('+held+'/300 ticks)');
 for(let i=0;i<4000;i++)BRAIN.ZED.tick(w,.1);ok(z.x>=b.rect.x0||!w.barrBld.includes(b),'zombie eventually bashes through')}
console.log(fails?'FAILED '+fails:'ALL OK');process.exit(fails?1:0);
