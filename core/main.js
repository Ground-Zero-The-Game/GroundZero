'use strict';
/* ================= camera, light, HUD ================= */
const dayC=new THREE.Color(0xb4c0c8),duskC=new THREE.Color(0xe89058),nightC=new THREE.Color(0x0a0f1a),tc=new THREE.Color();
const haulGeo=new THREE.BufferGeometry();haulGeo.setAttribute('position',new THREE.BufferAttribute(new Float32Array(600*6),3));haulGeo.setAttribute('color',new THREE.BufferAttribute(new Float32Array(600*6),3));
const haulLines=new THREE.LineSegments(haulGeo,new THREE.LineBasicMaterial({vertexColors:true,transparent:true,opacity:.8}));haulLines.frustumCulled=false;scene.add(haulLines);
function camUpdate(dt){
 if(S.mode==='tps'){const fx=-Math.sin(yaw),fz=-Math.cos(yaw),rx=Math.cos(yaw),rz=-Math.sin(yaw);
  if(S.fp){cam.position.set(P.x+fx*.3,1.7+P.y,P.z+fz*.3);cam.lookAt(P.x+fx*10,1.7+P.y-pitch*10,P.z+fz*10)}
  else{const inB=SET.autoView&&(P.lv>0||houseAt(P.x,P.z));S.inT=(S.inT||0)+((inB?1:0)-(S.inT||0))*Math.min(1,dt*5);const u=S.inT;
   let k=6.8;if(u<.5)while(k>1.5&&solid(P.x-fx*k+rx*1.2,P.z-fz*k+rz*1.2))k-=.5;
   const ox=P.x-fx*k+rx*1.2,oz=P.z-fz*k+rz*1.2,oy=2.9+pitch*4,ix=P.x-fx*4.5,iz=P.z-fz*4.5,iy=10.5+pitch*3;
   cam.position.set(ox+(ix-ox)*u,P.y+oy+(iy-oy)*u,oz+(iz-oz)*u);
   const lx=P.x+fx*10+rx*1.1,lz=P.z+fz*10+rz*1.1,ly=1.6-pitch*7,jx=P.x+fx*3,jz=P.z+fz*3;cam.lookAt(lx+(jx-lx)*u,P.y+ly*(1-u),lz+(jz-lz)*u)}}
 else{const sp=RC.h*1.1*dt;if(!anyUI()){if(keys.KeyW)RC.z-=sp;if(keys.KeyS)RC.z+=sp;if(keys.KeyA)RC.x-=sp;if(keys.KeyD)RC.x+=sp}if(!anyUI()&&(keys.KeyW||keys.KeyS||keys.KeyA||keys.KeyD)||pan)RC.man=performance.now();
  // follow the selected squad when zoomed in: only pulls once they near the edge of the view, so it stays subtle; panning by hand pauses it
  if(SET.follow&&RC.h<=120&&performance.now()-(RC.man||0)>1200){const m=sel.filter(e=>!e.dead);if(m.length){let cx=0,cz=0;for(const e of m){cx+=e.x;cz+=e.z}cx/=m.length;cz/=m.length;
   const dx=cx-RC.x,dz=cz-RC.z,d=Math.hypot(dx,dz),dead=RC.h*.18;if(d>dead&&d<RC.h*1.4){const k=1-Math.exp(-dt*3),pull=(d-dead)*k/d;RC.x+=dx*pull;RC.z+=dz*pull}}}
  RC.x=clamp(RC.x,-HALF,HALF);RC.z=clamp(RC.z,-HALF,HALF+60);
  cam.position.set(RC.x,RC.h,RC.z+RC.h*.55);cam.lookAt(RC.x,0,RC.z)}
 const t=S.time,k=clamp(Math.sin((t-.25)*6.283)*1.5+.3,0,1),dusk=clamp(1-Math.abs(Math.sin((t-.25)*6.283))*3,0,1)*(k>0?1:0);
 const nt=clamp(1-k*1.8,0,1);
 tc.copy(nightC).lerp(dayC,k).lerp(duskC,dusk*.6);scene.background.copy(tc);scene.fog.color.copy(tc).convertSRGBToLinear();ZC2.copy(ZNn).lerp(ZNd,k).lerp(ZNk,dusk*.55).convertSRGBToLinear();
 scene.fog.density=S.mode==='rts'?1.4/(RC.h*4+160):1.4/(150+k*200);
 sun.intensity=2.6*k+1.3*dusk+.35*nt;hemi.intensity=.1+.5*k+.12*nt;sun.color.copy(SUNC).lerp(SUNK,clamp(dusk,0,1)).lerp(MOONC,nt);hemi.color.copy(HSKY).lerp(HSKN,nt);hemi.groundColor.copy(HGND).lerp(HGNN,nt);
 VU.uNight.value=nt;
 const cx=S.mode==='rts'?RC.x:P.x,cz=S.mode==='rts'?RC.z:P.z,az=(t-.25)*6.283,el=clamp(Math.sin((t-.25)*6.283),.1,1)*1.05,ce=Math.cos(el)*130,mw=clamp((nt-.3)/.4,0,1);
 sun.position.set(cx+Math.cos(az)*ce*(1-mw)+mw*-60,8+Math.sin(el)*130*(1-mw)+mw*110,cz+(Math.sin(az)*ce*.55+18)*(1-mw)+mw*40);sun.target.position.set(cx,0,cz);
 SKYU.uHor.value.copy(scene.fog.color);SKYU.uZen.value.copy(ZC2);SKYU.uNight.value=nt;SKYU.uDay.value=clamp(k*1.4,0,1);SKYU.uT.value=performance.now()/1000;SKYU.uSunC.value.copy(sun.color);
 SKYU.uSun.value.copy(sun.position).sub(sun.target.position).normalize();
 POST.mCo.uniforms.uExp.value=1.2+nt*1.1;POST.mCo.uniforms.uNight.value=nt;POST.mCo.uniforms.uSat.value=1.12-nt*.3;POST.haze=dusk*.5;
 const fx=-Math.sin(yaw),fz=-Math.cos(yaw);flash.intensity=(1-k)*2.2;flash.position.set(P.x,1.8+P.y,P.z);flash.target.position.set(P.x+fx*12,P.y,P.z+fz*12);
 for(let i=marks.length-1;i>=0;i--){const m=marks[i];m.t-=dt;m.m.material.opacity=m.t;m.m.scale.setScalar(1.6-m.t*.6);if(m.t<=0){scene.remove(m.m);m.m.material.dispose();marks.splice(i,1)}}
 for(const e of ents){if(e.dead)continue;e.hit-=dt;gaitTick(e,dt)}}
