'use strict';
// Playable top-down 2D simulator: you command a squad of 4; NPCs and zombies run live on the same sim code as the headless lab.
const cv=document.getElementById('c'),cx=cv.getContext('2d'),$=id=>document.getElementById(id);
let bgKey='',lastHud='',lastDom=0,lastLog='',w=null,speed=1,paused=false,sel=new Set(),view={s:2,x:60,z:10},form='line',amode=false,drag=null,mouse={x:0,z:0,sx:0,sy:0},keys={},logLines=[],seenEv=0;
const FORMS=['line','column','wedge'],SPEEDS={1:1,2:4,3:16};
let scenId='';
async function start(seed){await BRAIN.loadData();
 if(scenId){w=BRAIN.SCEN.make(scenId,seed);view.x=w.squad[0].x;view.z=w.squad[0].z}else{w=BRAIN.WORLD.make(seed,{people:30,zombies:true,squad:4,wells:4});w.fx=[];w.t=.3*86400;view.x=24;view.z=6}
 sel=new Set(w.squad.map(u=>u.id));seenEv=0;logLines=[];view.s=3;bgKey='';if(w.scenario){logLines.unshift(w.scenario.name+': '+w.scenario.desc)}$('goal').textContent=w.scenario?BRAIN.SCEN.status(w):''
 const dd=$('scn');if(!dd.options.length){dd.add(new Option('Free play',''));for(const id of BRAIN.SCEN.list())dd.add(new Option(BRAIN.SCENARIOS[id].name,id))}dd.value=scenId;$('bst').textContent=w.squad[0].stance==='stealth'?'STEALTH':'normal'}
const sx=x=>(x-view.x)*view.s+cv.width/2,sz=z=>(z-view.z)*view.s+cv.height/2,wx=x=>(x-cv.width/2)/view.s+view.x,wz=y=>(y-cv.height/2)/view.s+view.z;
// internal resolution is capped (stretched by CSS) so big/4K screens do not cost 4x the fill work
let RS=1;function resize(){RS=Math.min(1,1280/innerWidth);cv.width=Math.round(innerWidth*RS);cv.height=Math.round(innerHeight*RS);bgKey=''}onresize=resize;resize();
function step(dt){BRAIN.LAB.tick(w,dt)}
let last=0,acc=0;
function frame(ts){const el=Math.min(.1,(ts-last)/1000);last=ts;
 if(w&&!paused){acc+=el*speed;const t0=performance.now();while(acc>=.1){step(.1);acc-=.1;if(performance.now()-t0>6){acc=0;break}}}   // at most ~6 ms of sim per frame (leaves room to draw): a slow PC runs slower, never freezes
 pan(el);if(w&&(!paused||ts-lastPaintP>100||dragOrKeys())){draw();lastPaintP=ts}requestAnimationFrame(frame)}
let lastPaintP=0;const dragOrKeys=()=>drag||Object.values(keys).some(Boolean)
function pan(el){if(!w)return;const v=300/view.s*el;if(keys.ArrowLeft||keys.a&&!amode&&0)view.x-=v;if(keys.ArrowRight)view.x+=v;if(keys.ArrowUp)view.z-=v;if(keys.ArrowDown)view.z+=v;
 if(keys.w)view.z-=v;if(keys.d)view.x+=v;if(keys.s&&0)view.z+=v}
