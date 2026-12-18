'use strict';
/* ================= world sim ================= */
function spawnZ(cx,cz,minR,maxR){const p=freePt(cx,cz,maxR,minR);if(Math.hypot(p.x-cx,p.z-cz)<minR*.8)return null;return spawn(true,'z',p.x,p.z)}
function spawner(dt,cnt){S.spT-=dt;if(S.spT>0)return;S.spT=1;
 const want=Math.min(170,45+S.day*10+cnt.you);for(let i=0;i<3&&cnt.z<want;i++,cnt.z++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(dist(p,P)>60&&!bases.some(b=>dist(b,p)<40))spawn(true,'z',p.x,p.z)}
 if((cnt.drifters||0)<Math.min(40,8+S.day*2)){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(dist(p,P)>30)spawn(false,'drifters',p.x,p.z,{t:'wander',r:30})}
 S.facT-=1;if(S.facT<=0){S.facT=25;for(const f of FL.slice(0,3))if((cnt[f]||0)<Math.min(14,6+S.day)){const h=FAC[f].home,p=freePt(h.x,h.z,8);spawn(false,f,p.x,p.z)}}
 if(crates.length<50)addCrate();
 if(NIGHT&&S.time>.75&&S.hordeDay!==S.day){S.hordeDay=S.day;const tg=bases.length?pick(bases):P,n=Math.min(60,6+S.day*3+Math.floor(cnt.you*.3));
  for(let i=0;i<n;i++){const z=spawnZ(tg.x,tg.z,65,85);if(z){z.raid={x:tg.x,z:tg.z};z.horde=1}}log(`Night falls. A horde of ${n} is moving on ${tg===P?'your position':tg.name}!`,'#e0573f')}}
function dawn(){const t=S.today;S.yday=t;S.today={looted:0,hauled:0,grown:0,water:0,crafted:0,eaten:0,drunk:0};S.day++;
 log(`Day ${S.day}. Yesterday: looted ${Math.round(t.looted)}, hauled ${Math.round(t.hauled)}, grew ${Math.round(t.grown)}, crafted ${Math.round(t.crafted)}.`);
 if(FAC.reavers.rep<-25&&S.day>=3&&bases.length&&Math.random()<.7){const tg=pick(bases),h=FAC.reavers.home,n=Math.min(12,1+Math.floor(S.day/2));for(let i=0;i<n;i++){const p=freePt(h.x,h.z,10);spawn(false,'reavers',p.x,p.z,{t:'raid',x:tg.x,z:tg.z,b:tg})}log(`Reaver raiders (${n}) are heading for ${tg.name}.`,FAC.reavers.css)}
 if(Math.random()<.5){const h=FAC.reavers.home,w=FAC.wardens.home;for(let i=0;i<4;i++){const p=freePt(h.x,h.z,10);spawn(false,'reavers',p.x,p.z,{t:'raid',x:w.x,z:w.z})}}}
