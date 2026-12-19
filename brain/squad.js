'use strict';
// The player's squad: ordinary people (same bodies, same ACT tools as NPCs) whose decisions come from player orders instead of the mind.
// Orders: move, attackmove, attack, hold, stop. Formation spread on group moves. Pure logic, no drawing.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.SQUAD={
 spawn(w,n=4,at){const W=BRAIN.WORLD,A=at||{x:24,z:6};w.squad=[];w.squadHome={x:A.x,z:A.z};
  for(let i=0;i<n;i++){const e=W.person(w,A.x+(i%2)*2.5,A.z+Math.floor(i/2)*2.5);e.ctrl='player';e.arch='squad';e.name='S'+(i+1);e.traits.A=.8;e.traits.R=.5;
   e.inv={rifle:1,ration:2,bottle:1,jacket:1,wood:6};e.worn=[];e.needs.hunger=e.needs.thirst=e.needs.sleep=.1;e.order={type:'hold'};if(i===3)e.inv.knife=1;w.squad.push(e)}return w.squad},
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
 // BAR-style line: n units spread evenly along the dragged line, ends included (1 unit goes to the press point and turns toward the release point). Units take the nearest slot by position along the line, so paths do not cross.
 lineSpots(units,x0,z0,x1,z1){const n=units.length,dx=x1-x0,dz=z1-z0,L=Math.hypot(dx,dz)||1,ux=dx/L,uz=dz/L,proj=u=>(u.x-x0)*ux+(u.z-z0)*uz;
  const pts=n===1?[{x:x0,z:z0}]:Array.from({length:n},(_,i)=>({x:x0+dx*i/(n-1),z:z0+dz*i/(n-1)}));
  let cx=0,cz=0;for(const u of units){cx+=u.x;cz+=u.z}cx/=n;cz/=n;let nx=-uz,nz=ux;if((cx-x0)*nx+(cz-z0)*nz>0){nx=-nx;nz=-nz}   // face away from where the squad came from
  const face=n===1?Math.atan2(dz,dx):Math.atan2(nz,nx);return units.slice().sort((a,b)=>proj(a)-proj(b)).map((u,i)=>({u,x:pts[i].x,z:pts[i].z,face}))},
 // cover by default: snap each spot to the nearest free cover point within stance.cover.snap metres (Alt turns it off)
 snapSpots(w,spots){const cov=BRAIN.WORLD.cover(w),R=BRAIN.STANCE.cover.snap,used=new Set();
  for(const s of spots){let best=null,bd=R;cov.forEach((c,i)=>{if(used.has(i))return;const d=Math.hypot(c.x-s.x,c.z-s.z);if(d<bd){bd=d;best=i}});if(best!==null){used.add(best);s.x=cov[best].x;s.z=cov[best].z;s.cover=true}}return spots},
 order(w,units,o){const Q=BRAIN.SQUAD;units=units.filter(u=>u.alive);if(!units.length)return;
  if(!o.queue)for(const u of units)u.queue=[];
  // apply a per-unit move-type order now, or queue it behind the current one (Shift)
  const put=(u,ord)=>{ord.cover=!!ord.cover;if(o.queue&&u.order&&u.order.type!=='hold'&&u.order.type!=='stop'){(u.queue=u.queue||[]).push(ord)}else{u.order=ord;u.move=null;u.act=null;u.plan=null;u.bd=null}};
  if(o.type==='line'){const sp=Q.lineSpots(units,o.x0,o.z0,o.x1,o.z1);if(!o.noSnap)Q.snapSpots(w,sp);sp.forEach(s=>put(s.u,{type:'move',x:s.x,z:s.z,run:!!o.run,face:s.face,cover:s.cover}));return}
  if(o.type==='clear'||o.type==='loot'||o.type==='barricade'){Q.buildingOrder(w,units,o);return}
  if(o.type==='takedown'){const z=(w.zeds||[]).find(q=>q.id===o.target);if(!z)return;const melee=units.filter(u=>BRAIN.ACT.melee(u));
   if(!melee.length){Q.order(w,units,{type:'attack',target:o.target});return}
   const m=melee.sort((a,b)=>BRAIN.WORLD.dist(a,z)-BRAIN.WORLD.dist(b,z))[0];for(const u of units){u.act=null;u.move=null;u.order=u===m?{type:'takedown',target:o.target}:{type:'hold'}}return}
  if(o.type==='move'&&units.some(u=>u.stance==='stealth')){let cx=0,cz=0;for(const u of units){cx+=u.x;cz+=u.z}cx/=units.length;cz/=units.length;
   if(Math.hypot(o.x-cx,o.z-cz)>BRAIN.STANCE.bound.min){const pts=Q.coverPath(w,{x:cx,z:cz},o),oid=(w.nextId++);w.boundStage=w.boundStage||{};w.boundStage[oid]=0;
    const spots=Q.spread(units.length,o.x,o.z,o.x-cx,o.z-cz,o.formation||'line');
    if(!o.noSnap)Q.snapSpots(w,spots);units.forEach((u,i)=>{put(u,{type:'move',x:spots[i].x,z:spots[i].z,run:false,cover:spots[i].cover});u.bd={oid,pts,grp:i%2,arrived:-1}});w.ev&&BRAIN.WORLD.ev(w,'bound_move',units[0],null,{legs:pts.length});return}}
  if(o.type==='move'||o.type==='attackmove'){let cx=0,cz=0;for(const u of units){cx+=u.x;cz+=u.z}cx/=units.length;cz/=units.length;
   const sorted=units.slice().sort((a,b)=>(a.x-cx)*(-(o.z-cz))+(a.z-cz)*(o.x-cx)-((b.x-cx)*(-(o.z-cz))+(b.z-cz)*(o.x-cx)));   // keep left-to-right order so units don't cross
   const spots=Q.spread(units.length,o.x,o.z,o.x-cx,o.z-cz,o.formation||'line');
   if(!o.noSnap)Q.snapSpots(w,spots);const face=Math.atan2(o.z-cz,o.x-cx);
   sorted.forEach((u,i)=>put(u,{type:o.type,x:spots[i].x,z:spots[i].z,run:!!o.run,face,cover:spots[i].cover}))}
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
 nearestEnemy(w,u,range){const st=u.stance==='stealth',S=BRAIN.STANCE.stealth;let b=null,bd=st?Math.min(range,S.engageChaseWithin):range;for(const z of(w.zeds||[])){if(!z.alive||(st&&z.state!=='chase'))continue;const d=BRAIN.WORLD.dist(u,z);if(d<=bd){bd=d;b=z}}return b},
 // stealth bounding: a route from cover point to cover point toward the goal (open-ground bounds if no cover), then leapfrog: one half of the squad moves while the other holds
 coverPath(w,from,to){const St=BRAIN.STANCE.bound,cov=BRAIN.WORLD.cover(w),pts=[];let cur={x:from.x,z:from.z};
  for(let n=0;n<40&&Math.hypot(to.x-cur.x,to.z-cur.z)>St.step+6;n++){const dc=Math.hypot(to.x-cur.x,to.z-cur.z);let best=null,bs=1e9;
   for(const c of cov){const d=Math.hypot(c.x-cur.x,c.z-cur.z),dg=Math.hypot(to.x-c.x,to.z-c.z);if(d<3||d>St.coverRange||dg>dc-St.gain)continue;const lit=BRAIN.WORLD.fireNear(w,c)?20:0;const s=dg+lit;if(s<bs){bs=s;best=c}}
   if(!best){const k=St.step/dc;best={x:cur.x+(to.x-cur.x)*k,z:cur.z+(to.z-cur.z)*k,open:true}}pts.push(best);cur=best}return pts},
 updateBound(w,u){const B=u.bd,A=BRAIN.ACT,W=BRAIN.WORLD,K=B.pts.length,Q=BRAIN.SQUAD;w.boundStage=w.boundStage||{};const st=w.boundStage[B.oid]||0;
  if(st>=K){u.bd=null;return false}
  const mates=w.squad.filter(m=>m.alive&&m.bd&&m.bd.oid===B.oid),movers=mates.filter(m=>m.bd.grp===st%2);
  if(!movers.length||movers.every(m=>m.bd.arrived===st)){w.boundStage[B.oid]=st+1;return true}
  if(B.grp===st%2&&B.arrived!==st){const p=B.pts[st],slot=movers.indexOf(u),tx=p.x+(slot-(movers.length-1)/2)*2.2,tz=p.z;if(W.dist(u,{x:tx,z:tz})<=1.4){B.arrived=st;u.move=null}else if(!u.move&&!u.act)A.do(w,u,'go_to',{x:tx,z:tz})}
  return true},
 tick(w,dt){
  const A=BRAIN.ACT,W=BRAIN.WORLD,Q=BRAIN.SQUAD,D=BRAIN.DATA;if(!w.squad)return;
  for(const u of w.squad){if(!u.alive)continue;
   // looking after themselves: eat and drink when needed (the player commands tactics, not chewing)
   if(!u.act){if(u.needs.hunger>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].food);if(k)A.do(w,u,'eat',{kind:k})}
    else if(u.needs.thirst>.7){const k=Object.keys(u.inv).find(k=>D.items[k]&&D.items[k].drink);if(k)A.do(w,u,'drink',{kind:k})}}
   // footsteps make noise (quiet when sneaking); cover flag (near a wall corner/edge and standing still)
   if(u.move){u._fs=(u._fs||0)-dt;if(u._fs<=0){u._fs=BRAIN.STANCE.footstepEvery;W.noise(w,u.x,u.z,u.move.run?'run':u.stance==='stealth'?'sneak':'walk',u)}}
   u._cv=(u._cv||0)-dt;if(u._cv<=0){u._cv=.5;u.inCover=!u.move&&BRAIN.WORLD.cover(w).some(c=>Math.hypot(c.x-u.x,c.z-u.z)<2.4)}
   if(u.order&&u.order.type==='hold'&&u.queue&&u.queue.length){u.order=u.queue.shift();u.move=null}
   const o=u.order||{type:'hold'},range=A.weapon(u).range;
   if(o.face!==undefined)u.facing=o.face;
   if(u.bd&&Q.updateBound(w,u)){const t=Q.nearestEnemy(w,u,range);if(t&&!u.act){u.move=null;A.do(w,u,'attack',{target:t.id})}continue}
   if(o.type==='takedown'){const z=(w.zeds||[]).find(q=>q.id===o.target);if(!z||!z.alive){u.order={type:'hold'};u.move=null;continue}
    const d=W.dist(u,z);if(d<=1.5){u.move=null;if(!u.act)A.do(w,u,'takedown',{target:z.id})}
    else if(!u.act){const k=z.state==='chase'?0:2.4,bx=z.x-Math.cos(z.face||0)*k,bz=z.z-Math.sin(z.face||0)*k;if(d>3.2||z.state==='chase'){if(!u.move||Math.hypot(u.move.x-bx,u.move.z-bz)>1.2)A.do(w,u,'go_to',{x:bx,z:bz})}else A.do(w,u,'go_to',{x:z.x-Math.cos(z.face||0)*.9,z:z.z-Math.sin(z.face||0)*.9})}
    continue}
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
  }}
};