const mm=$('mm').getContext('2d'),mmBg=document.createElement('canvas');mmBg.width=mmBg.height=300;
{const c=mmBg.getContext('2d'),k=300/(HALF*2);c.fillStyle='#2a2a26';c.fillRect(0,0,300,300);TER.paintMap(c,k);c.fillStyle='#55554d';for(const b of blds)if(!b.lv&&!b.door&&!b.win)c.fillRect((b.x-b.hw+HALF)*k,(b.z-b.hd+HALF)*k,b.hw*2*k,b.hd*2*k);
 for(const f of FL.slice(0,3)){const h=FAC[f].home;c.strokeStyle=FAC[f].css;c.lineWidth=2;c.beginPath();c.arc((h.x+HALF)*k,(h.z+HALF)*k,7,0,7);c.stroke()}}
let hudT=0,lineT=0,mmT=0,fpsN=0,fpsT=0,fps=0;const labels={};const tCol=new THREE.Color(),PV=new THREE.Vector3();
const txt=(id,v)=>{const el=$(id);if(el.textContent!==v)el.textContent=v};
const htm=(el,v)=>{if(typeof el==='string')el=$(el);if(el._h!==v){el._h=v;el.innerHTML=v}};
const show=(id,on,d='block')=>{const el=$(id),v=on?d:'none';if(el.style.display!==v)el.style.display=v};
function hud(dt){fpsN++;fpsT+=dt;if(fpsT>=1){fps=fpsN;fpsN=0;fpsT=0}
 if(S.flash>0||$('vig')._f){S.flash=Math.max(0,S.flash-dt);$('vig').style.opacity=S.flash;$('vig')._f=S.flash>0}
 for(const b of bases){let el=labels[b.id];if(!el){el=labels[b.id]=document.createElement('div');el.className='blabel';$('labels').appendChild(el)}
  PV.set(b.x,6.5,b.z).project(cam);const on=S.mode==='rts'&&PV.z<1&&!S.menu;el.style.display=on?'block':'none';if(on){el.style.left=(PV.x+1)/2*innerWidth+'px';el.style.top=(1-PV.y)/2*innerHeight+'px';htm(el,`${b.name} <span>${b.res.length}</span>`)}}
 lineT-=dt;if(lineT<=0){lineT=.25;const pa=haulGeo.attributes.position.array,ca=haulGeo.attributes.color.array;let n=0;
  if(S.mode==='rts')for(const e of COL){if(n>=600)break;let d=null,cl=0xb8a27a;const t=e.task,o=e.order;if(t)d=t.k==='haul'?(t.st==='to'?t.fr:t.to):(t.st==='back'?e.home:t.s);else if(o&&o.t==='loot')d=o.st==='home'?e.home:o.s;else if(o&&o.t==='goto')d=o.b;if(!d)continue;if(t&&t.k==='haul')cl=RI[t.r].c;
   tCol.setHex(cl);const q=n*6;pa[q]=e.x;pa[q+1]=.4;pa[q+2]=e.z;pa[q+3]=d.x;pa[q+4]=.4;pa[q+5]=d.z;ca[q]=tCol.r;ca[q+1]=tCol.g;ca[q+2]=tCol.b;ca[q+3]=tCol.r*.4;ca[q+4]=tCol.g*.4;ca[q+5]=tCol.b*.4;n++}
  haulGeo.setDrawRange(0,n*2);haulGeo.attributes.position.needsUpdate=haulGeo.attributes.color.needsUpdate=true}
 hudT-=dt;if(hudT>0)return;hudT=.25;
 const ui=anyUI();show('cross',S.mode==='tps'&&!S.menu&&!ui&&FPG.ads<.5);
 let pr='';if(S.mode==='tps'&&!S.menu&&!ui){if(S.search)pr=`Searching… ${Math.ceil(S.search.t)}s`;else{const n=nearestTalk();if(n)pr=`E · Talk to ${n.name}`;else{const s=nearSite();if(s){const nm=`${bName(s.B)} · ${['','2nd floor · ','3rd floor · '][s.lv]}${SITE[s.t].n}`;pr=siteLeft(s)>=.5?`${nm}<span>E · search</span>`:`${nm}<span>searched</span>`}else{const b=bases.find(b=>dist(b,P)<brad(b));if(b&&!P.mv)pr=`E · ${b.name}`;else if(!S.lockFail&&!locked())pr='Click to aim'}}}}
 show('prompt',!!pr);htm('prompt',pr);
 htm('day',`Day ${S.day}<span>${NIGHT?'Night':S.time<.35?'Morning':S.time<.62?'Afternoon':'Evening'}${S.pausedU?' · PAUSED':S.speed>1?' · '+S.speed+'x':''}</span>`);
 const tot=Z();bases.forEach(b=>RES.forEach(r=>tot[r]+=b.stock[r]));const src=bases.length?tot:P.inv;
 htm('stock',RES.map(r=>`<span title="${RI[r].n}"><i style="background:${RI[r].css}"></i>${r==='ammo'&&!bases.length?P.ammo:f0(src[r])}</span>`).join('')+(bases.length?'':'<span class="sm">in your pack</span>')+`<span title="Grenades (F)"><i style="background:#7a8a5a"></i>${P.gren||0} gren</span>`);
 const al=bases.flatMap(b=>b.alerts);if(P.hun<20)al.unshift('You are starving');if(P.thi<20)al.unshift('You are parched');if(P.ene<12)al.unshift('You need sleep');
 htm('alerts',al.slice(0,2).map(a=>`<div>${a}</div>`).join(''));
 show('mmw',SET.minimap,'');
 const md=S.mode==='rts'?`Command view${sel.length?' · '+sel.length+' selected':''}${RC.h<110?' · floor '+(S.viewL+1)+' (↑ ↓)':''} · Tab to go back`:S.pausedU?'Paused':'';show('mode',!!md);txt('mode',md);
 const dt2=$('detail');if(dt2.style.display!==(SET.detail?'block':'none'))dt2.style.display=SET.detail?'block':'none';if(SET.detail){const I=P.inv;
  htm(dt2,`<div class="f"><b>${P.name}</b><span>${fps} fps</span></div><div class="sm">Pack ${Math.round(wt(I))}/${carryCap(P)} · ${RES.filter(r=>r!=='ammo'&&I[r]>=1).map(r=>f0(I[r])+' '+r).join(', ')||'empty'}</div>
  <div class="f sm"><span>Food ${nbar(P.hun,ncol(P.hun))}</span><span>Water ${nbar(P.thi,ncol(P.thi))}</span></div><div class="f sm"><span>Sleep ${nbar(P.ene,ncol(P.ene))}</span><span>HP ${Math.round(P.hp)}</span></div>
  <div style="margin-top:6px">${FL.map(f=>`<div class="f"><span style="color:${FAC[f].css}">${FAC[f].name}</span><span class="sm">${status(f)}</span></div>`).join('')}</div><div class="sm" style="margin-top:4px">${COL.length} survivors · ${ents.filter(e=>!e.dead&&e.zed).length} dead walking</div>`)}
 if(!$('win').hidden&&(S.winT=(S.winT||0)+1)%3===0)renderWin(false);
 crewBar();
 mmT-=.25;if(mmT<=0&&SET.minimap){mmT=.5;const k=300/(HALF*2);mm.drawImage(mmBg,0,0);for(const B of houses){const any=B.rooms.some(s=>siteLeft(s)>=.5);mm.fillStyle=!B.known?'#4a4942':any?(!SITE[B.kind]?'#7d6f52':'#'+SITE[B.kind].col.toString(16).padStart(6,'0')):'#34342f';mm.fillRect((B.x-B.hw+HALF)*k,(B.z-B.hd+HALF)*k,B.hw*2*k,B.hd*2*k)}
  for(const b of bases){mm.fillStyle='#6fd36a';mm.fillRect((b.x+HALF)*k-5,(b.z+HALF)*k-5,10,10)}
  for(const e of ents){if(e.dead)continue;mm.fillStyle=e.zed?'#9b3a30':e.fac==='you'?(e.task&&e.task.k==='haul'?RI[e.task.r].css:FAC.you.css):FAC[e.fac].css;mm.fillRect((e.x+HALF)*k-1,(e.z+HALF)*k-1,e.zed?2:3,e.zed?2:3)}
  mm.fillStyle='#fff';mm.beginPath();mm.arc((P.x+HALF)*k,(P.z+HALF)*k,3.5,0,7);mm.fill();
  mm.strokeStyle='#fff';if(S.mode==='rts'){const w=RC.h*1.2*k,h=RC.h*.9*k;mm.strokeRect((RC.x+HALF)*k-w/2,(RC.z+HALF)*k-h/2,w,h)}else{mm.beginPath();mm.moveTo((P.x+HALF)*k,(P.z+HALF)*k);mm.lineTo((P.x-Math.sin(yaw)*20+HALF)*k,(P.z-Math.cos(yaw)*20+HALF)*k);mm.stroke()}}}
