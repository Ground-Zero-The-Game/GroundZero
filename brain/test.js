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
console.log(fails?'FAILED '+fails:'ALL OK');process.exit(fails?1:0);
