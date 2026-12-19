'use strict';
// Headless checks for the zombie and squad slice. Run: node brain/test.js
for(const f of['rng','data','datafiles','world','talk','perc','act','mind','zombie','squad','scenarios','lab'])require('./'+f);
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
// 6. stealth: quieter, harder to see; takedown from behind is silent, from the front is a noisy struggle; bounding keeps half the squad still
{const w=BRAIN.WORLD.make(21,{people:0,zombies:0,squad:4,squadAt:{x:0,z:0},items:0,wells:0});w.zeds=[];const mk=(x,z,face)=>{const rng=w.rng.fork(w.nextId);BRAIN.ZED.spawn(w,1);const z0=w.zeds[w.zeds.length-1];z0.x=x;z0.z=z;z0.face=face;z0.state='wander';z0.wx=x;z0.wz=z;z0.genes.hearing=1;z0.rng=()=>1;z0.wx=x+Math.cos(face)*1e4;z0.wz=z+Math.sin(face)*1e4;return z0};
 const u=w.squad[3];w.t=.5*86400;const dummy={x:900,z:900,alive:true};const z0=mk(500,500,0);const norm=BRAIN.ZED.sightRange(w,z0,u);u.stance='stealth';const ste=BRAIN.ZED.sightRange(w,z0,u);ok(ste<norm*.4,`stealth sight ${ste.toFixed(1)} vs normal ${norm.toFixed(1)}`);
 w.zeds.length=0;w.squad.forEach(s=>{s.x=-500;s.z=-500});
 // from behind: zombie at (0,0) facing +x, knife unit at (-3,0)
 const a=mk(0,0,0),bystander=mk(8,0,0);u.x=-3;u.z=0;u.stance='stealth';u.order={type:'hold'};BRAIN.SQUAD.order(w,[u],{type:'takedown',target:a.id});
 for(let i=0;i<200&&a.alive;i++)BRAIN.LAB.tick(w,.1);ok(!a.alive&&(w.metrics.takedowns||0)===1,'knife takedown from behind kills in one strike');
 ok(bystander.state==='wander','a zombie 8 m away did not hear the quiet takedown (state '+bystander.state+')');
 // from the front: zombie facing the unit
 const f=mk(40,0,Math.PI);u.x=37.5;u.z=0;u.order={type:'hold'};u.move=null;u.act=null;BRAIN.SQUAD.order(w,[u],{type:'takedown',target:f.id});for(let i=0;i<120;i++)BRAIN.LAB.tick(w,.1);
 ok(f.alive===false||f.state==='chase','from the front it is a noisy struggle (zombie alerted or hurt: '+f.state+', hp '+f.hp.toFixed(2)+')');
 // bounding: 4 units stealth-move 90 m; at every tick at least 2 hold while bounding
 const w2=BRAIN.WORLD.make(22,{people:0,zombies:0,squad:4,squadAt:{x:20,z:5}});w2.zeds=[];w2.squad.forEach(s=>s.stance='stealth');BRAIN.SQUAD.order(w2,w2.squad,{type:'move',x:110,z:10,formation:'line'});
 let minHold=9,ticks=0,legs=w2.squad[0].bd?w2.squad[0].bd.pts.length:0;for(let i=0;i<9000;i++){BRAIN.LAB.tick(w2,.1);const oid=w2.squad[0].bd&&w2.squad[0].bd.oid;if(oid&&(w2.boundStage[oid]||0)<legs){ticks++;const still=w2.squad.filter(x=>!x.move).length;if(still<minHold)minHold=still}if(!w2.squad[0].bd&&w2.squad.every(x=>!x.move))break}
 const cen=w2.squad.reduce((s,x)=>s+x.x,0)/4;ok(legs>=4&&ticks>0,'cover route has '+legs+' legs');ok(minHold>=2,'during bounds at least half the squad holds still (min '+minHold+')');ok(cen>95,'squad arrived (x='+cen.toFixed(0)+')')}
