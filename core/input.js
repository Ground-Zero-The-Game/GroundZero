'use strict';
/* ================= input ================= */
const keys={};let yaw=Math.PI,pitch=.12,rmb=false,lmb=false,drag=null;
const RC={x:0,z:0,h:58};
const anyUI=()=>!!S.talk||!$('win').hidden||!$('menu').hidden||cmd.classList.contains('show');
addEventListener('keydown',ev=>{if(S.menu||ev.target===cmdi)return;
 if(['Space','Tab','ArrowUp','ArrowDown'].includes(ev.code)&&!(ev.target&&ev.target.tagName==='SELECT'))ev.preventDefault();
 if(ev.code==='KeyR'){if(!ev.repeat)micStart();return}
 keys[ev.code]=true;
 if(ev.code==='Escape'){if(cmd.classList.contains('show'))return closeCmd();if(S.talk)return closeTalk();if(!$('win').hidden)return closeWin();toggleMenu();return}
 if(!$('menu').hidden)return;
 if(ev.code==='Enter'){openCmd();return}
 if(ev.code==='Space'){S.pausedU=!S.pausedU;return}
 if(ev.code==='Digit1')S.speed=1;if(ev.code==='Digit2')S.speed=2;if(ev.code==='Digit3')S.speed=4;
 if(ev.code==='KeyI'){SET.detail=!SET.detail;saveSet()}if(ev.code==='KeyN'){SET.minimap=!SET.minimap;saveSet()}
 if(ev.code==='KeyM'){if($('win').hidden)openWin(nearestBase(),'stock');else closeWin();return}
 if(ev.code==='KeyL'){if($('win').hidden||W.tab!=='net')openWin(null,'net');else closeWin();return}
 if(S.talk)return;
 if(ev.code==='KeyG'){cycleCrew();return}
 if(ev.code==='Tab'){toggleMode();return}
 if(S.mode==='tps'){if(ev.code==='KeyF')throwGren();if(ev.code==='KeyE')interact();if(ev.code==='KeyB')foundBase();if(ev.code==='KeyV'){S.fp=!S.fp;SET.fp=S.fp;saveSet()}if(ev.code==='KeyT')rally()}
 else{if(ev.code==='KeyQ'){sel.forEach(e=>e.sel=false);sel=COL.slice();sel.forEach(e=>e.sel=true)}
  if(ev.code==='KeyF')sel.forEach(e=>{if(e!==P){clearFor(e);e.job='follow'}});if(ev.code==='KeyH')sel.forEach(e=>e.order={t:'hold',x:e.x,z:e.z,lv:e.lv});
  if(ev.code==='KeyJ')sel.forEach(e=>{if(e!==P)e.order=null});
  if(ev.code==='KeyK')sel.forEach(e=>{if(e!==P)e.crew=!e.crew});
  if(ev.code==='ArrowUp'||ev.code==='PageUp')S.viewL=Math.min(NL-1,S.viewL+1);if(ev.code==='ArrowDown'||ev.code==='PageDown')S.viewL=Math.max(0,S.viewL-1);
  if(ev.code==='KeyC'&&sel.length===1){const n=sel[0];if(n!==P)possess(n);toggleMode()}}});
addEventListener('keyup',ev=>{keys[ev.code]=false;if(ev.code==='KeyR')micStop()});
addEventListener('blur',()=>{for(const k in keys)keys[k]=false;lmb=rmb=false});
const bName=B=>B.kind==='house'||B.kind==='apartment'?B.model:BK[B.kind].n;
const nearestBase=()=>bases.length?bases.slice().sort((a,b)=>dist(a,P)-dist(b,P))[0]:null;
const crew=()=>COL.filter(e=>e.crew||e===P).sort((a,b)=>a.id-b.id);
function cycleCrew(){const c=crew();if(c.length<2)return log('Your crew is just you. Mark people as crew in the ledger, or with K in the command view.');const n=c[(c.indexOf(P)+1)%c.length];possess(n);log(`You are now ${n.name}.`,'#6fd36a')}
function toggleMode(){if(S.mode==='tps'){S.mode='rts';RC.x=P.x;RC.z=P.z;S.viewL=P.lv||0;P.order={t:'hold',x:P.x,z:P.z,lv:P.lv};unlock()}
 else{S.mode='tps';P.order=null;sel.forEach(e=>e.sel=false);sel=[]}}
