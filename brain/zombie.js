'use strict';
// Zombies, per docs/zombie-brain.md steps 1-3 (no flanking): noise + last-known spot, genes with caps, light and night.
// Pure data + logic, no drawing. Numbers: data/zombie.json, data/sounds.json.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.ZED={
 clamp:(v,a,b)=>Math.max(a,Math.min(b,v)),
 gauss(r){let u=0,v=0;while(!u)u=r();while(!v)v=r();return Math.sqrt(-2*Math.log(u))*Math.cos(6.283185*v)},
 // genes: rolled around the mean, hard-capped. Rare mutants (brute, sprinter), capped alive.
 rollGenes(w,r){const C=BRAIN.ZCFG,g={},Z=BRAIN.ZED;for(const k in C.genes){const s=C.genes[k];g[k]=+Z.clamp(s.mean+s.sd*Z.gauss(r),s.min,s.max).toFixed(3)}
  g.mutant='';const M=C.mutant;if(r()<M.chance&&(w.zeds||[]).filter(z=>z.alive&&z.genes.mutant).length<M.max){const t=r.pick(Object.keys(M.types));g.mutant=t;for(const k in M.types[t])g[k]=Z.clamp(M.types[t][k],C.genes[k].min,C.genes[k].max)}
  return g},
 spawn(w,n){const W=BRAIN.WORLD,C=BRAIN.ZCFG,rng=w.rng.fork(777);w.zeds=w.zeds||[];
  const blds=w.places.filter(p=>p.rect);
  for(let i=0;i<n;i++){let p=W.spawnPt(w,rng,C.townShare);if(blds.length&&i<n*C.indoorShare){const b=rng.pick(blds);p={x:rng.range(b.rect.x0+1,b.rect.x1-1),z:rng.range(b.rect.z0+1,b.rect.z1-1)}}
   const g=BRAIN.ZED.rollGenes(w,rng);
   w.zeds.push({id:w.nextId++,zed:true,x:p.x,z:p.z,alive:true,genes:g,hp:C.hp*g.size,max:C.hp*g.size,state:'wander',last:null,age:0,look:0,wx:p.x,wz:p.z,sT:rng.range(0,C.senseEvery),atkAt:0,nid:0,rng:rng.fork(i)})}},
 // 0 = full daylight, 1 = deep night (noon at day fraction .5)
 darkness(w){const f=(w.t/86400)%1,sun=-Math.cos(6.283185*f);return BRAIN.ZED.clamp(.5-sun*.9,0,1)},
 // how far this zombie sees this target now: base * sight gene, shrunk by darkness (night gene softens it), boosted if the target stands in light
 sightRange(w,z,t){const C=BRAIN.ZCFG,d=BRAIN.ZED.darkness(w);let r=C.sight*z.genes.sight*(1-d*(1-Math.pow(C.nightSight,1/z.genes.night)));
  if(d>.3&&BRAIN.WORLD.fireNear(w,t))r*=C.litBoost;
  if(t.inCover)r*=BRAIN.STANCE.cover.sightMult;
  if(t.stance==='stealth'){const S=BRAIN.STANCE.stealth;r*=S.sightMult;if(t.inCover)r*=S.coverSightMult}return r},
 tick(w,dt){
  const C=BRAIN.ZCFG,S=BRAIN.SOUNDS,W=BRAIN.WORLD;if(!w.zeds)return;
  for(const z of w.zeds){if(!z.alive)continue;
   // hearing: any new noise within loudness * hearing gene -> go to that spot
   for(const n of w.noise){if(n.id<=z.nid)continue;z.nid=n.id;if(n.src===z.id)continue;const d=Math.hypot(n.x-z.x,n.z-z.z);
    if(d<=n.r*z.genes.hearing&&z.state!=='chase'){z.last={x:n.x,z:n.z};z.state='search';z.age=0;z.look=0;z.heard=n.kind}}
   // sight, a few times a second
   z.sT-=dt;if(z.sT<=0){z.sT=C.senseEvery;let best=null,bd=1e9;z.inB=W.inBuilding(w,z.x,z.z);   // walls block sight: a zombie inside only sees people inside the same building or within a few metres
    const maxR=C.sight*z.genes.sight*C.litBoost;   // nobody is seen beyond this, so skip the expensive checks for far targets
    for(const e of w.ents){if(!e.alive)continue;const dx=e.x-z.x,dz=e.z-z.z;if(dx>maxR||dx<-maxR||dz>maxR||dz<-maxR)continue;const d=Math.hypot(dx,dz);if(d<bd&&d<=BRAIN.ZED.sightRange(w,z,e)){if(z.inB&&d>C.wallSight&&W.inBuilding(w,e.x,e.z)!==z.inB)continue;
      if(z.state!=='chase'&&d>C.closeSense){let da=Math.atan2(e.z-z.z,e.x-z.x)-(z.face||0);da=Math.abs(((da+Math.PI*3)%(Math.PI*2))-Math.PI);if(da>C.fovHalf)continue}bd=d;best=e}}
    if(best){z.target=best;z.state='chase';z.last={x:best.x,z:best.z};z.age=0}else if(z.state==='chase'){z.target=null;z.state='search';z.look=0}}
   let sp=0,tx=z.x,tz=z.z;
   if(z.state==='chase'){const t=z.target;if(!t||!t.alive){z.target=null;z.state='search';z.look=0}else{z.last={x:t.x,z:t.z};tx=t.x;tz=t.z;sp=C.chase*z.genes.speed;
     if(Math.hypot(t.x-z.x,t.z-z.z)<=C.reach*z.genes.size){sp=0;if(w.t>=z.atkAt){z.atkAt=w.t+C.biteRate;const dmg=C.bite*z.genes.strength*(t.inCover?BRAIN.STANCE.cover.damageMult:1);t.hp-=dmg;t.lastHitBy='zed';t.emo&&(t.emo.fear=Math.min(1,t.emo.fear+.4));t.needs&&(t.needs.safety=1);W.noise(w,z.x,z.z,'melee',z);W.ev(w,'bite',z,t,{dmg:+dmg.toFixed(2)})}}}}
   else if(z.state==='search'&&z.last){const d=Math.hypot(z.last.x-z.x,z.last.z-z.z);if(d>1.2){tx=z.last.x;tz=z.last.z;sp=C.walk*1.4*z.genes.speed;z.age+=dt;if(z.age>C.giveUp){z.state='wander';z.last=null}}else{z.look+=dt;if(z.look>C.lookTime){z.state='wander';z.last=null}}}
   else{ // wander: shuffle around a nearby point
    if(Math.hypot(z.wx-z.x,z.wz-z.z)<1||z.rng()<dt*.05){z.wx=z.x+(z.rng()-.5)*2*C.wanderRadius;z.wz=z.z+(z.rng()-.5)*2*C.wanderRadius;if(W.inLake(w,z.wx,z.wz)){z.wx=z.x;z.wz=z.z}}
    tx=z.wx;tz=z.wz;sp=C.walk*.4*z.genes.speed}
   if(sp>0){const dx=tx-z.x,dz=tz-z.z,d=Math.hypot(dx,dz)||1,s=Math.min(d,sp*dt),nx=z.x+dx/d*s,nz=z.z+dz/d*s;
    // barricaded buildings: a zombie outside cannot walk in; it stands at the wall and bashes the nearest boarded opening
    let blocked=null;if(w.barrBld)for(const p of w.barrBld){if(!W.openings(p).every(o=>(p.barr[o.i]||0)>0))continue;const r=p.rect,inN=nx>=r.x0&&nx<=r.x1&&nz>=r.z0&&nz<=r.z1,inO=z.x>=r.x0&&z.x<=r.x1&&z.z>=r.z0&&z.z<=r.z1;if(inN&&!inO){blocked=p;break}}
    if(blocked){const op=W.openings(blocked);let bi=-1,bd=1e9;op.forEach((o,i)=>{if((blocked.barr[i]||0)>0){const dd=Math.hypot(o.x-z.x,o.z-z.z);if(dd<bd){bd=dd;bi=i}}});
     if(bi>=0){if(bd>1.8){const o=op[bi],ox=o.x-z.x,oz=o.z-z.z,od=Math.hypot(ox,oz)||1,os=Math.min(od,sp*dt);z.x+=ox/od*os;z.z+=oz/od*os}else{blocked.barr[bi]-=C.bash*z.genes.strength*dt;if(w.fx)w.fx.push({x1:z.x,z1:z.z,x2:z.x,z2:z.z,t:w.t,bash:1});
       if(blocked.barr[bi]<=0){blocked.barr[bi]=0;W.ev(w,'barricade_broken',z,null,{place:blocked.kind,opening:bi});W.noise(w,z.x,z.z,'door',z);w.barrBld.splice(w.barrBld.indexOf(blocked),1)}}}
     else{z.x=nx;z.z=nz;if(d>.01)z.face=Math.atan2(dz,dx)}}
    else{z.x=nx;z.z=nz;if(d>.01)z.face=Math.atan2(dz,dx)}}
  }
  for(const e of w.ents)if(!e.alive&&e.lastHitBy==='zed'&&!e.zlogged){e.zlogged=1}
 }
};