function crewBar(){const c=crew();htm('crew',c.map(e=>`<button data-c="${e.id}" class="${e===P?'on':''}"><b>${e===P&&e.name==='You'?'You':first(e)}${e.team?' · '+cap1(e.team):''}</b><span class="bar"><i style="width:${clamp(e.hp/e.max*100,0,100)}%;background:${ncol(e.hp/e.max*100)}"></i></span><small>${e===P?`${e.ammo} ammo${P.ammo<=0?' · melee':''}`:e.order&&e.order.t==='loot'?'Looting':e.status||JOBS[e.job]}</small></button>`).join(''))}
$('crew').addEventListener('pointerdown',ev=>{const el=ev.target.closest('[data-c]');if(!el)return;const e=ents.find(x=>x.id==el.dataset.c);if(!e||e.dead)return;ev.preventDefault();
 if(S.mode==='rts'){RC.x=e.x;RC.z=e.z;if(S.lastCrew===e&&performance.now()-S.lastCrewT<500&&e!==P){possess(e);toggleMode();return}S.lastCrew=e;S.lastCrewT=performance.now();sel.forEach(x=>x.sel=false);sel=[e];e.sel=true}
 else if(e!==P){possess(e);log(`You are now ${e.name}.`,'#6fd36a')}});

/* ================= scenarios ================= */
P=spawn(false,'you',0,0);P.name='You';initCol(P);P.crew=true;P.trait='Tough';P.max=P.hp=120;P.ammo=60;P.amax=150;P.gren=4;P.hun=P.thi=80;P.ene=90;P.inv.food=4;P.inv.water=4;P.inv.scrap=12;P.inv.meds=1;COL.push(P);
[[8,6],[-9,4],[4,-12]].forEach(([x,z])=>spawn(false,'drifters',x,z,{t:'wander',r:8}));
for(const f of FL.slice(0,3)){const h=FAC[f].home;for(let i=0;i<7;i++){const p=freePt(h.x,h.z,10);spawn(false,f,p.x,p.z)}}
for(let i=0;i<10;i++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);spawn(false,'drifters',p.x,p.z,{t:'wander',r:30})}
for(const B of houses){if(Math.hypot(B.x,B.z)<60||Math.random()>.35)continue;const n=B.kind==='house'?1+(Math.random()<.4)+(B.nf>1?1:0):2+Math.floor(Math.random()*(B.kind==='apartment'?5:3));for(let i=0;i<n;i++){const r=pick(B.rooms),z=spawn(true,'z',r.x+R(-1,1),r.z+R(-1,1));z.lv=r.lv;z.y=r.lv*FH;z.B=B;z.home={x:r.x,z:r.z,lv:r.lv};z.wr=1.5}}
for(let i=0;i<55;i++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(Math.hypot(p.x,p.z)>45)spawn(true,'z',p.x,p.z)}
function lateGame(){
 const cand=[];for(let i=1;i<10;i++)for(let j=1;j<10;j++){const x=-HALF+i*CELL,z=-HALF+j*CELL;if(Math.hypot(x,z)<150&&!blocked(x,z,12)&&clearSpot(x,z))cand.push({x,z})}
 cand.sort((a,b)=>Math.hypot(a.x,a.z)-Math.hypot(b.x,b.z));const spots=[];for(const c of cand)if(spots.length<4&&spots.every(s=>dist(s,c)>=60))spots.push(c);
 const PLAN=[['storage','beds','beds','workshop','infirmary','tower','storage','beds'],['garden','garden','well','well','beds','storage','beds','tower'],['garden','well','beds','beds','tower','garden','well','storage'],['workshop','storage','beds','beds','well','garden','tower','infirmary']];
 const JB=[{guard:3,craft:2,medic:1,haul:3,build:1},{farm:5,water:3,guard:2,haul:1,build:1},{farm:3,water:2,guard:2,scav:2,build:1},{scav:4,craft:2,guard:2,haul:2,farm:1}];
 const STK=[{food:70,water:60,scrap:90,ammo:600,meds:14},{food:110,water:90,scrap:25,ammo:150,meds:4},{food:60,water:70,scrap:30,ammo:160,meds:4},{food:40,water:40,scrap:120,ammo:400,meds:8}];
 for(const e of ents)if(!e.dead&&e.fac==='drifters'&&Math.hypot(e.x,e.z)<20)e.dead=true;
 const bs=spots.map((sp,i)=>{const b=newBase(sp.x,sp.z);b.lvl=3;b.wall=null;buildBase(b);for(const t of PLAN[i]){const f=placeFac(b,t,true);if(f){f.built=true;f.prog=FT[t].work;f.paid=FT[t].cost}}recap(b);Object.assign(b.stock,STK[i]);b.morale=70;return b});
 bs[2].scavPri='scrap';
 const mk=(b,x,z)=>{const e=spawn(false,'you',x,z);if(NAMES.slice(0,5).includes(first(e)))e.name=pick(NAMES.slice(5))+' '+e.name.split(' ')[1];initCol(e);e.home=b;e.ammo=40;e.hun=R(60,90);e.thi=R(60,90);e.ene=R(60,90);for(const sk in e.sk)e.sk[sk]+=R(0,2);COL.push(e);return e};
 bs.forEach((b,i)=>{for(const[job,n]of Object.entries(JB[i]))for(let k=0;k<n;k++){const p=freePt(b.x,b.z,6);mk(b,p.x,p.z).job=job}});
 // the crew: five named fighters with you at Home Base
 ['Zed','Mara','Dex','Rosa','Jonah'].forEach((nm,i)=>{const p=freePt(bs[0].x+3,bs[0].z+3,5);const e=mk(bs[0],p.x,p.z);e.name=nm+' '+'KRTVS'[i]+'.';e.crew=true;e.job='follow';for(const sk in e.sk)e.sk[sk]+=1});
 // Team Alpha: the Home Base haulers. Team Bravo: the FOB Charlie scavengers.
 COL.filter(e=>e.home===bs[0]&&e.job==='haul').forEach(e=>e.team='alpha');COL.filter(e=>e.home===bs[3]&&e.job==='scav').forEach(e=>e.team='bravo');
 P.x=bs[0].x+3;P.z=bs[0].z+3;P.home=bs[0];P.ammo=150;P.gren=12;P.inv={food:4,water:4,scrap:10,ammo:0,meds:3};
 for(const s of sites){const d=Math.min(...bs.map(b=>dist(b,s)));if(d<90){s.known=true;if(Math.random()<.6)for(const r of RES)s.stock[r]=Math.floor(s.stock[r]*R(0,.35));siteUpdate(s)}}
 S.day=8;S.time=.3;FAC.wardens.rep=45;FAC.scrappers.rep=30;FAC.drifters.rep=10;S.kills=412;
 for(const b of bs){b.res=COL.filter(e=>e.home===b);computeTargets(b)}
 $('log').innerHTML='';LOGALL.length=0;
 log('Day 8. Your crew is with you at Home Base. Hold R and talk to them.','#6fd36a');
 log('Try “Zed, on me” or “Team Alpha, logistic runs from home base to FOB Alpha”.')}
