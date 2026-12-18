'use strict';
// Abstract world: plain data, no rendering. The real game gets wrapped by an adapter with the same
// functions (los, near, dist). The lab uses this flat stub.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.WORLD={
 make(seed,o={}){
  const rng=BRAIN.RNG.make(seed),D=BRAIN.DATA,size=o.size||200;
  const w={seed,rng,t:0,size,ents:[],items:[],places:[],noise:[],rain:false,rainUntil:0,amb:.5,nextId:1,log:[],groups:{},
   metrics:{acts:{},fails:{},deaths:[],first:{},idle:0,thinks:0,ticks:0}};
  for(let i=0;i<(o.places??16);i++){const k=rng.pick(['well','bed','bed','fire','house']);BRAIN.WORLD.place(w,k,rng.range(-size/2,size/2),rng.range(-size/2,size/2))}
  for(let i=0;i<(o.items??150);i++){const k=rng.pick(['apple','apple','ration','bottle','bottle','bandage','knife','scrap','pistol','jacket','coat','wood','wood','shirt']);BRAIN.WORLD.item(w,k,rng.range(-size/2,size/2),rng.range(-size/2,size/2))}
  for(let i=0;i<(o.people??30);i++)BRAIN.WORLD.person(w,rng.range(-size/2,size/2),rng.range(-size/2,size/2));
  return w},
 place(w,kind,x,z){const p={id:w.nextId++,kind,x,z,offers:BRAIN.DATA.placeKinds[kind].offers};if(kind==='fire'){p.lit=true;p.fuel=w.rng.range(1800,14400)}w.places.push(p);return p},
 item(w,kind,x,z,n=1,owner=null){const it={id:w.nextId++,kind,x,z,n,owner};w.items.push(it);return it},
 person(w,x,z){
  const r=w.rng.fork(w.nextId),D=BRAIN.DATA,u=r(),arch=u<D.mix.helper?'helper':u<D.mix.helper+D.mix.opportunist?'opportunist':'predator';
  const tr=arch==='helper'?{O:r(),C:r.range(.4,1),E:r(),A:r.range(.5,1),N:r.range(0,.7)}:arch==='opportunist'?{O:r(),C:r.range(0,.6),E:r(),A:r.range(.2,.6),N:r()}:{O:r(),C:r(),E:r(),A:r.range(0,.25),N:r()};
  const e={id:w.nextId++,x,z,hp:1,alive:true,arch,traits:tr,rng:r,
   needs:{hunger:r.range(0,.4),thirst:r.range(0,.4),sleep:r.range(0,.4),safety:0,belonging:r.range(0,.4),purpose:r.range(0,.3)},
   inv:{},worn:[],temp:.5,wet:0,mem:[],rel:{},grp:null,goal:null,act:null,move:null,thinkAt:r.range(0,D.thinkEvery),mood:0,stress:0,speed:D.speed};
  // each person starts with a little of their own: some food, maybe water, maybe a layer
  const add=(k,n)=>{e.inv[k]=(e.inv[k]||0)+n};if(r()<.8)add(r.pick(['apple','ration']),r.int(1,3));if(r()<.6)add('bottle',1);if(r()<.4)add(r.pick(['jacket','shirt','coat']),1);
  w.ents.push(e);return e},
 dist(a,b){return Math.hypot(a.x-b.x,a.z-b.z)},
 // line of sight: stub is open ground. Game adapter checks walls.
 los(w,a,b){return true},
 near(w,x,z,r,list){const out=[];for(const o of list){if(o.alive===false)continue;if(Math.hypot(o.x-x,o.z-z)<=r)out.push(o)}return out},
 noise(w,x,z,kind,src){w.noise.push({x,z,kind,src:src?src.id:0,r:BRAIN.DATA.noise[kind]||5,ttl:2})},
 sheltered(w,e){for(const p of w.places)if(p.kind==='house'&&Math.hypot(p.x-e.x,p.z-e.z)<=BRAIN.DATA.temp.shelterR)return p;return null},
 fireNear(w,e){for(const p of w.places)if(p.kind==='fire'&&p.lit&&Math.hypot(p.x-e.x,p.z-e.z)<=BRAIN.DATA.temp.fireR)return p;return null},
 metric(w,k,id){const f=w.metrics.first;if(f[k]===undefined)f[k]={t:Math.round(w.t),id}}
};
