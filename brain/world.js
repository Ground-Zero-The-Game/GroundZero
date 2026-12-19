'use strict';
// Abstract world: plain data, no rendering. Map comes from brain/data/map.json (exported from the game's town plan).
// The real game would wrap the same functions (los, near, dist) in an adapter later.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.WORLD={
 // what each building kind holds: [item, chance, max]
 lootTable:{
  house:[['apple',.5,3],['ration',.25,2],['bottle',.5,2],['jacket',.25,1],['coat',.12,1],['shirt',.35,1],['wood',.3,2],['bandage',.25,2],['knife',.1,1],['scrap',.2,2]],
  grocery:[['apple',.95,6],['ration',.9,6],['bottle',.95,6],['scrap',.3,1]],
  pharmacy:[['bandage',.95,5],['bottle',.6,3],['ration',.2,1]],
  gunshop:[['pistol',.7,2],['knife',.8,3],['jacket',.4,1],['coat',.3,1]],
  hardware:[['wood',.95,5],['scrap',.9,5],['knife',.4,2],['coat',.4,1],['jacket',.4,1]]},
 make(seed,o={}){
  const rng=BRAIN.RNG.make(seed),size=460,map=o.map||BRAIN.MAP;
  const w={seed,rng,t:0,size,map,ents:[],items:[],places:[],noise:[],rain:false,rainUntil:0,amb:.5,nextId:1,groups:{},events:[],frames:[],
   metrics:{acts:{},fails:{},deaths:[],first:{},idle:0,thinks:0,ticks:0,kills:0,searches:0,shares:0,trades:0}};
  const Wd=BRAIN.WORLD;
  if(map){
   for(const b of map.bldgs){const p=Wd.place(w,b.kind,b.x,b.z);p.rect={x0:b.x-b.w/2,z0:b.z-b.d/2,x1:b.x+b.w/2,z1:b.z+b.d/2};p.w=b.w;p.d=b.d;
    const f={S:[0,1],N:[0,-1],E:[1,0],W:[-1,0]}[b.face]||[0,1];p.door={x:b.x+f[0]*(b.w/2+1),z:b.z+f[1]*(b.d/2+1)};
    p.stock=[];Wd.fill(w,p,b.kind,1);p.searched=false;p.kindKey=b.kind}
   const L=map.lake;for(let i=0;i<10;i++){const a=i/10*6.283;Wd.place(w,'water',L.x+Math.cos(a)*(L.rx+2),L.z+Math.sin(a)*(L.rz+2))}
  }
  for(let i=0;i<Math.round(BRAIN.DATA.forage.sites);i++){const q=Wd.spawnPt(w,rng,.3),p=Wd.place(w,'forage',q.x,q.z);p.food=BRAIN.DATA.forage.yield;p.next=0}
  for(let i=0;i<(o.wells??4);i++)Wd.place(w,'well',rng.range(-100,180),rng.range(-120,100));
  for(let i=0;i<(o.items??40);i++){const k=rng.pick(['apple','apple','ration','bottle','bandage','jacket','wood','wood','scrap']);const p=Wd.spawnPt(w,rng);Wd.item(w,k,p.x,p.z)}
  for(let i=0;i<(o.people??40);i++){const p=Wd.spawnPt(w,rng,.6);Wd.person(w,p.x,p.z)}
  if(o.zombies&&BRAIN.ZED)BRAIN.ZED.spawn(w,o.zombies===true?BRAIN.ZCFG.count:o.zombies);
  if(o.squad&&BRAIN.SQUAD)BRAIN.SQUAD.spawn(w,o.squad===true?4:o.squad,o.squadAt);
  return w},
 // put loot into a building: each table row is rolled; loot.scale scales chance and amount; frac < 1 is a partial refill
 fill(w,p,kind,frac){const S=BRAIN.DATA.loot.scale,rng=w.rng;for(const[k,c,n]of BRAIN.WORLD.lootTable[kind]||BRAIN.WORLD.lootTable.house)if(rng()<Math.min(1,c*S)*frac){const have=p.stock.find(x=>x.kind===k);const amt=Math.max(1,Math.round(rng.int(1,n)*Math.min(S,2)));if(have)have.n=Math.min(have.n+amt,n*2);else p.stock.push({kind:k,n:amt})}},
 // building geometry for room-by-room clearing, containers to rummage and openings (door + windows) to board up
 rooms(p){if(p._rooms)return p._rooms;const r=p.rect,cols=(r.x1-r.x0)>9?2:1,rows=(r.z1-r.z0)>9?2:1,out=[];for(let i=0;i<cols;i++)for(let j=0;j<rows;j++)out.push({x:r.x0+(r.x1-r.x0)*(i+.5)/cols,z:r.z0+(r.z1-r.z0)*(j+.5)/rows});
  out.sort((a,b)=>Math.hypot(a.x-p.door.x,a.z-p.door.z)-Math.hypot(b.x-p.door.x,b.z-p.door.z));return p._rooms=out},
 containers(p){const rooms=BRAIN.WORLD.rooms(p),n=Math.min(3,rooms.length+1);if(!p._cont){p._cont=[];for(let i=0;i<n;i++){const rm=rooms[i%rooms.length];p._cont.push({i,x:rm.x+(i>=rooms.length?1.5:-1.2),z:rm.z+(i%2?1.2:-1.2)})}}
  if(p.stock)p.stock.forEach((s,k)=>{if(s.c===undefined)s.c=k%p._cont.length});return p._cont},
 openings(p){if(p._open)return p._open;const r=p.rect,cx=(r.x0+r.x1)/2,cz=(r.z0+r.z1)/2;return p._open=[{i:0,kind:'door',x:p.door.x,z:p.door.z},{i:1,kind:'window',x:cx-3,z:r.z0-1},{i:2,kind:'window',x:cx+3,z:r.z1+1},{i:3,kind:'window',x:r.x0-1,z:cz}]},
 // cover: building corners and wall midpoints, a metre outside the wall. Built once per world.
 cover(w){if(w._cover)return w._cover;const out=[];for(const p of w.places)if(p.rect){const r=p.rect,cx=(r.x0+r.x1)/2,cz=(r.z0+r.z1)/2;for(const[x,z]of[[r.x0-1.2,r.z0-1.2],[r.x1+1.2,r.z0-1.2],[r.x0-1.2,r.z1+1.2],[r.x1+1.2,r.z1+1.2]])out.push({x,z});   // corners
   const nx=Math.max(1,Math.floor((r.x1-r.x0)/3)),nz=Math.max(1,Math.floor((r.z1-r.z0)/3));   // then a spot every ~3 m along each wall
   for(let i=0;i<nx;i++){const x=r.x0+(r.x1-r.x0)*(i+.5)/nx;out.push({x,z:r.z0-1.2},{x,z:r.z1+1.2})}for(let j=0;j<nz;j++){const z=r.z0+(r.z1-r.z0)*(j+.5)/nz;out.push({x:r.x0-1.2,z},{x:r.x1+1.2,z})}}if(w.map&&w.map.props)for(const q of w.map.props){const hw=q.w/2+1,hd=q.d/2+1;for(const[x,z]of[[q.x-hw,q.z],[q.x+hw,q.z],[q.x,q.z-hd],[q.x,q.z+hd]])out.push({x,z,prop:true})}return w._cover=out},
 zedInside(w,p){const r=p.rect;return(w.zeds||[]).filter(z=>z.alive&&z.x>=r.x0-.5&&z.x<=r.x1+.5&&z.z>=r.z0-.5&&z.z<=r.z1+.5)},
 inLake(w,x,z){const L=w.map&&w.map.lake;return L?Math.hypot((x-L.x)/L.rx,(z-L.z)/L.rz)<1.05:false},
 // random outdoor point, not in the lake; bias=chance to land in the town area
 spawnPt(w,rng,bias=.5){for(let i=0;i<30;i++){const town=rng()<bias,x=town?rng.range(0,160):rng.range(-220,220),z=town?rng.range(-70,100):rng.range(-220,220);
   if(!BRAIN.WORLD.inLake(w,x,z)&&!BRAIN.WORLD.inBuilding(w,x,z))return{x,z}}return{x:0,z:0}},
 inBuilding(w,x,z){for(const p of w.places)if(p.rect&&x>=p.rect.x0-1&&x<=p.rect.x1+1&&z>=p.rect.z0-1&&z<=p.rect.z1+1)return p;return null},
 place(w,kind,x,z){const p={id:w.nextId++,kind,x,z,offers:BRAIN.DATA.placeKinds[kind].offers};if(kind==='fire'){p.lit=true;p.fuel=BRAIN.DATA.temp.fireBurn}w.places.push(p);return p},
 item(w,kind,x,z,n=1,owner=null){const it={id:w.nextId++,kind,x,z,n,owner};w.items.push(it);return it},
 person(w,x,z){
  const r=w.rng.fork(w.nextId),D=BRAIN.DATA,u=r(),arch=u<D.mix.helper?'helper':u<D.mix.helper+D.mix.opportunist?'opportunist':'predator';
  // Big Five (O C E A N) plus nine more that make each person different: R risk, L loyalty, G grudge, Cu curiosity,
  // Gr greed, H honesty, Pa patience, Ld leadership, J jealousy. The archetype only shifts the starting averages.
  const tr=arch==='helper'?{O:r(),C:r.range(.4,1),E:r(),A:r.range(.5,1),N:r.range(0,.7),R:r.range(.1,.7),L:r.range(.5,1),G:r.range(0,.6),Cu:r(),Gr:r.range(0,.5),H:r.range(.5,1),Pa:r.range(.4,1),Ld:r(),J:r.range(0,.5)}
   :arch==='opportunist'?{O:r(),C:r.range(0,.6),E:r(),A:r.range(.2,.6),N:r(),R:r.range(.2,.8),L:r.range(.2,.7),G:r.range(.2,.8),Cu:r(),Gr:r.range(.4,1),H:r.range(.1,.6),Pa:r.range(.1,.7),Ld:r(),J:r.range(.4,1)}
   :{O:r(),C:r(),E:r(),A:r.range(0,.25),N:r(),R:r.range(.6,1),L:r.range(0,.4),G:r.range(.5,1),Cu:r(),Gr:r.range(.6,1),H:r.range(0,.3),Pa:r.range(0,.4),Ld:r.range(.3,1),J:r.range(.3,1)};
  const e={id:w.nextId++,x,z,hp:1,alive:true,arch,traits:tr,rng:r,
   needs:{hunger:r.range(0,.4),thirst:r.range(0,.4),sleep:r.range(0,.4),safety:0,belonging:r.range(0,.4),purpose:r.range(0,.3)},
   emo:{fear:0,anger:0,joy:0},voice:r.int(0,11),inv:{},worn:[],temp:.5,wet:0,mem:[],rel:{},grp:null,goal:null,act:null,move:null,thinkAt:r.range(0,D.thinkEvery),mood:0,stress:0,speed:D.speed};
  // each person starts with a little of their own
  const add=(k,n)=>{e.inv[k]=(e.inv[k]||0)+n};if(BRAIN.DATA.start.food>=1&&r()<.8)add(r.pick(['apple','ration']),r.int(1,Math.round(BRAIN.DATA.start.food)));if(r()<.6)add('bottle',1);if(r()<.4)add(r.pick(['jacket','shirt','coat']),1);
  w.ents.push(e);return e},
 dist(a,b){return Math.hypot(a.x-b.x,a.z-b.z)},
 los(w,a,b){return true},   // open ground for now; walls later
 near(w,x,z,r,list){const out=[];for(const o of list){if(o.alive===false)continue;if(Math.hypot(o.x-x,o.z-z)<=r)out.push(o)}return out},
 noise(w,x,z,kind,src){const S=BRAIN.SOUNDS;w.noiseId=(w.noiseId||0)+1;w.noise.push({id:w.noiseId,x,z,kind,src:src?src.id:0,r:(S&&S[kind])??BRAIN.DATA.noise[kind]??5,ttl:2})},
 sheltered(w,e){for(const p of w.places)if((p.kind==='house'||p.rect)&&p.rect&&e.x>=p.rect.x0&&e.x<=p.rect.x1&&e.z>=p.rect.z0&&e.z<=p.rect.z1)return p;return null},
 fireNear(w,e){for(const p of w.places)if(p.kind==='fire'&&p.lit&&Math.hypot(p.x-e.x,p.z-e.z)<=BRAIN.DATA.temp.fireR)return p;return null},
 // event log (kept for replays and the analysis loop)
 ev(w,type,a,b,x){if(w.events.length<200000)w.events.push(Object.assign({t:Math.round(w.t),type,a:a&&a.id,b:b&&b.id},x||{}))},
 metric(w,k,id){const f=w.metrics.first;if(f[k]===undefined)f[k]={t:Math.round(w.t),id}}
};
// the exported game map (Node loads it from disk; the browser viewer fetches it)
if(typeof require!=='undefined'){try{BRAIN.MAP=require('./data/map.json')}catch(e){}}
