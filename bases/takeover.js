'use strict';
/* ================= taking a building: barricade → outpost → upgrade =================
 The ladder driven by the RTS right-click menu (core/housemenu.js asks TKO.items(B,squad) for the
 options that belong to this thread):
  1. Barricade building: the squad walks in and sweeps it room by room, then boards up the windows
     one by one (each window gets its boards one at a time while someone stands at it) and
     reinforces the outside doors. No fence. (Hammering animations: Characters thread, later.)
  2. Set up outpost: one of them carries in a table with a radio and sets it up inside. That calls
     newBase(), which unlocks the base builder (the colony screen's Build tab).
  3. Upgrade (levels 1–10): the squad works at the HQ; each level adds fortification (fort.js).
 Compound walls are no longer free: b.wb[i] is the tier built on wall section i (0 = nothing yet).
 Unbuilt sections keep b.wall[i] at full so repairers leave them alone; baseBlock and the wall
 drawing skip them. "Build walls" lays the next tier section by section. */
const TKO=(()=>{
 const K=KIT(4000,200),{box,cyl,frame}=K,jobs=[];let dirty=true,last=0;
 const WD=0x7a5a3a,WDL=0x9a7a52,WDD=0x5a4230,OLIVE=0x4a5236,DARK=0x2a2622,STEEL=0x454a46;
 const name=B=>typeof hmName==='function'?hmName(B).toLowerCase():'building';
 const baseOf=B=>bases.find(b=>b.hq===B)||null;
 const enemies=B=>ents.filter(e=>!e.dead&&hostile(P,e)&&Math.abs(e.x-B.x)<B.hw+1.2&&Math.abs(e.z-B.z)<B.hd+1.2);
 const busy=B=>jobs.find(j=>j.B===B);
 const crew=sq=>{const c=sq.filter(e=>!e.dead&&e!==P);return c.length?c:sq.filter(e=>!e.dead)};
 const go=(e,x,z,lv)=>{cancelTask(e);e.oq=[];e.order={t:'move',x,z,lv:lv||0}};
 const hold=e=>{e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}};
 const there=(e,p)=>dist(e,p)<1.8&&e.lv===(p.lv||0);
 // pay scrap from the base, then your pack, then the squad's packs
 function pay(n,b,sq){const src=[b&&b.stock,P.inv,...sq.map(e=>e.inv)].filter(Boolean),have=src.reduce((s,i)=>s+(i.scrap||0),0);if(have<n)return false;
  for(const i of src){const t=Math.min(n,i.scrap||0);i.scrap-=t;n-=t;if(n<=0)break}return true}
 const outIn=o=>{const[nx,nz]=FORT.outN(o.B,o);return{x:o.x-nx*.85,z:o.z-nz*.85,lv:o.lv||0}};
 const openings=B=>wins.filter(w=>w.B===B).concat(doors.filter(d=>d.B===B&&d.ext)).sort((a,b)=>a.lv-b.lv||a.x-b.x||a.z-b.z);

 /* ---- 1. barricade ---- */
 function barricade(B,sq){const c=crew(sq);if(!c.length)return log('Select some of your people first.');
  const rooms=B.rooms.slice().sort((a,b)=>a.lv-b.lv);const ord=[];let cur=c[0];
  while(rooms.length){rooms.sort((a,b)=>(a.lv-b.lv)*99+dist(a,cur)-dist(b,cur));cur=rooms.shift();ord.push(cur)}
  jobs.push({k:'barr',B,units:c,st:'sweep',rooms:ord,ri:-1,t:0,todo:openings(B).filter(o=>!o.barr),work:new Map()});
  if(typeof marker==='function')marker(B,0xc9a24a);log(`Squad moving in to sweep and barricade the ${name(B)}.`)}
 function sweep(j){const en=enemies(j.B);
  if(en.length){for(const e of j.units){const o=e.order;if(o&&o.t==='attack'&&!o.tg.dead)continue;let b=null,bd=1e9;for(const x of en){const d=dist(e,x);if(d<bd){bd=d;b=x}}e.order={t:'attack',tg:b}}j.t=S.clock;return}
  const r=j.rooms[j.ri];
  if(j.ri<0||(j.units.filter(e=>there(e,r)).length*2>=j.units.length)||S.clock-j.t>14){
   if(j.ri>=0)j.B.swept=j.ri+1;j.ri++;j.t=S.clock;
   if(j.ri>=j.rooms.length){log(`The ${name(j.B)} is swept: ${j.rooms.length} room${j.rooms.length>1?'s':''} clear. Boarding up.`,'#6fd36a');j.st='board';j.units.forEach(hold);return}
   const n=j.rooms[j.ri];j.units.forEach((e,i)=>go(e,n.x+(i-(j.units.length-1)/2)*.6,n.z+((i%2)-.5)*.5,n.lv))}}
 // boarding: each free worker takes the next opening, stands at it and nails up its boards one by one
 function board(j){for(const e of j.units){let w=j.work.get(e);
   if(!w){const o=j.todo.shift();if(!o)continue;w={o,p:outIn(o),t0:S.clock,nx:0};j.work.set(e,w);go(e,w.p.x,w.p.z,w.p.lv)}
   const o=w.o;if(!there(e,w.p)&&S.clock-w.t0<15)continue;
   if(!w.nx){w.nx=S.clock+1.1;e.face=Math.atan2(o.x-e.x,o.z-e.z);continue}
   if(S.clock<w.nx)continue;w.nx=S.clock+1.1;o.bd=(o.bd||0)+1;dirty=true;
   if(o.bd>=3){o.barr=true;if(o.kd==='door'){o.open=false;if(typeof openDoors!=='undefined')openDoors.delete(o);o.max=Math.max(o.max||0,200);o.hp=Math.max(o.hp,o.max);if(typeof doorDirty!=='undefined')doorDirty=true}
    else{o.broken=false;o.hp=Math.max(o.hp,30)}j.work.delete(e);hold(e)}}
  if(!j.todo.length&&!j.work.size){j.B.barricaded=true;j.done=true;const n=openings(j.B).filter(o=>o.barr).length;
   log(`The ${name(j.B)} is barricaded: ${n} windows and doors boarded up. Next: set up an outpost.`,'#6fd36a')}}

 /* ---- 2. outpost: carry in a table with a radio ---- */
 function outpost(B,sq){const c=crew(sq);if(!c.length)return log('Select some of your people first.');
  if(bases.length>=5)return log('Five bases is the most one colony can hold.');
  if(bases.some(b=>dist(b,B)<60))return log('Too close to another base. Spread out.');
  if(!pay(10,null,c))return log('An outpost needs 10 scrap (for the radio table) in your pack or the squad\'s.');
  const rm=B.rooms.filter(r=>r.lv===0).sort((a,b)=>dist(a,B)-dist(b,B))[0]||{x:B.x,z:B.z,lv:0};
  const car=c.slice().sort((a,b)=>dist(a,rm)-dist(b,rm))[0],spot={x:rm.x+.6,z:rm.z+.4,lv:rm.lv};
  jobs.push({k:'post',B,units:c,car,spot,st:'carry',t:S.clock});go(car,spot.x,spot.z-1.1,spot.lv);c.forEach((e,i)=>{if(e!==car)go(e,rm.x+Math.cos(i*2.1)*1.6,rm.z+Math.sin(i*2.1)*1.6,rm.lv)});
  log(`${car.name||'Someone'} is carrying a table and radio into the ${name(B)}.`)}
 function post(j){if(!j.units.includes(j.car)){j.car=j.units[0];if(!j.car)return}
  const near={x:j.spot.x,z:j.spot.z-1.1,lv:j.spot.lv};
  if(j.st==='carry'){dirty=true;if(there(j.car,near)||S.clock-j.t>40){j.st='setup';j.t=S.clock;j.car.face=0;log('Table down. Setting up the radio…')}return}
  if(S.clock-j.t<4)return;
  const b=newBase(j.B.x,j.B.z,j.B);b.radio={x:j.spot.x,z:j.spot.z,lv:j.spot.lv};COL.forEach(e=>{if(!e.home)e.home=b});j.units.forEach(e=>{e.home=b;hold(e)});
  j.done=true;dirty=true;log(`The radio is up: ${b.name} is founded. Open the colony screen to build; right-click the HQ to upgrade or build walls.`,'#6fd36a')}

 /* ---- 3. upgrade ---- */
 const upCost=b=>15*b.lvl;
 function upgrade(b,sq){if(b.lvl>=10)return log(`${b.name} is at the top level.`);const c=crew(sq);
  if(!pay(upCost(b),b,c))return log(`Upgrading ${b.name} needs ${upCost(b)} scrap.`);
  const H=b.hq;c.forEach((e,i)=>{const o=openings(H)[i%Math.max(1,openings(H).length)],p=o?outIn(o):{x:H.x,z:H.z,lv:0};go(e,p.x,p.z,p.lv)});
  jobs.push({k:'up',B:H,b,units:c,t:S.clock,need:5+b.lvl});log(`Fortifying ${b.name} to level ${b.lvl+1}.`)}
 function up(j){if(!j.arr){if(j.units.some(e=>e.order&&e.order.t==='hold')||S.clock-j.t>25)j.arr=S.clock;return}if(S.clock-j.arr<j.need)return;
  j.b.lvl++;buildBase(j.b);j.done=true;j.units.forEach(hold);log(`${j.b.name} is now level ${j.b.lvl}.`,'#6fd36a')}

 /* ---- walls: built, not free ---- */
 const wallTop=b=>Math.min(5,1+Math.floor(b.lvl/2));           // best wall tier this base level allows
 const nextTier=b=>{const lo=Math.min(...b.wb);return lo<wallTop(b)?lo+1:0};
 const wallCost=(b,t)=>b.wb.filter(x=>x<t).length*3*t;
 function walls(b,sq){const t=nextTier(b);if(!t)return log(`${b.name}: upgrade the base for a better wall.`);const c=crew(sq);
  if(!pay(wallCost(b,t),b,c))return log(`A ${TIER[t].toLowerCase()} round ${b.name} needs ${wallCost(b,t)} scrap.`);
  const todo=b.secs.map((s,i)=>i).filter(i=>b.wb[i]<t);jobs.push({k:'wall',B:b.hq,b,units:c,t:S.clock,todo,tier:t,work:new Map()});log(`Building a ${TIER[t].toLowerCase()} round ${b.name}.`)}
 function wall(j){const b=j.b;for(const e of j.units){let w=j.work.get(e);
   if(!w){const i=j.todo.shift();if(i===undefined)continue;const p=wallPt(b,i);w={i,p,t0:S.clock,nx:0};j.work.set(e,w);go(e,p.x,p.z,0)}
   if(!there(e,w.p)&&S.clock-w.t0<20)continue;if(!w.nx){w.nx=S.clock+1.5;continue}if(S.clock<w.nx)continue;
   b.wb[w.i]=j.tier;b.wall[w.i]=wallMax(b);wallDirty=true;j.work.delete(e)}
  if(!j.todo.length&&!j.work.size){j.done=true;j.units.forEach(hold);log(`${b.name}: ${TIER[j.tier].toLowerCase()} finished.`,'#6fd36a')}}
 // whole wall at once (scenarios, late game)
 function wallAll(b,t){b.wb=b.secs.map(()=>t);b.wall=b.secs.map(()=>wallMax(b));wallDirty=true}

 /* ---- menu items for housemenu.js ---- */
 function items(B,sq){const b=baseOf(B),j=busy(B);
  if(j&&!j.done)return[{t:'Stop work',d:{barr:'Barricading',post:'Setting up the outpost',up:'Upgrading',wall:'Building walls'}[j.k]+' · call it off',f:()=>{jobs.splice(jobs.indexOf(j),1);j.units.forEach(hold);log('Work stopped.')}}];
  if(!b){if(!B.barricaded)return[{t:'Barricade building',d:'Sweep each room, then board it up',f:()=>barricade(B,sq)}];
   return[{t:'Set up outpost',d:'Carry in a radio table · 10 scrap',f:()=>outpost(B,sq)}]}
  const out=[];if(b.lvl<10)out.push({t:`Upgrade to level ${b.lvl+1}`,d:`Fortify the HQ · ${upCost(b)} scrap`,f:()=>upgrade(b,sq)});
  const t=nextTier(b);if(t)out.push({t:`Build ${TIER[t].toLowerCase()}`,d:`Wall the compound · ${wallCost(b,t)} scrap`,f:()=>walls(b,sq)});
  return out}

 /* ---- tick (sim time) and drawing ---- */
 function tick(){if(S.clock===last)return;last=S.clock;
  for(let i=jobs.length-1;i>=0;i--){const j=jobs[i];j.units=j.units.filter(e=>!e.dead);if(!j.units.length){jobs.splice(i,1);continue}
   if(j.k==='barr')j.st==='sweep'?sweep(j):board(j);else if(j.k==='post')post(j);else if(j.k==='up')up(j);else wall(j);
   if(j.done)jobs.splice(i,1)}}
 function table(){box(0,.72,0,1.3,.06,.7,WDL);for(const[sx,sz]of[[-1,-1],[1,-1],[-1,1],[1,1]])box(sx*.58,0,sz*.28,.06,.72,.06,WDD);
  box(-.2,.78,0,.42,.24,.26,OLIVE);box(-.2,.84,.135,.3,.08,.01,DARK);cyl(-.05,.86,.135,.025,.01,0xd8c060,Math.PI/2);box(-.35,1.02,-.05,.015,.9,.015,DARK);
  box(.3,.78,.05,.18,.05,.26,STEEL);box(.36,.78,-.18,.12,.2,.09,DARK);box(.15,.78,-.2,.3,.01,.22,0xd8d0b0)}
 function draw(){const carry=jobs.some(j=>j.k==='post'&&j.st==='carry');if(!dirty&&!carry)return;dirty=false;K.begin();K.ground(false);
  // boards on windows and planks on doors (the HQ's ground-floor windows are fort.js's)
  for(const w of wins){if(!w.bd)continue;if(w.lv===0&&baseOf(w.B))continue;const[nx,nz]=FORT.outN(w.B,w);frame(w.x+nx*.15,w.z+nz*.15,Math.atan2(nx,nz),w.lv*FH);const k=w.id*7;
   for(let i=0;i<Math.min(3,w.bd);i++)box((bhash(k,i)-.5)*.1,1.12+i*.36,.05,w.w+.3,.14,.04,[WD,WDL,WDD][(i+k)%3],0,0,(bhash(k,i+4)-.5)*.16)}
  for(const d of doors){if(!d.bd||!d.ext)continue;const[nx,nz]=FORT.outN(d.B,d);frame(d.x+nx*.2,d.z+nz*.2,Math.atan2(nx,nz),d.lv*FH);const k=d.id*11;
   for(let i=0;i<Math.min(3,d.bd);i++){const y=i<2?.55+i*1.0:.35;if(i<2)box(0,y,.06,d.w+.35,.16,.05,[WD,WDL][i]);else box(0,y,.09,Math.hypot(d.w,1.4),.15,.04,WDD,0,0,Math.atan2(1.4,d.w)*(k%2?1:-1))}}
  for(const b of bases)if(b.radio){frame(b.radio.x,b.radio.z,0,b.radio.lv*FH);table()}
  for(const j of jobs)if(j.k==='post'&&j.st==='carry'){const e=j.car;frame(e.x,e.z,(e.face||0)+Math.PI/2,e.y+.55);table()}
  else if(j.k==='post'){frame(j.spot.x,j.spot.z,0,j.spot.lv*FH);table()}
  K.end()}
 return{items,tick,draw,wallAll,nextTier,wallCost,get jobs(){return jobs},touch(){dirty=true}}})();