let secT=0,rateT=0;
function baseTick(dt){secT-=dt;rateT-=dt;
 for(const b of bases){for(const f of b.fac)f.wk=0;b.medic=false}
 for(const e of COL){const f=e.facRef;if(!f)continue;if(e.home&&STATION[e.job]===f.t&&e.home.fac.includes(f)&&f.wk<FT[f.t].slots)f.wk++;else e.facRef=null}
 const k=dt/DAYLEN;for(const b of bases){const w=nBuilt(b,'well');if(w)S.today.water+=addStock(b,'water',4*k*w);
  if(b.medUse>0){const need=b.medUse/80;if(b.stock.meds>=need)b.stock.meds-=need;else b.medic=false;b.medUse=0}}
 if(rateT<=0){rateT=5;for(const b of bases)for(const r of RES){const d=(b.stock[r]-b.prev[r])/5*DAYLEN;b.rate[r]=b.rate[r]*.7+d*.3;b.prev[r]=b.stock[r]}}
 if(secT>0)return;secT=1;
 for(const b of bases){b.res=COL.filter(e=>e.home===b);let sg=0;for(const z of hQuery(b.x,b.z,brad(b)+14))if(z.zed&&!z.dead&&dist(z,b)<brad(b)+14)sg++;b.siege=sg;computeTargets(b);
  const res=b.res,n=res.length;b.deaths=Math.max(0,b.deaths-1/120);
  const beds=bedsOf(b);res.slice().sort((a,c)=>a.id-c.id).forEach((e,i)=>e.bed=i<beds);
  const avg=key=>n?res.reduce((s,e)=>s+e[key],0)/n:70;
  const tgt=clamp(25+avg('hun')*.18+avg('thi')*.18+avg('ene')*.12+(b.tower?6:0)+b.lvl*2-b.deaths*10-(n>beds?Math.min(20,(n-beds)*3):0),0,100);
  b.morale+=(tgt-b.morale)*.05;
  const A=[];if(n){for(const r of['food','water']){if(b.stock[r]<1)A.push(`${b.name}: out of ${r}`);else if(b.stock[r]<n*1.5&&b.rate[r]<0)A.push(`${b.name}: ${r} low`)}
   if(b.stock.ammo<5&&res.some(e=>e.job==='guard'))A.push(`${b.name}: guards need ammo`);if(b.morale<30)A.push(`${b.name}: morale cracking`)}
  if(b.siege>2)A.push(`${b.name}: under siege`);if(b.wall.some(h=>h<=0))A.push(`${b.name}: wall breached`);
  b.alerts=A;
  b.desT=(b.desT||0)-1;if(b.morale<20&&b.desT<=0&&n){b.desT=30;const e=pick(res.filter(x=>x!==P&&!x.crew));if(e){cancelTask(e);setFac(e,'drifters');e.order={t:'wander',r:30};e.home={x:e.x,z:e.z};e.trust=-20;e.sel=false;sel=sel.filter(x=>x!==e);log(`${e.name} lost faith in ${b.name} and walked out.`,'#e0573f')}}}}