const colA={helper:'#5c5',opportunist:'#ee4',predator:'#e55',squad:'#4af'};
function darkness(){return BRAIN.ZED.darkness(w)}
let bg=document.createElement('canvas');
function drawBG(m){const k=[cv.width,cv.height,view.x.toFixed(1),view.z.toFixed(1),view.s.toFixed(2)].join();if(k===bgKey){cx.drawImage(bg,0,0);return}
 bgKey=k;bg.width=cv.width;bg.height=cv.height;const c=bg.getContext('2d');c.fillStyle='#1d2b1d';c.fillRect(0,0,bg.width,bg.height);
 c.fillStyle='#234a6b';c.beginPath();c.ellipse(sx(m.lake.x),sz(m.lake.z),m.lake.rx*view.s,m.lake.rz*view.s,0,0,7);c.fill();
 for(const r of m.roads){c.strokeStyle='#555';c.lineWidth=Math.max(1,r.w*view.s);c.beginPath();r.pts.forEach((p,i)=>i?c.lineTo(sx(p[0]),sz(p[1])):c.moveTo(sx(p[0]),sz(p[1])));c.stroke()}
 cx.drawImage(bg,0,0)}
function draw(){const m=w.map,dark=darkness();drawBG(m);
 const bc={house:'#8a7a6a',grocery:'#4a8',pharmacy:'#a4a',gunshop:'#c55',hardware:'#ca4'};
 for(const p of w.places){if(p.rect){cx.fillStyle=bc[p.kind]||'#888';cx.globalAlpha=p.stock&&p.stock.length?1:.45;cx.fillRect(sx(p.rect.x0),sz(p.rect.z0),(p.rect.x1-p.rect.x0)*view.s,(p.rect.z1-p.rect.z0)*view.s);cx.globalAlpha=1}
  else if(p.kind==='fire'&&p.lit){cx.fillStyle='#fa3';cx.beginPath();cx.arc(sx(p.x),sz(p.z),3,0,7);cx.fill()}
  else if(p.kind==='forage'&&p.food>0){cx.fillStyle='#6b4';cx.fillRect(sx(p.x)-2,sz(p.z)-2,4,4)}}
 // noise rings
 for(const n of w.noise){cx.strokeStyle='rgba(255,255,160,'+Math.max(0,n.ttl/2)*.5+')';cx.lineWidth=1;cx.beginPath();cx.arc(sx(n.x),sz(n.z),Math.max(2,n.r*view.s*(1-n.ttl/2*.6)),0,7);cx.stroke()}
 for(const e of w.ents){if(!e.alive){cx.strokeStyle='#777';cx.beginPath();cx.moveTo(sx(e.x)-3,sz(e.z)-3);cx.lineTo(sx(e.x)+3,sz(e.z)+3);cx.moveTo(sx(e.x)+3,sz(e.z)-3);cx.lineTo(sx(e.x)-3,sz(e.z)+3);cx.stroke();continue}
  if(e.ctrl==='player')continue;cx.fillStyle=colA[e.arch]||'#fff';cx.beginPath();cx.arc(sx(e.x),sz(e.z),Math.max(2,1*view.s*.9),0,7);cx.fill()}
 for(const z of w.zeds){if(!z.alive){cx.fillStyle='#411';cx.fillRect(sx(z.x)-2,sz(z.z)-2,4,4);continue}
  const r=Math.max(2,view.s*.9*z.genes.size);cx.fillStyle=z.genes.mutant?'#f3a':z.state==='chase'?'#e22':'#933';cx.fillRect(sx(z.x)-r,sz(z.z)-r,2*r,2*r);if(z.genes.mutant){cx.strokeStyle='#fff';cx.strokeRect(sx(z.x)-r,sz(z.z)-r,2*r,2*r)}}
 // squad: orders, bodies, selection, hp
 for(const u of w.squad){if(!u.alive)continue;const s=sel.has(u.id);
  if(s&&u.order&&u.order.x!==undefined&&u.order.type!=='hold'){cx.strokeStyle=u.order.type==='attackmove'?'#f93':'#4af';cx.setLineDash([4,4]);cx.beginPath();cx.moveTo(sx(u.x),sz(u.z));cx.lineTo(sx(u.order.x),sz(u.order.z));cx.stroke();cx.setLineDash([])}
  cx.fillStyle=u.stance==='stealth'?'#79c':'#4af';cx.beginPath();cx.arc(sx(u.x),sz(u.z),Math.max(3,1.1*view.s),0,7);cx.fill();if(u.stance==='stealth'){cx.strokeStyle='#bdf';cx.setLineDash([2,2]);cx.lineWidth=1;cx.stroke();cx.setLineDash([])}if(s){cx.strokeStyle='#fff';cx.lineWidth=2;cx.beginPath();cx.arc(sx(u.x),sz(u.z),Math.max(5,1.8*view.s),0,7);cx.stroke()}
  cx.fillStyle='#000';cx.fillRect(sx(u.x)-9,sz(u.z)-14,18,3);cx.fillStyle=u.hp>.5?'#4d4':u.hp>.25?'#fd4':'#f44';cx.fillRect(sx(u.x)-9,sz(u.z)-14,18*Math.max(0,u.hp),3)}
 // pending orders: ghost at each destination (crouched if it is a cover spot), queued legs fainter
 for(const u of w.squad){if(!u.alive||!sel.has(u.id))continue;const f=u.order&&u.order.x!==undefined&&u.order.type!=='hold';if(f)drawGhost(u.order.x,u.order.z,u.order.face??Math.atan2(u.order.z-u.z,u.order.x-u.x),u.order.cover,.5);
  let px=f?u.order.x:u.x,pz=f?u.order.z:u.z;for(const q of(u.queue||[])){if(q.x===undefined)continue;cx.strokeStyle='#8ac';cx.setLineDash([2,5]);cx.beginPath();cx.moveTo(sx(px),sz(pz));cx.lineTo(sx(q.x),sz(q.z));cx.stroke();cx.setLineDash([]);drawGhost(q.x,q.z,q.face??Math.atan2(q.z-pz,q.x-px),q.cover,.3);px=q.x;pz=q.z}}
 // line-move preview while dragging with the right mouse button
 if(rd&&rd.line){const us=w.squad.filter(u=>sel.has(u.id)&&u.alive);if(us.length){const sp=BRAIN.SQUAD.lineSpots(us,rd.x,rd.z,mouse.x,mouse.z);if(!keys.Alt)BRAIN.SQUAD.snapSpots(w,sp);cx.strokeStyle='#fff';cx.lineWidth=1;cx.setLineDash([6,4]);cx.beginPath();cx.moveTo(sx(rd.x),sz(rd.z));cx.lineTo(sx(mouse.x),sz(mouse.z));cx.stroke();cx.setLineDash([]);for(const s of sp)drawGhost(s.x,s.z,s.face,s.cover,.65)}}
 // tracers
 w.fx=w.fx.filter(f=>w.t-f.t<.4);for(const f of w.fx){cx.strokeStyle='#ff9';cx.lineWidth=1;cx.beginPath();cx.moveTo(sx(f.x1),sz(f.z1));cx.lineTo(sx(f.x2),sz(f.z2));cx.stroke()}
 // night: darken, with light around fires
 if(dark>.02){cx.fillStyle='rgba(5,8,30,'+(.6*dark)+')';cx.fillRect(0,0,cv.width,cv.height)}
 if(drag){cx.strokeStyle='#8f8';cx.lineWidth=1;cx.strokeRect(drag.sx,drag.sy,mouse.sx-drag.sx,mouse.sy-drag.sy)}
 const alive=w.ents.filter(e=>e.alive&&e.ctrl!=='player').length,za=w.zeds.filter(z=>z.alive).length,f=(w.t/86400)%1,hh=Math.floor(f*24),mm=Math.floor((f*24-hh)*60);
 if(w.scenario){const g=BRAIN.SCEN.status(w);if($('goal').textContent!==g)$('goal').textContent=g}
 const hudTxt=`Day ${Math.floor(w.t/86400)+1} ${String(hh).padStart(2,'0')}:${String(mm).padStart(2,'0')} ${dark>.5?'(night)':''} | squad ${w.squad.filter(u=>u.alive).length}/4 | NPCs ${alive} | zombies ${za} | zombie kills ${w.metrics.zedKills||0} | speed <b class=on>x${speed}</b>${paused?' PAUSED':''} | ${amode?'<b class=on>ATTACK-MOVE: click target</b>':''}`;
 if(hudTxt!==lastHud&&performance.now()-lastDom>250){lastHud=hudTxt;lastDom=performance.now();$('hud').innerHTML=hudTxt}
 logEvents()}
