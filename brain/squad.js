'use strict';
// The player's squad: ordinary people (same bodies, same ACT tools as NPCs) whose decisions come from player orders instead of the mind.
// Orders: move, attackmove, attack, hold, stop. Formation spread on group moves. Pure logic, no drawing.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.SQUAD={
 spawn(w,n=4,at){const W=BRAIN.WORLD,A=at||{x:24,z:6};w.squad=[];w.squadHome={x:A.x,z:A.z};
  for(let i=0;i<n;i++){const e=W.person(w,A.x+(i%2)*2.5,A.z+Math.floor(i/2)*2.5);e.ctrl='player';e.arch='squad';e.name='S'+(i+1);e.traits.A=.8;e.traits.R=.5;
   e.inv={rifle:1,ration:2,bottle:1,jacket:1,wood:6};e.worn=[];e.needs.hunger=e.needs.thirst=e.needs.sleep=.1;e.order={type:'hold'};w.squad.push(e)}return w.squad},
 // formation offsets for n units around (x,z), facing along (fx,fz): 'line' (side by side), 'column' (single file), 'wedge' (V)
 spread(n,x,z,fx,fz,kind='line',gap=2.6){const l=Math.hypot(fx,fz)||1;fx/=l;fz/=l;const px=-fz,pz=fx,out=[];
  for(let i=0;i<n;i++){const c=i-(n-1)/2;let a=0,b=0;if(kind==='line'){a=c*gap}else if(kind==='column'){b=-i*gap*.8+(n-1)*gap*.4}else{a=c*gap;b=-Math.abs(c)*gap*.9}
   out.push({x:x+px*a+fx*b,z:z+pz*a+fz*b})}return out},
 // issue an order to units. o = {type, x, z, target, formation, run}
 // O1 clear, O2/O3 loot (clear + rummage every container), O4 barricade (clear + loot + board up every opening). o.place = building id.
 buildingOrder(w,units,o){const p=w.places.find(q=>q.id===o.place);if(!p||!p.rect)return;const W=BRAIN.WORLD,n=units.length,rooms=W.rooms(p),conts=W.containers(p),opens=W.openings(p);
  const cx=(p.rect.x0+p.rect.x1)/2,cz=(p.rect.z0+p.rect.z1)/2,stack=BRAIN.SQUAD.spread(n,p.door.x,p.door.z,p.door.x-cx,p.door.z-cz,'line',1.6);
  units.forEach((u,k)=>{const s=[{t:'go',x:stack[k].x,z:stack[k].z,r:1.6},{t:'stack'}];
   rooms.forEach((rm,ri)=>{s.push({t:'go',x:rm.x+(k-(n-1)/2)*1.1,z:rm.z+(ri%2?-1:1)*.8,r:1.5},{t:'wait',s:1.6,say:'Clear!'})});
   s.push({t:'verify'});
   if(o.type!=='clear')conts.forEach((c,ci)=>{if(ci%n===k)s.push({t:'go',x:c.x,z:c.z,r:1.6},{t:'open',place:p.id,c:c.i})});
   if(o.type==='barricade')opens.forEach((op,oi)=>{if(oi%n===k)s.push({t:'go',x:op.x,z:op.z,r:1.8},{t:'hammer',place:p.id,i:op.i})});
   s.push({t:'done'});u.order={type:o.type,place:p.id};u.plan=s;u.ps=0;u.stepStarted=false;u.stackT=0;u.move=null;u.act=null});
  w.ev&&BRAIN.WORLD.ev(w,'order',units[0],null,{order:o.type,place:p.kind})},
 order(w,units,o){const Q=BRAIN.SQUAD;units=units.filter(u=>u.alive);if(!units.length)return;
  if(o.type==='clear'||o.type==='loot'||o.type==='barricade'){Q.buildingOrder(w,units,o);return}
  if(o.type==='move'||o.type==='attackmove'){let cx=0,cz=0;for(const u of units){cx+=u.x;cz+=u.z}cx/=units.length;cz/=units.length;
   const sorted=units.slice().sort((a,b)=>(a.x-cx)*(-(o.z-cz))+(a.z-cz)*(o.x-cx)-((b.x-cx)*(-(o.z-cz))+(b.z-cz)*(o.x-cx)));   // keep left-to-right order so units don't cross
   const spots=Q.spread(units.length,o.x,o.z,o.x-cx,o.z-cz,o.formation||'line');
   sorted.forEach((u,i)=>{u.order={type:o.type,x:spots[i].x,z:spots[i].z,run:!!o.run};u.move=null;u.act=null})}
  else for(const u of units){u.order={type:o.type,x:o.x,z:o.z,target:o.target,run:!!o.run};if(o.type!=='attack'){u.move=null}u.act=null}},
 // one unit follows its plan (go, stack, wait, verify, open a container, hammer a board). Enemies in range interrupt it: they stop and shoot first.
 runPlan(w,u,dt,shoot,range){const A=BRAIN.ACT,W=BRAIN.WORLD,Q=BRAIN.SQUAD,st=u.plan&&u.plan[u.ps];if(!st){u.order={type:'hold'};return}
  const en=Q.nearestEnemy(w,u,range);if(en){u.move=null;shoot(en);return}
  const p=w.places.find(q=>q.id===u.order.place);
  if(st.t==='go'){if(W.dist(u,st)<=st.r){u.move=null;u.ps++;u.stepStarted=false}else if(!u.move&&!u.act)A.do(w,u,'go_to',{x:st.x,z:st.z})}
  else if(st.t==='stack'){u.stackT+=dt;const mates=w.squad.filter(m=>m.alive&&m.order&&m.order.place===u.order.place&&m.plan);if(mates.every(m=>m.ps>=u.ps||m.plan[m.ps].t==='stack')&&mates.every(m=>m.plan[m.ps].t==='stack'||m.ps>u.ps)||u.stackT>25){u.ps++;u.stackT=0}}
  else if(st.t==='wait'){st.left=(st.left===undefined?st.s:st.left)-dt;if(!st.said&&st.say){st.said=1;W.ev(w,'say',u,null,{id:'sq.clear',text:st.say,mood:'warm',voice:u.voice})}if(st.left<=0)u.ps++}
  else if(st.t==='verify'){const zs=W.zedInside(w,p);if(!zs.length)u.ps++;else{const z=zs[0];if(W.dist(u,z)<=range*.8){u.move=null;shoot(z)}else if(!u.move&&!u.act)A.do(w,u,'go_to',{x:z.x,z:z.z})}}
  else if(st.t==='open'||st.t==='hammer'){if(!u.stepStarted){const r=A.do(w,u,st.t==='open'?'open_container':'barricade',st.t==='open'?{place:st.place,c:st.c}:{place:st.place,i:st.i});u.stepStarted=true;if(!r.ok){u.ps++;u.stepStarted=false}}else if(!u.act){u.ps++;u.stepStarted=false}}
  else if(st.t==='done'){const mates=w.squad.filter(m=>m.alive&&m.order&&m.order.place===u.order.place&&m.plan);if(mates.every(m=>m.plan[m.ps].t==='done')){if(!W.zedInside(w,p).length){if(!p.cleared){p.cleared=true;w.metrics.cleared=(w.metrics.cleared||0)+1;W.ev(w,'building_cleared',u,null,{place:p.kind,order:u.order.type})}}
    u.order={type:'hold'};u.plan=null}}},
 // Training bot: a simple doctrine that issues the same orders a player would (so tuning it tunes real tactics). Knobs: BRAIN.DATA.doctrine.
 bot(w,dt){const Dc=BRAIN.DATA.doctrine,W=BRAIN.WORLD,Q=BRAIN.SQUAD;w.botT=(w.botT||0)-dt;if(w.botT>0)return;w.botT=Dc.period;
  const us=w.squad.filter(u=>u.alive);if(!us.length)return;if(us.some(u=>u.order&&u.plan))return;
  const hp=us.reduce((s,u)=>s+u.hp,0)/us.length,cx=us.reduce((s,u)=>s+u.x,0)/us.length,cz=us.reduce((s,u)=>s+u.z,0)/us.length;
  if(w.botRest){if(hp>Dc.retreatHp+.25)w.botRest=false;else return}
  if(hp<Dc.retreatHp){w.botRest=true;Q.order(w,us,{type:'move',x:w.squadHome.x,z:w.squadHome.z,formation:'wedge'});w.metrics.retreats=(w.metrics.retreats||0)+1;return}
  let best=null,bd=Dc.maxDist;for(const p of w.places)if(p.rect&&!p.cleared&&p.stock&&p.stock.length){const d=Math.hypot(p.x-cx,p.z-cz);if(d<bd){bd=d;best=p}}
  if(best){w.metrics.botOrders=(w.metrics.botOrders||0)+1;Q.order(w,us,{type:Dc.boardUp>=.5?'barricade':'loot',place:best.id})}},
 nearestEnemy(w,u,range){let b=null,bd=range;for(const z of(w.zeds||[])){if(!z.alive)continue;const d=BRAIN.WORLD.dist(u,z);if(d<=bd){bd=d;b=z}}return b},
 tick(w,dt){
  const A=BRAIN.ACT,W=BRAIN.WORLD,Q=BRAIN.SQUAD,D=BRAIN.DATA;if(!w.squad)return;
  for(const u of w.squad){if(!u.alive)continue;
   // looking after themselves: eat and drink when needed (the player commands tactics, not chewing)
   if(!u.act){if(u.needs.hunger>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].food);if(k)A.do(w,u,'eat',{kind:k})}
    else if(u.needs.thirst>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].drink);if(k)A.do(w,u,'drink',{kind:k})}}
   const o=u.order||{type:'hold'},range=A.weapon(u).range;
   const shoot=t=>{if(!u.act)A.do(w,u,'attack',{target:t.id})};
   if(o.type==='clear'||o.type==='loot'||o.type==='barricade'){Q.runPlan(w,u,dt,shoot,range);continue}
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