function update(dt){DT=dt;S.clock+=dt;S.time+=dt/DAYLEN;if(S.time>=1){S.time-=1;dawn()}NIGHT=S.time<.22||S.time>.76;SLEEPT=S.time<.22||S.time>.86;
 S.pathBudget=6;
 for(const e of ents){e.ox=e.x;e.oz=e.z}
 hBuild();
 const cnt={z:0,you:0};let slot=0;COL.length=0;
 for(const e of ents)if(!e.dead){cnt[e.fac]=(cnt[e.fac]||0)+1;if(e.fac==='you'){COL.push(e);if(e!==P&&!e.order&&(e.job==='follow'||!e.home||!e.home.cap))e.slot=slot++}}
 baseTick(dt);spawner(dt,cnt);
 if(S.mode==='tps')player(dt);
 for(const e of ents){if(e.dead)continue;e.cd-=dt;e.tT-=dt;e.unst-=dt;if(!e.mv)e.cs=0;e.mv=0;if(e.tgt&&e.tgt.dead)e.tgt=null;
  if(e.fac==='you')needs(e,dt);if(e.dead)continue;
  if(e.tT<=0){e.tT=R(.25,.45);if(e!==P||S.mode==='rts')e.tgt=findTgt(e,NIGHT);if(e.want&&Math.hypot(e.x-e.lx,e.z-e.lz)<.35){e.unst=.7;e.side=Math.random()<.5?1:-1;e.repath=true}if(e.zed){if(e.wallB&&S.clock-e.wallT<.3&&Math.hypot(e.x-e.lx,e.z-e.lz)<.5)e.stk=(e.stk||0)+1;else e.stk=0}e.lx=e.x;e.lz=e.z;e.want=false}
  if(e===P&&S.mode==='tps')continue;if(e.zed)zAI(e);else hAI(e)}
 // push apart through the hash, then out of buildings and walls
 for(const c of HUSED)for(let i=0;i<c.length;i++){const a=c[i];if(a.dead)continue;for(const b of hQuery(a.x,a.z,1)){if(b.id<=a.id||b.dead||b.lv!==a.lv)continue;const dx=b.x-a.x,dz=b.z-a.z;if(dx>.9||dx<-.9||dz>.9||dz<-.9)continue;const q=dx*dx+dz*dz;if(q<.81&&q>1e-5){const d=Math.sqrt(q),p=(.9-d)*.5/d;a.x-=dx*p;a.z-=dz*p;b.x+=dx*p;b.z+=dz*p}}}
 for(const e of ents){if(e.dead)continue;e.bash=null;
  for(const b of near(e.x,e.z)){if(b.lv!==e.lv||b.nw)continue;if(b.door){if(!e.zed||b.door.open||b.door.broken)continue}else if(b.win&&b.win.broken&&e.lv===0)continue;
   const ox=b.hw+.45-Math.abs(e.x-b.x),oz=b.hd+.45-Math.abs(e.z-b.z);if(ox>0&&oz>0){if(ox<oz)e.x+=Math.sign(e.x-b.x||1)*ox;else e.z+=Math.sign(e.z-b.z||1)*oz;if(e.zed&&(b.door||b.win))e.bash=b.door||b.win;else if(e.zed&&b.wallP){e.wallB=b;e.wallT=S.clock}}}
  e.x=clamp(e.x,-HALF+1,HALF-1);e.z=clamp(e.z,-HALF+1,HALF-1);levelUpdate(e);
  if(e.zed)baseBlock(e);
  else if(e.fac!=='you')e.hp=Math.min(e.max,e.hp+dt*.4)}
 doorTick(dt);
 for(let i=crates.length-1;i>=0;i--){const c=crates[i];if(P.lv===0&&Math.abs(c.x-P.x)<1.8&&Math.abs(c.z-P.z)<1.8){const got=takeInto(P,c.inv,['meds','ammo','food','water','scrap']);
  if(got>0)log(`Picked up ${Math.round(got)} worth of supplies.`);if(wt(c.inv)<.05){crates.splice(i,1);crDirty=true}}}
 if(S.search){const s=S.search;if(roomAt(P.x,P.z,P.lv)!==s.s)S.search=null;else{s.t-=dt;if(s.t<=0){const got=takeInto(P,s.s.stock,['meds','ammo','food','water','scrap']);siteUpdate(s.s);s.s.known=true;S.today.looted+=got;log(got>0?`Searched the ${SITE[s.s.t].n.toLowerCase()}: ${Math.round(got)} worth. ${siteLeft(s.s)>=.5?Math.round(siteLeft(s.s))+' left, your pack is full.':'Nothing left.'}`:siteLeft(s.s)>=.5?'Your pack is full.':'Nothing useful here.');S.search=null}}}
 if(S.sleepFF&&!SLEEPT){S.sleepFF=false;S.speed=1;P.sleeping=false;log('Morning.')}
 voxTick(dt);
 S.cmpT=(S.cmpT||0)-dt;if(S.cmpT<=0){S.cmpT=2;ents=ents.filter(e=>!e.dead)}}