function logEvents(){for(;seenEv<w.events.length;seenEv++){const e=w.events[seenEv];let t=null;
  if(e.type==='zed_killed')t=`#${e.a} killed a zombie`;else if(e.type==='death')t=`#${e.a} died (${e.cause})`;else if(e.type==='say'&&(e.a<w.squad[0].id+4&&e.a>=w.squad[0].id||Math.hypot(0,0)===0&&false))t=null;
  else if(e.type==='bite'&&w.squad.some(u=>u.id===e.b))t=`squad member bitten (-${e.dmg})`;else if(e.type==='takedown')t=`#${e.a} silent takedown`;else if(e.type==='takedown_struggle')t=`#${e.a} takedown failed (noisy)`;else if(e.type==='scenario_won'||e.type==='scenario_lost')t=e.type==='scenario_won'?'SCENARIO WON':'SCENARIO LOST';else if(e.type==='building_cleared')t=`${e.place} cleared`;else if(e.type==='barricade_broken')t=`barricade broken (${e.place})`;else if(e.type==='loot_container')t=`#${e.a} looted a ${e.place}: ${e.items} items`;
  if(t){logLines.unshift(`${(e.t/3600).toFixed(1)}h ${t}`);if(logLines.length>9)logLines.pop()}}
 const lt=logLines.join('<br>');if(lt!==lastLog){lastLog=lt;$('log').innerHTML=lt}}
