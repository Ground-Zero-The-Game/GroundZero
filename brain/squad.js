'use strict';
// The player's squad: ordinary people (same bodies, same ACT tools as NPCs) whose decisions come from player orders instead of the mind.
// Orders: move, attackmove, attack, hold, stop. Formation spread on group moves. Pure logic, no drawing.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.SQUAD={
 spawn(w,n=4,at){const W=BRAIN.WORLD,A=at||{x:24,z:6};w.squad=[];
  for(let i=0;i<n;i++){const e=W.person(w,A.x+(i%2)*2.5,A.z+Math.floor(i/2)*2.5);e.ctrl='player';e.arch='squad';e.name='S'+(i+1);e.traits.A=.8;e.traits.R=.5;
   e.inv={rifle:1,ration:2,bottle:1,jacket:1};e.worn=[];e.needs.hunger=e.needs.thirst=e.needs.sleep=.1;e.order={type:'hold'};w.squad.push(e)}return w.squad},
 // formation offsets for n units around (x,z), facing along (fx,fz): 'line' (side by side), 'column' (single file), 'wedge' (V)
 spread(n,x,z,fx,fz,kind='line',gap=2.6){const l=Math.hypot(fx,fz)||1;fx/=l;fz/=l;const px=-fz,pz=fx,out=[];
  for(let i=0;i<n;i++){const c=i-(n-1)/2;let a=0,b=0;if(kind==='line'){a=c*gap}else if(kind==='column'){b=-i*gap*.8+(n-1)*gap*.4}else{a=c*gap;b=-Math.abs(c)*gap*.9}
   out.push({x:x+px*a+fx*b,z:z+pz*a+fz*b})}return out},
 // issue an order to units. o = {type, x, z, target, formation, run}
 order(w,units,o){const Q=BRAIN.SQUAD;units=units.filter(u=>u.alive);if(!units.length)return;
  if(o.type==='move'||o.type==='attackmove'){let cx=0,cz=0;for(const u of units){cx+=u.x;cz+=u.z}cx/=units.length;cz/=units.length;
   const sorted=units.slice().sort((a,b)=>(a.x-cx)*(-(o.z-cz))+(a.z-cz)*(o.x-cx)-((b.x-cx)*(-(o.z-cz))+(b.z-cz)*(o.x-cx)));   // keep left-to-right order so units don't cross
   const spots=Q.spread(units.length,o.x,o.z,o.x-cx,o.z-cz,o.formation||'line');
   sorted.forEach((u,i)=>{u.order={type:o.type,x:spots[i].x,z:spots[i].z,run:!!o.run};u.move=null;u.act=null})}
  else for(const u of units){u.order={type:o.type,x:o.x,z:o.z,target:o.target,run:!!o.run};if(o.type!=='attack'){u.move=null}u.act=null}},
 nearestEnemy(w,u,range){let b=null,bd=range;for(const z of(w.zeds||[])){if(!z.alive)continue;const d=BRAIN.WORLD.dist(u,z);if(d<=bd){bd=d;b=z}}return b},
 tick(w,dt){
  const A=BRAIN.ACT,W=BRAIN.WORLD,Q=BRAIN.SQUAD,D=BRAIN.DATA;if(!w.squad)return;
  for(const u of w.squad){if(!u.alive)continue;
   // looking after themselves: eat and drink when needed (the player commands tactics, not chewing)
   if(!u.act){if(u.needs.hunger>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].food);if(k)A.do(w,u,'eat',{kind:k})}
    else if(u.needs.thirst>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].drink);if(k)A.do(w,u,'drink',{kind:k})}}
   const o=u.order||{type:'hold'},range=A.weapon(u).range;
   const shoot=t=>{if(!u.act)A.do(w,u,'attack',{target:t.id})};
   if(o.type==='hold'||o.type==='stop'){const t=Q.nearestEnemy(w,u,range);if(t)shoot(t)}
   else if(o.type==='move'){if(!u.move&&!u.act&&W.dist(u,o)>.8)A.do(w,u,'go_to',{x:o.x,z:o.z,run:o.run});if(!u.move&&W.dist(u,o)<=.8)u.order={type:'hold'}}
   else if(o.type==='attackmove'){const t=Q.nearestEnemy(w,u,range);
    if(t){u.move=null;shoot(t)}else if(!u.move&&!u.act){if(W.dist(u,o)>.8)A.do(w,u,'go_to',{x:o.x,z:o.z,run:o.run});else u.order={type:'hold'}}}
   else if(o.type==='attack'){const t=(w.zeds||[]).find(z=>z.id===o.target)||w.ents.find(e=>e.id===o.target);
    if(!t||!t.alive){u.order={type:'hold'};u.move=null}
    else if(W.dist(u,t)<=range*.9){u.move=null;shoot(t)}
    else if(!u.act)A.do(w,u,'go_to',{x:t.x,z:t.z,run:o.run})}
   // a moving unit that is told to run makes noise
   if(u.move&&u.move.run&&w.rng()<dt*.5)W.noise(w,u.x,u.z,'run',u);
  }}
};
