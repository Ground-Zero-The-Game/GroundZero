'use strict';
// What an NPC can perceive. No global state, no other minds' internals.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.PERC={
 sightR(w,e){const D=BRAIN.DATA,night=(w.t/86400%1)>.75||(w.t/86400%1)<.2;return D.sightR*(night?.5:1)},
 // returns {people,items,places,heard}; also writes sightings to memory
 sense(w,e){
  const W=BRAIN.WORLD,R=BRAIN.PERC.sightR(w,e),see=o=>W.los(w,e,o);
  const people=W.near(w,e.x,e.z,R,w.ents).filter(o=>o!==e&&see(o)).map(o=>({id:o.id,x:o.x,z:o.z,armed:BRAIN.PERC.armed(o),hungry:o.needs.hunger>.6,thirsty:o.needs.thirst>.6,hp:o.hp,ref:o}));
  const items=W.near(w,e.x,e.z,R,w.items).filter(see);
  const places=W.near(w,e.x,e.z,R,w.places);
  const heard=w.noise.filter(n=>n.src!==e.id&&Math.hypot(n.x-e.x,n.z-e.z)<=n.r*BRAIN.DATA.hearScale).map(n=>({kind:n.kind,x:n.x,z:n.z}));
  const zeds=(w.zeds||[]).filter(z=>z.alive&&Math.hypot(z.x-e.x,z.z-e.z)<=R*.8).map(z=>({id:z.id,x:z.x,z:z.z}));
  for(const it of items)BRAIN.PERC.remember(e,w,'item',{kind:it.kind,x:it.x,z:it.z,id:it.id});
  for(const p of places)BRAIN.PERC.remember(e,w,'place',{kind:p.kind,x:p.x,z:p.z,id:p.id,offers:p.offers,door:p.door,bld:!!p.rect});
  for(const h of heard)BRAIN.PERC.remember(e,w,'noise',h);
  return{people,items,places,heard,zeds}},
 armed(o){const WP=BRAIN.WEAPONS||{};for(const k in o.inv)if(o.inv[k]>0&&WP[k]&&WP[k].range>3)return true;return false},
 // memory: capped list; same (type,id) updates in place; old entries fade
 remember(e,w,type,d){
  const m=e.mem,cap=BRAIN.DATA.memCap;let r=d.id?m.find(x=>x.type===type&&x.id===d.id):null;
  if(r){Object.assign(r,d);r.t=w.t;return r}
  r=Object.assign({type,t:w.t},d);m.push(r);if(m.length>cap){let k=0;for(let i=1;i<m.length;i++)if(m[i].t<m[k].t)k=i;m.splice(k,1)}return r},
 recall(e,type,pred){return e.mem.filter(x=>x.type===type&&(!pred||pred(x)))}
};