// ---- ghost preview: a flat person silhouette (shoulders, head, facing wedge), crouched when the spot is cover. Shapes are data in data/ghost.json ----
function drawGhost(x,z,face,crouch,alpha,col){const G=BRAIN.GHOST[crouch?'crouch':'stand'],s=Math.max(view.s,4)*2.4;cx.save();cx.translate(sx(x),sz(z));cx.rotate(face||0);cx.globalAlpha=alpha;cx.fillStyle=col||'#4af';cx.strokeStyle='#cfe8ff';cx.lineWidth=1;
 for(const p of G){cx.beginPath();if(p.t==='ellipse')cx.ellipse(p.oy*s,p.ox*s,p.ry*s,p.rx*s,0,0,7);else if(p.t==='circle')cx.arc(p.oy*s,p.ox*s,p.r*s,0,7);else{cx.moveTo(p.oy*s,-p.w*s);cx.lineTo(p.oy*s,p.w*s);cx.lineTo((p.oy+p.h)*s,0);cx.closePath()}cx.fill();cx.stroke()}
 cx.restore();cx.globalAlpha=1}
// ---- input ----
const ptr=e=>{mouse.sx=e.offsetX*RS;mouse.sy=e.offsetY*RS;mouse.x=wx(mouse.sx);mouse.z=wz(mouse.sy)};
const squadAt=(x,z)=>w.squad.filter(u=>u.alive).find(u=>Math.hypot(u.x-x,u.z-z)<2.2);
const zedAt=(x,z)=>{let b=null,bd=3.2;for(const q of w.zeds){if(!q.alive)continue;const d=Math.hypot(q.x-x,q.z-z);if(d<bd){bd=d;b=q}}return b};
cv.oncontextmenu=e=>e.preventDefault();
cv.onmousedown=e=>{if(!w)return;ptr(e);
 if(e.button===1){drag={pan:1,x:mouse.sx,y:mouse.sy,vx:view.x,vz:view.z};return}
 if(e.button===0){if(amode){BRAIN.SQUAD.order(w,w.squad.filter(u=>sel.has(u.id)),{type:'attackmove',x:mouse.x,z:mouse.z,formation:form,queue:e.shiftKey,noSnap:e.altKey});amode=false;return}drag={sx:mouse.sx,sy:mouse.sy,shift:e.shiftKey}}
 else if(e.button===2){rd={t:performance.now(),x:mouse.x,z:mouse.z,sx:mouse.sx,sy:mouse.sy,cx:e.clientX,cy:e.clientY,line:false}}};