log('Signposts mark buildings worth searching. Walk up and press E.');log('Three drifters are nearby. Recruit them with E. B founds a base.');
function begin(){$('start').style.display='none';S.menu=false;initAudio();lockMouse();RUN.blur=false;resume()}
$('go').addEventListener('click',begin);
$('late').addEventListener('click',()=>{lateGame();begin()});
addEventListener('resize',()=>{ren.setSize(innerWidth,innerHeight);cam.aspect=innerWidth/innerHeight;cam.updateProjectionMatrix();if(SET.post&&POST.ok)POST.size();redraw()});
let last=performance.now();
function step(dt){if(S.menu||S.pausedU||S.talk||!$('menu').hidden)return;const total=dt*S.speed,n=Math.max(1,Math.ceil(total/.05-1e-9));for(let i=0;i<n;i++)update(total/n)}
S.fp=SET.fp;applyFacColour();
function frame(dt){step(dt);hmTick();camUpdate(dt);fpgunUpdate(dt);voxFrame(dt);cutaway();drawOpenings();drawEnts(dt);drawCrates();drawBases();TERR.update(dt);LOG.update(dt);drawTracers(dt);ren.info.reset();if(SET.post&&POST.ok)POST.render(dt);else{ren.setRenderTarget(null);ren.render(scene,cam)}hud(dt)}
function loop(now){RUN.raf=0;const go=wantLoop();if(!go&&!RUN.need){RUN.prev=0;RUN.lastDraw=0;return}
 if(go)RUN.raf=requestAnimationFrame(loop);
 const iv=SET.cap?1000/SET.cap:0,d=RUN.prev?Math.min(250,now-RUN.prev):iv;RUN.prev=now;
 if(go&&iv&&!RUN.need){RUN.acc+=d;if(RUN.acc<iv-1.5)return;RUN.acc=Math.min(RUN.acc-iv,iv)}
 RUN.need=false;const dt=Math.min(.05,(now-last)/1000);last=now;frame(dt);if(go)adapt(now);else{RUN.prev=0;RUN.lastDraw=0}}