// 7. scenarios build and the goals can be judged
for(const id of BRAIN.SCEN.list()){const w=BRAIN.SCEN.make(id,3);for(let i=0;i<300;i++)BRAIN.LAB.tick(w,.1);ok(w.scenario.state==='active'&&w.zeds.length>=40&&w.squad.length===4,'scenario '+id+' starts ('+w.zeds.length+' zombies) - '+BRAIN.SCEN.status(w))}
{const w=BRAIN.SCEN.make('siege',3);ok(w.sceneBld.barr.every(v=>v>0),'siege: house boarded');w.squad.forEach(u=>u.alive=false);BRAIN.LAB.tick(w,.1);ok(w.scenario.state==='lost','siege lost when squad dead')}
// 8. R6: BAR line move, cover by default, queue, silhouette ghosts
function runTo(w,ms=4000){for(let i=0;i<ms&&w.squad.some(u=>u.order.type==='move');i++)BRAIN.LAB.tick(w,.1)}
{const mkw=(n,seed)=>{const w=BRAIN.WORLD.make(seed,{people:0,zombies:0,squad:n,squadAt:{x:-100,z:-150},items:0,wells:0});w.zeds=[];return w};
 // line move with noSnap: 3 units evenly spaced, ends at press and release
 const w=mkw(3,31);BRAIN.SQUAD.order(w,w.squad,{type:'line',x0:-90,z0:-140,x1:-60,z1:-140,noSnap:true});runTo(w);
 const xs=w.squad.map(u=>u.x).sort((a,b)=>a-b);ok(Math.abs(xs[0]+90)<.8&&Math.abs(xs[1]+75)<.8&&Math.abs(xs[2]+60)<.8,'line move: 3 units evenly on the line, ends at press/release ('+xs.map(v=>v.toFixed(1))+')');
 const w2=mkw(2,32);BRAIN.SQUAD.order(w2,w2.squad,{type:'line',x0:-90,z0:-140,x1:-70,z1:-130,noSnap:true});runTo(w2);const p2=w2.squad.map(u=>[u.x,u.z]).sort((a,b)=>a[0]-b[0]);
 ok(Math.hypot(p2[0][0]+90,p2[0][1]+140)<.8&&Math.hypot(p2[1][0]+70,p2[1][1]+130)<.8,'line move: 2 units, one at press point, one at release point');
 // no crossing: unit order along the line matches order of spots
 const w3=mkw(3,33);w3.squad[0].x=-95;w3.squad[1].x=-100;w3.squad[2].x=-105;const before=w3.squad.slice().sort((a,b)=>a.x-b.x).map(u=>u.id);BRAIN.SQUAD.order(w3,w3.squad,{type:'line',x0:-90,z0:-140,x1:-60,z1:-140,noSnap:true});runTo(w3);
 ok(w3.squad.slice().sort((a,b)=>a.x-b.x).map(u=>u.id).join()===before.join(),'line move: units keep their order along the line (no crossing)');
 // plain move is still a move (formation), Shift queues a second move
 const w4=mkw(2,34);BRAIN.SQUAD.order(w4,w4.squad,{type:'move',x:-100,z:-120,noSnap:true});BRAIN.SQUAD.order(w4,w4.squad,{type:'move',x:-60,z:-120,queue:true,noSnap:true});
 let sawA=false;for(let i=0;i<6000&&w4.squad.some(u=>u.order.type!=='hold'||u.queue.length);i++){BRAIN.LAB.tick(w4,.1);if(w4.squad.every(u=>Math.abs(u.x+100)<4&&Math.abs(u.z+120)<4))sawA=true}
 ok(sawA&&w4.squad.every(u=>Math.abs(u.x+60)<6),'Shift queues: reached the first point, then the second (x='+w4.squad.map(u=>u.x.toFixed(0))+')');
 // cover by default: move next to a building wall snaps units to cover points and they take cover; noSnap leaves them in the open
 const b=BRAIN.MAP.bldgs.find(q=>q.kind==='house');
 const wc=mkw(3,35);wc.squad.forEach((u,i)=>{u.x=b.x-30;u.z=b.z-30+i});BRAIN.SQUAD.order(wc,wc.squad,{type:'move',x:b.x-b.w/2-3,z:b.z});runTo(wc);for(let i=0;i<20;i++)BRAIN.LAB.tick(wc,.1);
 const cov=BRAIN.WORLD.cover(wc),atCover=wc.squad.filter(u=>cov.some(c=>Math.hypot(c.x-u.x,c.z-u.z)<.9)).length;
 ok(atCover===3&&wc.squad.every(u=>u.inCover),'cover by default: move beside a wall ends with all 3 units on cover spots and in cover ('+atCover+'/3)');
 const wn=mkw(3,35);wn.squad.forEach((u,i)=>{u.x=b.x-30;u.z=b.z-30+i});BRAIN.SQUAD.order(wn,wn.squad,{type:'move',x:b.x-b.w/2-3,z:b.z,noSnap:true});runTo(wn);for(let i=0;i<20;i++)BRAIN.LAB.tick(wn,.1);
 ok(wn.squad.filter(u=>BRAIN.WORLD.cover(wn).some(c=>Math.hypot(c.x-u.x,c.z-u.z)<.9)).length<3,'Alt (noSnap): precise move, not all units snapped to cover');
 // cover helps: a zombie sees a unit in cover from less far; bite is weaker
 const wz=mkw(1,36);BRAIN.ZED.spawn(wz,1);const zz=wz.zeds[0],uu=wz.squad[0];wz.t=.5*86400;uu.inCover=false;const open=BRAIN.ZED.sightRange(wz,zz,uu);uu.inCover=true;const cv=BRAIN.ZED.sightRange(wz,zz,uu);ok(cv<open*.8,`in cover seen from ${cv.toFixed(1)} vs ${open.toFixed(1)} m`)}
// ghost preview is a person silhouette (data), not a circle/cylinder
{const g=BRAIN.GHOST;const sh=g.stand.find(p=>p.t==='ellipse'),hd=g.stand.find(p=>p.t==='circle'),fc=g.stand.find(p=>p.t==='wedge');
 ok(sh&&hd&&fc&&sh.rx>sh.ry*1.5,'ghost = shoulders ellipse (wider than deep) + head circle + facing wedge');ok(g.crouch&&g.crouch.length>=3&&g.crouch.find(p=>p.t==='ellipse').ry>sh.ry,'crouched ghost variant exists for cover spots')}
console.log(fails?'FAILED '+fails:'ALL OK');process.exit(fails?1:0);