function player(dt){if(P.order)P.order=null;if(P.sleeping){P.mv=0;return}const fx=-Math.sin(yaw),fz=-Math.cos(yaw),rx=Math.cos(yaw),rz=-Math.sin(yaw);
 const f=(keys.KeyW?1:0)-(keys.KeyS?1:0),s=(keys.KeyD?1:0)-(keys.KeyA?1:0),sp=(keys.ShiftLeft||keys.ShiftRight?5.5:2.8)*(P.ene<15?.7:1)*(wt(P.inv)>carryCap(P)*.85?.85:1);
 const mx=f*fx+s*rx,mz=f*fz+s*rz,l=Math.hypot(mx,mz);if(l>0){P.x+=mx/l*sp*dt;P.z+=mz/l*sp*dt;P.mv=1;if(S.search)S.search=null}
 P.face=yaw+Math.PI;
 if(lmb&&P.cd<=0&&!anyUI()){
  if(P.ammo<=0){P.cd=.6;let best=null,bd=2.4;for(const e of hQuery(P.x,P.z,3)){if(e.dead||e===P||e.fac==='you'||e.lv!==P.lv)continue;const d=dist(e,P);if(d<bd&&((e.x-P.x)*fx+(e.z-P.z)*fz)>0){bd=d;best=e}}if(best)hurt(best,28,P);else{const wh=rayWall(P.x,P.z,fx,fz,1.7,P.lv,1.2,0);if(wh){const m=MATS[wh.p.mat].melee,d=m>=1?Math.round(m):Math.random()<m?1:0;for(let k=-1;k<=1;k++)damageCell(wh.p,wh.c+k,wh.r,d,-fx,-fz);damageCell(wh.p,wh.c,wh.r+1,d,-fx,-fz);bang(.3)}}return}
  const WS=WEAP.of(P);if(!WEAP.canFire(P,WS))return;P.cd=WS.cd;P.ammo--;P.mag--;WEAP.muzzle(P);
  // aim at what the crosshair points at: march the camera ray to the first target/ground, then fire from the muzzle toward that point
  const my=1.5+P.y;let sl=(.1-.7*pitch)/10,afx=fx,afz=fz;
  let ox=P.x,oz=P.z,oy=1.5;
  if(S.mode==='tps'&&S.fp){cam.updateMatrixWorld();const cd=cam.getWorldDirection(new THREE.Vector3()),hl=Math.hypot(cd.x,cd.z)||1e-3,ads=FPG.ads||0,sp=(.012*(1-ads*.8)+(P.mv?.012:0))*WS.spr/2,rr=()=>(Math.random()-.5)*2*sp;
   const dx=cd.x+rr(),dy=cd.y+rr(),dz=cd.z+rr(),dl=Math.hypot(dx,dz);ox=cam.position.x;oz=cam.position.z;oy=cam.position.y;afx=dx/dl;afz=dz/dl;sl=dy/dl;
   fpgunFire();pitch=clamp(pitch-.012*(1-ads*.4),-.5,.7);yaw+=(Math.random()-.5)*.006}
  else if(S.mode==='tps'){cam.updateMatrixWorld();const o=cam.position,cd=cam.getWorldDirection(new THREE.Vector3());let tx=o.x+cd.x*60,ty=o.y+cd.y*60,tz=o.z+cd.z*60;
   for(let t=2;t<=60;t+=1){const x=o.x+cd.x*t,y=o.y+cd.y*t,z=o.z+cd.z*t;if(y<=0){tx=x;ty=0;tz=z;break}
    if(t%2===0){let hit=false;for(const e of hQuery(x,z,1.6)){if(e.dead||e===P||e.fac==='you'||e.lv!==P.lv)continue;if(Math.hypot(e.x-x,e.z-z)<.8&&y>(e.y||0)&&y<(e.y||0)+2.1){hit=true;break}}if(hit){tx=x;ty=y;tz=z;break}}}
   const hx=tx-P.x,hz=tz-P.z,hl=Math.hypot(hx,hz);if(hl>1.2){afx=hx/hl;afz=hz/hl;sl=(ty-my)/hl}}
  const a0x=afx,a0z=afz,s0=sl;for(let pi=0;pi<WS.pel;pi++){if(WS.pel>1){const r=WS.spr*Math.PI/180,an=(Math.random()-.5)*2*r,c=Math.cos(an),sn=Math.sin(an);afx=a0x*c-a0z*sn;afz=a0x*sn+a0z*c;sl=s0+(Math.random()-.5)*2*r}
  let best=null,ba=Math.min(46,WS.rng);const fpm=S.fp&&S.mode==='tps';for(const e of hQuery(ox+afx*23,oz+afz*23,26)){if(e.dead||e===P||e.fac==='you')continue;const dx=e.x-ox,dz=e.z-oz,al=dx*afx+dz*afz;if(al<=0||al>ba)continue;const w=fpm?.45+al*.004:.9+al*.025,yy=oy+sl*al-(e.y||0);if(Math.abs(dx*afz-dz*afx)<w&&e.lv===P.lv&&(!fpm||(yy>-.1&&yy<2.1))){ba=al;best=e}}
  if(!pi){bang(.9*WS.loud);if(WS.loud>.5)alertZ(P)}const sh=shootRay(ox,oz,afx,afz,best?ba:Math.min(44,WS.rng),P.lv,oy,sl,10);
  if(sh.pow<=0)tracer(P,{x:ox+afx*sh.d,z:oz+afz*sh.d},0xfff0b0);else if(best){tracer(P,best,0xfff0b0);if(Math.random()<.9)hurt(best,Math.round(WS.dmg*sh.pow/10),P)}else tracer(P,{x:ox+afx*40,z:oz+afz*40},0xfff0b0)}}}

