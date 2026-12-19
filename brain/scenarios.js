'use strict';
// One-click scenarios: build a world from data/scenarios.json (start time, where the squad stands, how many zombies and where) and judge a goal.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.SCEN={
 list(){return Object.keys(BRAIN.SCENARIOS).filter(k=>k[0]!=='_')},
 where(S,map){const L=S.squadAt;if(typeof L==='object')return L;const[kind,arg]=L.split('@');
  if(kind==='house'){const[x,z]=arg.split(',').map(Number);const b=map.bldgs.filter(b=>b.kind==='house').sort((a,c)=>Math.hypot(a.x-x,a.z-z)-Math.hypot(c.x-x,c.z-z))[0];return{x:b.x,z:b.z,id:'house'}}
  const b=map.bldgs.find(b=>b.kind===arg),f={S:[0,1],N:[0,-1],E:[1,0],W:[-1,0]}[b.face]||[0,1];return{x:b.x+f[0]*(b.w/2+14),z:b.z+f[1]*(b.d/2+14)}},   // 14 m in front of the door

 make(id,seed){const S=BRAIN.SCENARIOS[id],W=BRAIN.WORLD,A=BRAIN.SCEN.where(S,BRAIN.MAP);
  const w=W.make(seed,{people:S.people,zombies:0,squad:4,squadAt:{x:A.x-2,z:A.z-2},wells:4});w.fx=[];w.t=S.t0Hour*3600;
  const rng=w.rng.fork(4242),zc=S.zombies;BRAIN.ZED.spawn(w,zc.count);const sq=w.squad,cx=A.x,cz=A.z;
  if(zc.ring)for(const z of w.zeds){const a=rng()*6.283,r=rng.range(zc.ring[0],zc.ring[1]);z.x=cx+Math.cos(a)*r;z.z=cz+Math.sin(a)*r;if(zc.alert&&rng()<(zc.alertShare??1)){z.state='search';z.last={x:cx,z:cz};z.age=0}}
  if(zc.indoorTarget){const p=w.places.find(q=>q.kind===zc.indoorTarget);w.zeds.slice(0,zc.indoor).forEach(z=>{z.x=rng.range(p.rect.x0+1,p.rect.x1-1);z.z=rng.range(p.rect.z0+1,p.rect.z1-1);z.state='wander';z.wx=z.x;z.wz=z.z})}
  if(S.inside||S.barricade){const p=w.places.filter(q=>q.rect&&q.kind==='house').sort((a,b)=>Math.hypot(a.x-cx,a.z-cz)-Math.hypot(b.x-cx,b.z-cz))[0];
   if(S.inside)sq.forEach((u,i)=>{u.x=p.x+(i%2?1.4:-1.4);u.z=p.z+(i<2?-1.2:1.2)});
   if(S.barricade){p.barr=S.plankHp?S.plankHp.map?S.plankHp:[S.plankHp,S.plankHp,S.plankHp,S.plankHp]:[4,4,4,4];w.barrBld=[p];p.cleared=true}w.sceneBld=p;
   for(const z of w.zeds)if(z.x>=p.rect.x0&&z.x<=p.rect.x1&&z.z>=p.rect.z0&&z.z<=p.rect.z1){z.x=p.rect.x0-10}}
  if(S.stealth)sq.forEach(u=>u.stance='stealth');
  const g=S.goal,t0=w.t;let at=null;if(g.type==='survive_until')at=t0+((g.hour*3600-t0%86400+86400)%86400||86400);
  w.scenario={id,name:S.name,desc:S.desc,goal:g,t0,at,state:'active',msg:''};return w},
 // call every frame/tick; sets w.scenario.state to 'won' or 'lost' once
 check(w){const sc=w.scenario;if(!sc||sc.state!=='active')return;const g=sc.goal,alive=w.squad.filter(u=>u.alive).length;
  const fin=(s,m)=>{sc.state=s;sc.msg=m;sc.end=w.t;BRAIN.WORLD.ev(w,'scenario_'+s,w.squad[0],null,{scenario:sc.id})};
  if(!alive)return fin('lost','The whole squad is dead.');
  if(g.type==='survive_until'&&w.t>=sc.at)fin('won','Dawn. You held out with '+alive+' alive.');
  else if(g.type==='survive_for'&&w.t>=sc.t0+g.seconds)fin('won','Survived the horde with '+alive+' alive.');
  else if(g.type==='cleared_and_looted'||g.type==='loot'){const p=w.places.find(q=>q.kind===g.kind&&q.rect);const looted=p&&(!p.stock||!p.stock.length),clear=g.type==='loot'||p.cleared;if(looted&&clear)fin('won',`${g.kind} ${g.type==='loot'?'looted':'cleared and looted'}.`)}},
 status(w){const sc=w.scenario;if(!sc)return'';const g=sc.goal;if(sc.state!=='active')return(sc.state==='won'?'WON: ':'LOST: ')+sc.msg;
  if(g.type==='survive_until')return'Goal: survive until dawn ('+Math.max(0,Math.round((sc.at-w.t)/60))+' game min left)';if(g.type==='survive_for')return'Goal: survive '+Math.max(0,Math.round(sc.t0+g.seconds-w.t))+' more seconds';
  return'Goal: '+(g.type==='loot'?'loot':'clear and loot')+' the '+g.kind}
};