function wantLoop(){return !RUN.hid&&!RUN.off&&!S.menu&&!(RUN.blur&&SET.bgPause)&&MENU.hidden}
const MENU=$('menu');
function kick(){if(!RUN.raf)RUN.raf=requestAnimationFrame(loop)}
function redraw(){RUN.need=true;kick()}
function resume(){if(!wantLoop())return;RUN.prev=0;RUN.lastDraw=0;RUN.acc=0;kick();if(AC&&AC.state==='suspended')AC.resume()}
function sleepAll(){if(AC&&AC.state==='running')AC.suspend()}
const PZ=document.createElement('div');PZ.id='pz';PZ.hidden=true;PZ.innerHTML='<div><b>Paused</b><span>The game stops while another window or tab is in front, so it never slows your computer down. Click to carry on.</span></div>';document.body.appendChild(PZ);
addEventListener('blur',()=>{RUN.blur=true;if(SET.bgPause&&!S.menu){PZ.hidden=false;sleepAll()}});
addEventListener('focus',()=>{RUN.blur=false;PZ.hidden=true;resume()});
document.addEventListener('visibilitychange',()=>{RUN.hid=document.hidden;if(RUN.hid)sleepAll();else resume()});
PZ.addEventListener('pointerdown',ev=>{ev.preventDefault();ev.stopPropagation();RUN.blur=false;PZ.hidden=true;try{window.focus()}catch(e){}resume();if(S.mode==='tps'&&$('menu').hidden&&!S.menu)lockMouse()});
if('IntersectionObserver'in window)new IntersectionObserver(es=>{const e=es[es.length-1];RUN.off=!(e.isIntersecting||e.intersectionRatio>0);if(!RUN.off)resume()}).observe(cvs);
kick();
if(location.hash==='#debug')window.__H={HM,FPG,set rmb(v){rmb=v},MATS,collapse,shootRay,floorOK,RUB,settle,WPAL,aim(y,p){yaw=y;pitch=p},set lmb(v){lmb=v},PCS,CHK,DB,GRN,explode,throwGren,damageCell,rayWall,batter,voxTick,pieceCols,spawn,doors,wins,stairs,MODELS,astar,houseAt,stairFor,PORT,get badStairs(){return badStairs},get movedSites(){return movedSites},get lostSites(){return lostSites},NG,GN,GN2,cX,cZ,cIdx,solid,levelUpdate,CUTU,LOGALL,S,get P(){return P},get ents(){return ents},COL,bases,sites,houses,roomAt,FAC,newBase,placeFac,buildBase,BLD,update,residents,initCol,setFac,openWin,computeTargets,toggleMode,runCommand,lateGame,frame,setSel:a=>{sel=a},ren,SET,POST,sun,hemi,scene,cam,SKYU,VU,LAMPS,lmSplat,HUM,CORPSES,RUN,applyQuality,setScale,POLY};