function toggleMenu(){const m=$('menu');m.hidden=!m.hidden;if(!m.hidden){unlock();renderSets()}else resume()}
$('resume').addEventListener('click',()=>{$('menu').hidden=true;resume()});
const FCOLS=[0x6fd36a,0x3fc7c0,0x9a6fe0,0xe06fb0,0xe0d24a,0xe8e8e8];
function applyFacColour(){FAC.you.col=SET.fcol;FAC.you.css='#'+SET.fcol.toString(16).padStart(6,'0');for(const e of ents)if(e.fac==='you')e.col=SET.fcol}
const QN={auto:'Auto',low:'Low',med:'Medium',high:'High'};
function renderSets(){const L={shadows:'Shadows',bgPause:'Pause when in the background',detail:'Detail panel (I)',minimap:'Minimap (N)',voice:'Spoken replies',autoView:'Bird’s-eye view inside buildings (third person)',follow:'Command view follows the selected squad when zoomed in'};
 const fps=Math.round(1000/Math.max(1,RUN.ft));
 $('sets').innerHTML=`<button class="mini on" data-q="1">Quality: ${QN[SET.q]||'Auto'}${SET.q==='auto'?' ('+QN[RUN.pre]+')':''}</button><button class="mini on" data-cap="1">Frame cap: ${SET.cap?SET.cap+' fps':'off'}</button><button class="mini on" data-fp="1">Start in: ${SET.fp?'First person':'Third person'} (V)</button><span class="sm" style="align-self:center">Colony colour:</span>`+FCOLS.map(c=>`<button class="mini ${SET.fcol===c?'on':''}" data-fc="${c}" style="border-left:14px solid #${c.toString(16).padStart(6,'0')}">${SET.fcol===c?'●':'○'}</button>`).join('')+
  Object.keys(L).map(k=>`<button class="mini ${SET[k]?'on':''}" data-set="${k}">${L[k]}: ${SET[k]?'on':'off'}</button>`).join('')+`<span class="sm" style="align-self:center">About ${fps} fps at ${Math.round(RUN.scale*100)}% resolution. Auto lowers the resolution by itself when frames run long.</span>`}
$('sets').addEventListener('click',ev=>{const b=ev.target.closest('button');if(!b)return;
 if(b.dataset.fp){SET.fp=!SET.fp;S.fp=SET.fp;saveSet();renderSets();return}
 if(b.dataset.fc){SET.fcol=+b.dataset.fc;saveSet();applyFacColour();renderSets();return}
 if(b.dataset.q){const o=['auto','low','med','high'];SET.q=o[(o.indexOf(SET.q)+1)%o.length];if(SET.q==='auto')RUN.pre='med';RUN.scale=1;RUN.bad=9;saveSet();applyQuality();renderSets();return}
 if(b.dataset.cap){const o=[60,30,0];SET.cap=o[(o.indexOf(SET.cap)+1)%o.length];saveSet();renderSets();return}
 const k=b.dataset.set;if(!k)return;SET[k]=!SET[k];saveSet();if(k==='shadows')applyQuality();renderSets()});
function rally(){const g=COL.filter(e=>e!==P&&(e.job==='follow'||e.order)&&dist(e,P)<45);if(!g.length)return log('Nobody nearby to rally.');
 if(g.some(e=>!e.order)){g.forEach(e=>e.order={t:'hold',x:e.x,z:e.z,lv:e.lv});log(`${g.length} holding position.`)}else{g.forEach(e=>e.order=null);log(`${g.length} following you.`)}}
