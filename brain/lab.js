'use strict';
// Headless lab: node brain/lab.js [--seeds 1..5] [--days 1] [--people 30]. No graphics, no DOM.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.LAB={
 tick(w,dt){
  const D=BRAIN.DATA,W=BRAIN.WORLD,m=w.metrics;w.t+=dt;m.ticks++;
  w.noise=w.noise.filter(n=>(n.ttl-=dt)>0);
  const T=D.temp,day=(w.t/86400)%1;
  if(w.t>=w.rainUntil){w.rain=w.rng()<T.rainChance;w.rainUntil=w.t+T.rainLen*(.5+w.rng())}
  w.amb=Math.max(0,Math.min(1,.5+.2*Math.sin((day-.3)*Math.PI*2)-(w.rain?.06:0)));
  for(const p of w.places)if(p.kind==='fire'&&p.lit){p.fuel-=dt;if(p.fuel<=0)p.lit=false}
  let thinks=0;
  for(const e of w.ents){
   if(!e.alive)continue;
   for(const k in D.needs)if(D.needs[k].rate)e.needs[k]=Math.min(1,e.needs[k]+D.needs[k].rate*dt);
   if(e.needs.hunger>=1||e.needs.thirst>=1){e.hp-=D.starveDmg*dt;e.cause=e.needs.thirst>=1?'thirst':'hunger'}else e.hp=Math.min(1,e.hp+D.regen*dt);
   {const sh=W.sheltered(w,e),fire=W.fireNear(w,e);let ins=0;for(const k of e.worn)ins+=D.items[k].warmth;ins=Math.min(T.insMax,ins);
    let amb=sh?w.amb+(T.comfy-w.amb)*T.shelterPull:w.amb;
    const rained=w.rain&&!sh;e.wet=Math.max(0,Math.min(1,e.wet+(rained?T.wetRate:-(fire?T.dryRate*3:T.dryRate))*dt));
    // clothing insulates in both directions (so you take a jacket off when hot); wet clothes chill; fire warms
    let eq=T.comfy+(amb-T.comfy)*(1-ins)-e.wet*T.wetChill+(fire?T.fireWarm:0);
    e.temp+=(eq-e.temp)*T.lag*dt*4;e.needs.temp=Math.min(1,Math.abs(e.temp-T.comfy)*2);
    if(e.temp<.1||e.temp>.9){e.hp-=T.dmg*dt;e.cause=e.temp<.5?'cold':'heat'}}
   if(e.hp<=0){e.alive=false;e.act=null;e.move=null;m.deaths.push({id:e.id,t:Math.round(w.t),cause:e.cause||'violence',arch:e.arch});continue}
   // move
   if(e.move){const dx=e.move.x-e.x,dz=e.move.z-e.z,d=Math.hypot(dx,dz),sp=(e.move.run?D.runSpeed:D.speed)*dt;if(d<=sp){e.x=e.move.x;e.z=e.move.z;e.move=null}else{e.x+=dx/d*sp;e.z+=dz/d*sp}}
   BRAIN.ACT.step(w,e,dt);
   if(!e.act&&!e.move)m.idle+=dt;
   if(w.t>=e.thinkAt&&thinks<D.thinksPerTick&&(!e.act||w.t>=(e.goal?e.goal.until:0))){e.thinkAt=w.t+D.thinkEvery*(.8+.4*e.rng());thinks++;BRAIN.MIND.think(w,e)}
  }
 },
 run(seed,o={}){
  const w=BRAIN.WORLD.make(seed,o),dt=o.dt||1,end=(o.days||1)*86400;
  while(w.t<end)BRAIN.LAB.tick(w,dt);
  return BRAIN.LAB.report(w)},
 report(w){
  const m=w.metrics,alive=w.ents.filter(e=>e.alive),n=w.ents.length;
  const avg=k=>alive.length?alive.reduce((s,e)=>s+e.needs[k],0)/alive.length:0;
  let trust=0,c=0;for(const e of w.ents)for(const k in e.rel){trust+=e.rel[k].trust;c++}
  return{seed:w.seed,days:+(w.t/86400).toFixed(2),people:n,alive:alive.length,deaths:m.deaths.length,
   causes:m.deaths.reduce((o,d)=>(o[d.cause]=(o[d.cause]||0)+1,o),{}),acts:m.acts,fails:m.fails,first:m.first,
   groups:Object.keys(w.groups).length,avgTrust:+(c?trust/c:0).toFixed(3),idlePct:+(100*m.idle/Math.max(1,m.ticks*n)).toFixed(2),
   temp:+(alive.reduce((s,e)=>s+e.temp,0)/Math.max(1,alive.length)).toFixed(2),hunger:+avg('hunger').toFixed(2),thirst:+avg('thirst').toFixed(2),sleep:+avg('sleep').toFixed(2),thinks:m.thinks}}
};
if(typeof require!=='undefined'&&require.main===module){
 const fs=require('fs'),path=require('path');
 for(const f of['rng','data','world','perc','act','mind'])require('./'+f);
 const a=process.argv.slice(2),g=k=>{const i=a.indexOf(k);return i<0?null:a[i+1]};
 const[s0,s1]=(g('--seeds')||'1..3').split('..').map(Number),days=+(g('--days')||1),people=+(g('--people')||30);
 const reps=[];for(let s=s0;s<=(s1||s0);s++){const r=BRAIN.LAB.run(s,{days,people});reps.push(r);console.log(JSON.stringify(r))}
 const sum=(f)=>reps.reduce((x,r)=>x+f(r),0)/reps.length;
 console.log(`\nSEEDS ${reps.length} | avg alive ${sum(r=>r.alive/r.people*100).toFixed(0)}% | avg idle ${sum(r=>r.idlePct).toFixed(1)}% | groups ${sum(r=>r.groups).toFixed(1)} | trust ${sum(r=>r.avgTrust).toFixed(2)}`);
}