let rd=null;const buildingAt=(x,z)=>w.places.find(p=>p.rect&&x>=p.rect.x0&&x<=p.rect.x1&&z>=p.rect.z0&&z<=p.rect.z1);
function rightUp(e){if(!rd)return;const r=rd;rd=null;const us=w.squad.filter(u=>sel.has(u.id)&&u.alive);if(!us.length)return;
 const b=buildingAt(r.x,r.z),z=zedAt(r.x,r.z);
 if(b&&!z){if(performance.now()-r.t>350)showMenu(r.cx,r.cy,b,us);else BRAIN.SQUAD.order(w,us,{type:'clear',place:b.id})}   // quick right-click = clear it; hold = Loot / Barricade menu
 else if(z)BRAIN.SQUAD.order(w,us,{type:us.some(u=>u.stance==='stealth')?'takedown':'attack',target:z.id,run:e.ctrlKey});
 else if(r.line)BRAIN.SQUAD.order(w,us,{type:'line',x0:r.x,z0:r.z,x1:mouse.x,z1:mouse.z,queue:e.shiftKey,noSnap:e.altKey,run:e.ctrlKey});   // BAR line move: hold right mouse, drag, release
 else BRAIN.SQUAD.order(w,us,{type:'move',x:r.x,z:r.z,formation:form,run:e.ctrlKey,queue:e.shiftKey,noSnap:e.altKey})}
function showMenu(x,y,b,us){const m=$('menu');m.style.left=x+'px';m.style.top=y+'px';m.style.display='block';m.innerHTML='';
 for(const[t,l]of[['clear','Clear (O1)'],['loot','Loot (clear + rummage)'],['barricade','Barricade (clear, loot, board up)']]){const bt=document.createElement('button');bt.textContent=l;bt.onclick=ev=>{BRAIN.SQUAD.order(w,us,{type:t,place:b.id});m.style.display='none';ev.stopPropagation()};m.appendChild(bt);m.appendChild(document.createElement('br'))}}
window.addEventListener('mousedown',e=>{if(!e.target.closest('#menu'))$('menu').style.display='none'},true);
cv.onmousemove=e=>{ptr(e);if(rd&&!rd.line&&Math.hypot(mouse.sx-rd.sx,mouse.sy-rd.sy)>10&&!buildingAt(rd.x,rd.z)&&!zedAt(rd.x,rd.z))rd.line=true;if(drag&&drag.pan){view.x=drag.vx-(mouse.sx-drag.x)/view.s;view.z=drag.vz-(mouse.sy-drag.y)/view.s}};
cv.onmouseup=e=>{if(!w)return;if(e.button===2){ptr(e);rightUp(e);return}if(!drag)return;if(drag.pan){drag=null;return}ptr(e);
 const dx=Math.abs(mouse.sx-drag.sx),dy=Math.abs(mouse.sy-drag.sy);if(!drag.shift)sel=new Set();
 if(dx<5&&dy<5){const u=squadAt(mouse.x,mouse.z);if(u)sel.add(u.id)}
 else{const x0=wx(Math.min(drag.sx,mouse.sx)),x1=wx(Math.max(drag.sx,mouse.sx)),z0=wz(Math.min(drag.sy,mouse.sy)),z1=wz(Math.max(drag.sy,mouse.sy));for(const u of w.squad)if(u.alive&&u.x>=x0&&u.x<=x1&&u.z>=z0&&u.z<=z1)sel.add(u.id)}
 drag=null};