function nearSite(){return roomAt(P.x,P.z,P.lv)}
function interact(){const n=nearestTalk();if(n)return openTalk(n);const s=nearSite();if(s){if(siteLeft(s)<.5)return log(`This ${SITE[s.t].n.toLowerCase()} is already picked clean.`);S.search={s,t:2.2};return}
 const b=bases.find(b=>dist(b,P)<brad(b));if(b)openWin(b,'stock')}
function nearestTalk(){let best=null,bd=3.2;for(const e of hQuery(P.x,P.z,3.2))if(!e.dead&&!e.zed&&e.fac!=='you'&&!hostile(e,P)){const d=dist(e,P);if(d<bd){bd=d;best=e}}return best}
function groundAt(cx,cy){const v=new THREE.Vector3(cx/innerWidth*2-1,-cy/innerHeight*2+1,.5).unproject(cam).sub(cam.position).normalize();const t=-cam.position.y/v.y;return{x:cam.position.x+v.x*t,z:cam.position.z+v.z*t}}
const ray=new THREE.Ray(),BB=new THREE.Box3(),HIT=new THREE.Vector3();
function siteAtScreen(cx,cy){ray.origin.copy(cam.position);ray.direction.set(cx/innerWidth*2-1,-cy/innerHeight*2+1,.5).unproject(cam).sub(cam.position).normalize();
 let best=null,bd=1e9;for(const s of sites){if(cutHid(s.B,s.lv))continue;BB.min.set(s.b.x-s.b.hw,s.b.y0,s.b.z-s.b.hd);BB.max.set(s.b.x+s.b.hw,s.b.y1,s.b.z+s.b.hd);if(ray.intersectBox(BB,HIT)){const d=HIT.distanceTo(cam.position);if(d<bd){bd=d;best=s}}}
 if(best)return best;const p=groundAt(cx,cy);return sites.find(s=>dist(s,p)<3)}
cvs.addEventListener('contextmenu',e=>e.preventDefault());
cvs.addEventListener('mousedown',ev=>{if(S.menu)return;if(cmd.classList.contains('show')&&!talking)closeCmd();
 if(S.mode==='tps'){if(anyUI())return;if(ev.button===2)rmb=true;if(ev.button===0){if(!locked()&&!S.lockFail){lockMouse();return}lmb=true}}
 else{if(ev.button===1){ev.preventDefault();const g=groundAt(ev.clientX,ev.clientY);pan={gx:g.x,gz:g.z};return}if(ev.button===0)drag={x:ev.clientX,y:ev.clientY,x2:ev.clientX,y2:ev.clientY};if(ev.button===2&&!hmPress(ev))command(groundAt(ev.clientX,ev.clientY),ev)}});
let pan=null;addEventListener('mouseup',ev=>{if(ev.button===2)hmRelease(ev);if(ev.button===1)pan=null;if(ev.button===2)rmb=false;if(ev.button===0)lmb=false;
 if(drag&&ev.button===0){const d=drag;drag=null;$('box').style.display='none';if(!ev.shiftKey){sel.forEach(e=>e.sel=false);sel=[]}
  if(Math.abs(d.x2-d.x)+Math.abs(d.y2-d.y)<6){const p=groundAt(d.x,d.y);let best=null,bd=2.5;for(const e of COL){const k=dist(e,p);if(k<bd){bd=k;best=e}}
   if(best){if(!sel.includes(best))sel.push(best)}else{const b=bases.find(b=>dist(b,p)<6);if(b)openWin(b,'stock')}}
  else{const x1=Math.min(d.x,d.x2),x2=Math.max(d.x,d.x2),y1=Math.min(d.y,d.y2),y2=Math.max(d.y,d.y2),v=new THREE.Vector3();
   for(const e of COL){v.set(e.x,1,e.z).project(cam);const sx=(v.x+1)/2*innerWidth,sy=(1-v.y)/2*innerHeight;if(sx>=x1&&sx<=x2&&sy>=y1&&sy<=y2&&!sel.includes(e))sel.push(e)}}
  sel.forEach(e=>e.sel=true)}});
addEventListener('mousemove',ev=>{S.mx=ev.clientX;S.my=ev.clientY;if(pan&&S.mode==='rts'){const g=groundAt(ev.clientX,ev.clientY);RC.x=clamp(RC.x+pan.gx-g.x,-HALF,HALF);RC.z=clamp(RC.z+pan.gz-g.z,-HALF,HALF+60);cam.position.set(RC.x,RC.h,RC.z+RC.h*.55);cam.lookAt(RC.x,0,RC.z);cam.updateMatrixWorld();}
 if(S.mode==='tps'&&(locked()||rmb)&&!anyUI()){yaw-=ev.movementX*.0026;pitch=clamp(pitch+ev.movementY*.002,-.5,.7)}
 if(drag){drag.x2=ev.clientX;drag.y2=ev.clientY;const b=$('box').style;b.display='block';b.left=Math.min(drag.x,drag.x2)+'px';b.top=Math.min(drag.y,drag.y2)+'px';b.width=Math.abs(drag.x2-drag.x)+'px';b.height=Math.abs(drag.y2-drag.y)+'px'}});
cvs.addEventListener('wheel',ev=>{if(S.mode==='rts'){RC.h=clamp(RC.h*(ev.deltaY>0?1.12:.89),20,260);ev.preventDefault()}},{passive:false});
$('mm').addEventListener('mousedown',ev=>{const r=ev.target.getBoundingClientRect(),x=((ev.clientX-r.left)/r.width-.5)*HALF*2,z=((ev.clientY-r.top)/r.height-.5)*HALF*2;
 if(S.mode==='rts'){if(ev.button===2&&sel.length)command({x,z});else{RC.x=x;RC.z=z;RC.man=performance.now()}}});
$('mm').addEventListener('contextmenu',e=>e.preventDefault());
const marks=[];
function marker(p,col){const m=new THREE.Mesh(IR.geometry,new THREE.MeshBasicMaterial({color:col,side:THREE.DoubleSide,transparent:true}));m.rotation.x=-Math.PI/2;m.position.set(p.x,.12,p.z);m.scale.setScalar(1.6);scene.add(m);marks.push({m,t:.8})}
function command(p,ev){if(!sel.length)return;
 const st=ev&&siteAtScreen(ev.clientX,ev.clientY);
 if(st){if(siteLeft(st)<.5&&!st.B.rooms.some(x=>siteLeft(x)>=.5))return log(`That ${BK[st.B.kind].n.toLowerCase()} is picked clean.`);
  const rest=st.B.rooms.filter(x=>x!==st&&siteLeft(x)>=.5).sort((a,b)=>dist(a,st)-dist(b,st));
  sel.forEach(e=>{cancelTask(e);if(ev.shiftKey&&e.order&&e.order.t==='loot')(e.oq=e.oq||[]).push(st,...rest);else{e.oq=rest.slice();e.order={t:'loot',s:st}}});marker(st,0xd8b25a);log(`Looting the ${BK[st.B.kind].n.toLowerCase()}, ${rest.length+1} rooms.`);return}
 let tg=null,bd=3;for(const e of hQuery(p.x,p.z,3))if(!e.dead&&e.fac!=='you'){const d=dist(e,p);if(d<bd&&(e.zed||hostile(e,P))){bd=d;tg=e}}
 if(tg){sel.forEach(e=>e.order={t:'attack',tg});marker(tg,0xe0573f);return}
 const b=bases.find(b=>dist(b,p)<brad(b));if(b){const m=sel.filter(e=>e!==P);m.forEach(e=>{e.order=null;if(e.home!==b){cancelTask(e);e.facRef=null;e.home=b}if(e.job==='follow')e.job='idle'});log(`${m.length} moved into ${b.name}.`,'#6fd36a');marker(b,0x6fd36a);return}
 const c=Math.ceil(Math.sqrt(sel.length));sel.forEach((e,i)=>e.order={t:'move',x:p.x+(i%c-(c-1)/2)*1.9,z:p.z+(Math.floor(i/c)-(c-1)/2)*1.9});marker(p,0x6fd36a)}