cv.onwheel=e=>{view.s=Math.max(.6,Math.min(14,view.s*(e.deltaY<0?1.15:1/1.15)));e.preventDefault()};
onkeydown=e=>{keys[e.key]=true;const k=e.key.toLowerCase();if(!w)return;
 if(k===' '){paused=!paused;e.preventDefault()}else if(k in SPEEDS)setSpeed(SPEEDS[k]);else if(k==='r')reset();else if(k==='f')cycleForm();
 else if(k==='h')BRAIN.SQUAD.order(w,w.squad.filter(u=>sel.has(u.id)),{type:'hold'});else if(k==='s')BRAIN.SQUAD.order(w,w.squad.filter(u=>sel.has(u.id)),{type:'stop'});
 else if(k==='+'||k==='=')feedback(1);else if(k==='-')feedback(-1);else if(k==='c')toggleStealth();else if(k==='a')amode=true;else if(k==='escape')amode=false};
onkeyup=e=>{keys[e.key]=false};
// ---- feedback: thumbs up/down on what the selected squad members are doing right now; logged for the tuner ----
function feedback(v){if(!w)return;const us=w.squad.filter(u=>sel.has(u.id)&&u.alive);w.feedback=w.feedback||[];
 for(const u of us){const nz=w.zeds.filter(z=>z.alive&&Math.hypot(z.x-u.x,z.z-u.z)<25).length,b=buildingAt(u.x,u.z);
  const f={seed:w.seed,t:Math.round(w.t),vote:v,unit:u.name,order:(u.order||{}).type,building:b?b.kind:null,act:u.act?u.act.name:(u.move?'moving':'idle'),hp:+u.hp.toFixed(2),zedsNear:nz,night:+BRAIN.ZED.darkness(w).toFixed(2),x:Math.round(u.x),z:Math.round(u.z)};
  w.feedback.push(f);BRAIN.WORLD.ev(w,'feedback',u,null,{vote:v,order:f.order})}
 const all=JSON.parse(localStorage.getItem('gzsim.feedback')||'[]').concat(w.feedback.slice(-us.length));try{localStorage.setItem('gzsim.feedback',JSON.stringify(all.slice(-2000)))}catch(e){}
 logLines.unshift((v>0?'\u{1F44D}':'\u{1F44E}')+' feedback logged ('+us.length+' unit'+(us.length==1?'':'s')+', '+all.length+' total)');if(logLines.length>9)logLines.pop()}
function saveFeedback(){const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([localStorage.getItem('gzsim.feedback')||'[]'],{type:'application/json'}));a.download='feedback.json';a.click()}
function toggleStealth(){const us=w.squad.filter(u=>sel.has(u.id)&&u.alive);if(!us.length)return;const on=!us.every(u=>u.stance==='stealth');for(const u of us)u.stance=on?'stealth':'normal';$('bst').textContent=on?'STEALTH':'normal'}
function setSpeed(s){speed=s;paused=false}
function cycleForm(){form=FORMS[(FORMS.indexOf(form)+1)%3];$('bf').textContent=form}
function reset(){start(+$('seed').value||1)}
$('bst').onclick=toggleStealth;$('bgo').onclick=()=>{scenId=$('scn').value;reset()};$('bgood').onclick=()=>feedback(1);$('bbad').onclick=()=>feedback(-1);$('bsave').onclick=saveFeedback;$('bp').onclick=()=>paused=!paused;$('b1').onclick=()=>setSpeed(1);$('b4').onclick=()=>setSpeed(4);$('b16').onclick=()=>setSpeed(16);$('br').onclick=reset;$('bf').onclick=cycleForm;
window.PLAY={get w(){return w},sel:()=>sel,setSpeed,order:(o)=>BRAIN.SQUAD.order(w,w.squad.filter(u=>sel.has(u.id)),o)};
start(1).then(()=>requestAnimationFrame(frame));