/* ================= talk ================= */
function openTalk(e){S.talk=e;unlock();renderTalk();$('dlg').hidden=false}
function renderTalk(){const e=S.talk,F=FAC[e.fac],sc=Math.round(F.rep+e.trust),ok=sc>=F.need,full=COL.length>=recruitCap(),I=P.inv;
 const line=e.fac==='drifters'?(I.food>=2?"Been days since I ate. Feed me and I'll watch your back.":'Got nothing to eat, have you?'):!ok&&sc<F.need-30?"Keep walking, stranger.":!ok?"Maybe. Show us what you're worth.":"You've done right by us. I'd walk with you.";
 const costOk=e.fac==='drifters'?I.food>=2:e.fac==='scrappers'?I.scrap>=4:true;
 const trade=e.fac==='scrappers'&&F.rep>=0?`<div class="sub" style="margin-top:10px">Trade from your pack</div><div class="acts"><button data-a="t1" ${I.scrap>=6?'':'disabled'}>6 scrap → 40 ammo</button><button data-a="t2" ${I.scrap>=8?'':'disabled'}>8 scrap → 2 meds</button><button data-a="t3" ${I.food>=4?'':'disabled'}>4 food → 5 water</button></div>`:'';
 $('dlg').innerHTML=`<h2 style="color:${F.css}">${e.name}</h2><div class="sub">${F.name} · standing ${Math.round(F.rep)} · trust ${Math.round(e.trust)}</div>
 <q>${line}</q><div class="row"><span>Willing to join</span><b>${sc} / ${F.need}</b></div><div class="bar"><i style="width:${clamp((sc+50)/(F.need+50)*100,0,100)}%;background:${ok?'#6fd36a':F.css}"></i></div>
 <div class="acts"><button data-a="food" ${I.food<2?'disabled':''}>Give 2 food</button><button data-a="scrap" ${I.scrap<5?'disabled':''}>Give 5 scrap</button>
 <button class="go" data-a="rec" ${ok&&costOk&&!full?'':'disabled'}>Recruit${F.cost?' ('+F.cost+')':''}</button><button data-a="bye">Leave</button></div>${trade}
 ${full?'<div class="sub" style="margin-top:8px">No room: build a bunkhouse or found a base.</div>':''}`}
$('dlg').addEventListener('click',ev=>{const a=ev.target.dataset.a,e=S.talk,I=P.inv;if(!a||!e)return;
 if(a==='food'){I.food-=2;e.trust+=10;adjRep(e.fac,e.fac==='scrappers'?2:4)}
 if(a==='scrap'){I.scrap-=5;e.trust+=e.fac==='scrappers'?14:5;adjRep(e.fac,e.fac==='scrappers'?7:2)}
 if(a==='t1'){I.scrap-=6;P.ammo+=40}if(a==='t2'){I.scrap-=8;I.meds+=2}if(a==='t3'){I.food-=4;I.water+=5}
 if(a==='rec'){if(e.fac==='drifters')I.food-=2;if(e.fac==='scrappers')I.scrap-=4;if(e.fac!=='drifters')adjRep(e.fac,-3);setFac(e,'you');e.order=null;e.tgt=null;
  e.inv=Z();e.inv.food=Math.floor(R(0,3));e.inv.water=Math.floor(R(0,3));e.ammo=Math.floor(R(15,40));initCol(e);e.home=homeBase();if(crew().length<6)e.crew=true;COL.push(e);
  log(`${e.name} joined you (${e.trait}). Call them by name: “${first(e)}, on me”.`,'#6fd36a');closeTalk();return}
 if(a==='bye')return closeTalk();renderTalk()});
function closeTalk(){$('dlg').hidden=true;S.talk=null}

