'use strict';
/* ================= ledger: the detailed screen ================= */
const W={base:null,tab:'stock'};
function openWin(b,tab){W.base=b||W.base||nearestBase();W.tab=tab||'stock';if(!W.base&&W.tab!=='fac')W.tab='net';$('win').hidden=false;unlock();renderWin(true)}
function closeWin(){$('win').hidden=true}
const nbar=(v,c)=>`<span class="nb"><i style="width:${clamp(v,0,100)}%;background:${c}"></i></span>`;
const ncol=v=>v<25?'#e0573f':v<50?'#d8b25a':'#6fd36a';
const f0=v=>Math.floor(v+1e-6),sgn=v=>(v>=0?'+':'')+Math.round(v);
const cap1=t=>t[0].toUpperCase()+t.slice(1);
function renderWin(force){if($('win').hidden)return;const ae=document.activeElement;if(!force&&ae&&ae.tagName==='SELECT'&&$('win').contains(ae))return;
 const old=$('win').querySelector('.wbody'),sc=old?old.scrollTop:0,b=W.base,glob=W.tab==='net'||W.tab==='fac';
 const chips=bases.map(x=>`<button class="mini ${x===b&&!glob?'on':''}" data-k="base:${x.id}">${x.name} (${x.res.length})</button>`).join('');
 let h=`<div class="whead"><h2>${W.tab==='net'?'Supply network':W.tab==='fac'?'Factions':b?b.name:'Colony'}</h2>${chips}<button class="mini ${W.tab==='net'?'on':''}" data-k="tab:net">Network</button><button class="mini ${W.tab==='fac'?'on':''}" data-k="tab:fac">Factions</button><span class="sp"></span><span class="sm">Day ${S.day} · ${S.pausedU?'Paused':S.speed+'x'}</span><button class="mini" data-k="pause">${S.pausedU?'Resume':'Pause'}</button><button class="mini" data-k="close">Close (Esc)</button></div>`;
 if(!glob&&b)h+=`<div class="tabs">${['stock','people','build'].map(t=>`<button class="mini ${W.tab===t?'on':''}" data-k="tab:${t}">${{stock:'Stockpile',people:'People',build:'Build'}[t]}</button>`).join('')}</div>`;
 h+=`<div class="wbody">${W.tab==='net'?netView():W.tab==='fac'?facView():!b?'<p>No bases yet. Find open ground and press B with 10 scrap in your pack.</p>':W.tab==='stock'?stockView(b):W.tab==='people'?peopleView(b):buildView(b)}</div>`;
 if(!force&&h===W.last)return;W.last=h;$('win').innerHTML=h;const nb=$('win').querySelector('.wbody');if(nb)nb.scrollTop=sc}
function facView(){return FL.map(f=>{const F=FAC[f];return`<div class="card" style="margin-bottom:8px"><h3 style="color:${F.css}">${F.name} · ${status(f)}</h3><div class="row"><span>Standing</span><b>${Math.round(F.rep)}</b></div><div class="rep"><i style="${F.rep<0?'right:50%':'left:50%'};width:${Math.abs(F.rep)/2}%;background:${F.rep<-25?'#e0573f':F.css}"></i></div><p class="sm">${{wardens:'Respect zombie-killers. Recruitable at 40 standing. At war with the Reavers.',scrappers:'Traders. Respect scrap. Recruitable at 25. Trade with them face to face.',reavers:'Raiders. They hit your bases and the Warden camp. Killing Wardens makes them warmer.',drifters:'Loners. They join for 2 food.'}[f]}</p></div>`}).join('')}
function stockView(b){const n=b.res.length,near=dist(P,b)<brad(b)+2;
 let h=`<div class="grid2"><div class="card"><h3>Status</h3><div class="row"><span>Residents</span><b>${n}</b></div><div class="row"><span>Beds</span><b>${bedsOf(b)}</b></div><div class="row"><span>Morale</span><b>${Math.round(b.morale)}</b></div>${nbar(b.morale,ncol(b.morale))}
 <div class="row"><span>Walls</span><b>Level ${b.lvl} · ${Math.round(b.wall.reduce((s,x)=>s+x,0)/(wallMax(b)*b.wall.length)*100)}%</b></div>${b.alerts.map(a=>`<div class="alert sm">${a}</div>`).join('')}</div>
 <div class="card"><h3>Orders</h3><div class="row"><span>Supply priority</span><span>${['Low','Normal','High'].map((t,i)=>`<button class="mini ${b.pri===[.5,1,2][i]?'on':''}" data-k="pri:${i}">${t}</button>`).join(' ')}</span></div>
 <div class="row"><span>Scavengers look for</span><select data-s="scav">${['any',...RES].map(r=>`<option value="${r}" ${b.scavPri===r?'selected':''}>${r==='any'?'Anything':RI[r].n}</option>`).join('')}</select></div>
 <div class="row"><span>Workshop makes</span><select data-s="recipe"><option value="ammo" ${b.recipe==='ammo'?'selected':''}>Ammo (1 scrap → 8)</option><option value="meds" ${b.recipe==='meds'?'selected':''}>Meds (2 scrap + 1 water → 1)</option></select></div>
 ${near?`<div class="acts"><button class="mini" data-k="dep">Unload my pack</button><button class="mini" data-k="take">Take 4 food, 4 water, 2 meds</button>${SLEEPT?'<button class="mini" data-k="sleep">Sleep until morning</button>':''}</div>`:''}</div></div>
 <table><tr><th>Resource</th><th class="n">In stock</th><th class="n">Trend / day</th><th>Target</th><th>Sharing</th><th class="n">Incoming</th><th class="n">Promised out</th></tr>`;
 for(const r of RES){const c=b.cap[r],s=b.stock[r],rt=b.rate[r];
  h+=`<tr><td><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n}</td><td class="n">${f0(s)} / ${c}<div class="bar"><i style="width:${s/c*100}%;background:${RI[r].css}"></i></div></td><td class="n ${rt<-.5?'neg':rt>.5?'pos':''}">${sgn(rt)}</td>
  <td><button class="mini" data-k="tgt:${r}:-1" ${b.auto[r]?'disabled':''}>−</button> <b>${Math.round(b.tgt[r])}</b> <button class="mini" data-k="tgt:${r}:1" ${b.auto[r]?'disabled':''}>+</button> <button class="mini ${b.auto[r]?'on':''}" data-k="auto:${r}">Auto</button></td>
  <td><button class="mini ${b.lock[r]?'':'on'}" data-k="lock:${r}">${b.lock[r]?'Keeps it':'Shares'}</button></td><td class="n">${f0(b.inbound[r])}</td><td class="n">${f0(b.reserved[r])}</td></tr>`}
 return h+`</table><p class="sm">Haulers fill any base below target from bases above theirs. High priority bases get served first.</p>`}
function peopleView(b){const res=b.res,fol=COL.filter(e=>e!==P&&(!e.home||!e.home.cap||e.job==='follow')&&dist(e,P)<60),sl=sel.filter(e=>e!==P);
 const jobBtns=pre=>Object.keys(JOBS).filter(j=>j!=='follow').map(j=>`<button class="mini" data-k="${pre}:${j}">${JOBS[j]}</button>`).join(' ');
 let h=`<div class="grid2">${fol.length?`<div class="card"><h3>Your followers (${fol.length}): move in as</h3><div class="acts">${jobBtns('fol')}</div></div>`:''}${sl.length?`<div class="card"><h3>Selected (${sl.length}): move in as</h3><div class="acts">${jobBtns('sel')}</div></div>`:''}</div>`;
 if(!res.length)return h+'<p>Nobody lives here yet.</p>';
 h+=`<table><tr><th>Name</th><th>Job</th><th>Team</th><th>Doing</th><th>Food · water · sleep</th><th class="n">Health</th><th class="n">Ammo</th><th>Skills</th><th>Home</th></tr>`;
 for(const e of res){h+=`<tr><td><b>${e.name}</b>${e===P?' (you)':''}<div class="sm">${e.trait}</div><button class="mini ${e.crew?'on':''}" data-k="crew:${e.id}">${e.crew?'Crew':'+ Crew'}</button></td>
  <td><select data-s="job:${e.id}">${Object.keys(JOBS).map(j=>`<option value="${j}" ${e.job===j?'selected':''}>${JOBS[j]}</option>`).join('')}</select></td>
  <td><select data-s="team:${e.id}"><option value="">None</option>${TEAMS.map(t=>`<option value="${t}" ${e.team===t?'selected':''}>${cap1(t)}</option>`).join('')}</select></td>
  <td class="sm" style="max-width:200px">${e.status||''}</td><td>${nbar(e.hun,ncol(e.hun))}${nbar(e.thi,ncol(e.thi))}${nbar(e.ene,ncol(e.ene))}</td><td class="n">${Math.round(e.hp)}/${e.max}</td><td class="n">${e.ammo}</td>
  <td class="sm">Shoot ${e.sk.shoot.toFixed(1)} · Scav ${e.sk.scav.toFixed(1)}<br>Farm ${e.sk.farm.toFixed(1)} · Craft ${e.sk.craft.toFixed(1)}</td>
  <td><select data-s="home:${e.id}">${bases.map(x=>`<option value="${x.id}" ${x===b?'selected':''}>${x.name}</option>`).join('')}</select></td></tr>`}
 return h+'</table>'}
function buildView(b){const sl=slotsOf(b);let h=`<p class="sm">${b.fac.length} of ${sl} slots used. Builders spend scrap from this base; missing scrap becomes a supply request.</p><div class="slots">`;
 for(const f of b.fac){const cap=FT[f.t].slots;h+=`<div class="slot b"><b>${FT[f.t].n}</b>${f.built?(cap?`${f.wk} / ${cap} workers`:'Running'):`Building ${Math.round(f.prog/FT[f.t].work*100)}%<br>Scrap ${f0(f.paid)} / ${facCost(f)}`}</div>`}
 for(let i=b.fac.length;i<sl;i++)h+=`<div class="slot sm">Empty slot</div>`;
 h+=`</div><h3 style="margin:16px 0 6px">Plan a building</h3><div class="slots">`;
 for(const k in FT)h+=`<div class="slot b"><b>${FT[k].n}</b>${FT[k].d}<div class="acts"><button class="mini go" data-k="build:${k}" ${b.fac.length<sl?'':'disabled'}>Plan (${FT[k].cost} scrap)</button></div></div>`;
 const uc=20*b.lvl;h+=`</div><h3 style="margin:16px 0 6px">Walls</h3><p class="sm">Level ${b.lvl}, ${wallMax(b)} health per section. Zombies must break through; your people pass freely. Each level adds 2 slots and fully repairs the walls.</p><button class="go" data-k="upw" ${b.lvl<5&&b.stock.scrap>=uc?'':'disabled'}>${b.lvl<5?`Upgrade walls (${uc} scrap)`:'Max level'}</button>`;
 return h}
function netView(){const c=COL,hl=c.filter(e=>e.job==='haul');
 let h=`<div class="grid2"><div class="card"><h3>Colony</h3><div class="row"><span>Survivors</span><b>${c.length} / ${recruitCap()}</b></div><div class="row"><span>Haulers</span><b>${hl.length}</b></div><div class="row"><span>Zombies killed</span><b>${S.kills}</b></div></div>
 <div class="card"><h3>Teams</h3>${TEAMS.map(t=>{const m=c.filter(e=>e.team===t);return m.length?`<div class="row"><span>Team ${cap1(t)}</span><span class="sm">${m.map(first).join(', ')}</span></div>`:''}).join('')||'<p class="sm">No teams. Say “Zed, Mara, you’re Team Alpha”.</p>'}</div>
 <div class="card"><h3>Yesterday</h3>${S.yday?Object.entries({Looted:S.yday.looted,Hauled:S.yday.hauled,'Food grown':S.yday.grown,'Water collected':S.yday.water,Crafted:S.yday.crafted}).map(([k,v])=>`<div class="row"><span>${k}</span><b>${Math.round(v)}</b></div>`).join(''):'<p class="sm">First report at dawn.</p>'}</div></div>`;
 if(bases.length){h+=`<table><tr><th>Base</th><th class="n">People</th>${RES.map(r=>`<th class="n"><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n}</th>`).join('')}<th class="n">Morale</th></tr>`;
  for(const b of bases)h+=`<tr><td><button class="mini" data-k="base:${b.id}">${b.name}</button></td><td class="n">${b.res.length}</td>${RES.map(r=>{const s=b.stock[r],t=b.tgt[r];return`<td class="n ${s<t*.5?'neg':''}">${f0(s)} / ${Math.round(t)}<div class="sm ${b.rate[r]<-.5?'neg':b.rate[r]>.5?'pos':''}">${sgn(b.rate[r])}/day</div></td>`}).join('')}<td class="n">${Math.round(b.morale)}</td></tr>`;
  h+='</table>'}
 const rt=c.filter(e=>e.job==='haul'&&e.route);if(rt.length)h+=`<h3 style="margin:14px 0 6px">Supply lines</h3>${rt.map(e=>`<div class="row"><span>${e.name}</span><span class="sm">${e.route.fr?e.route.fr.name:'Any base'} → ${e.route.to.name}${e.route.r?' ('+e.route.r+')':''}</span></div>`).join('')}`;
 const tr=c.filter(e=>e.task&&e.task.k==='haul');h+=`<h3 style="margin:14px 0 6px">Shipments in progress (${tr.length})</h3>`;
 h+=tr.length?`<table><tr><th>Hauler</th><th>Cargo</th><th>Route</th></tr>${tr.map(e=>`<tr><td>${e.name}</td><td><i class="dot" style="background:${RI[e.task.r].css}"></i>${e.task.st==='go'?e.task.got:e.task.amt} ${e.task.r}</td><td>${e.task.fr.name} → ${e.task.to.name}</td></tr>`).join('')}</table>`:'<p class="sm">None right now.</p>';
 const kn=sites.filter(s=>s.known),kb=houses.filter(B=>B.known),tot=Z();kn.forEach(s=>RES.forEach(r=>tot[r]+=s.stock[r]));
 h+=`<h3 style="margin:14px 0 6px">Known loot</h3><p class="sm">${kb.length} of ${houses.length} buildings scouted (${kn.length} rooms), ${kb.filter(B=>!B.rooms.some(s=>siteLeft(s)>=.5)).length} picked clean.</p><div class="row">${RES.map(r=>`<span><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n} ${f0(tot[r])}</span>`).join('')}</div>`;
 return h}
$('win').addEventListener('pointerdown',ev=>{const el=ev.target.closest('[data-k]');if(!el||el.disabled)return;const[k,a,c]=el.dataset.k.split(':'),b=W.base;
 if(k==='close')return closeWin();if(k==='pause')S.pausedU=!S.pausedU;
 if(k==='base'){W.base=bases.find(x=>x.id==a);if(W.tab==='net'||W.tab==='fac')W.tab='stock'}
 if(k==='tab')W.tab=a;
 if(k==='pri')b.pri=[.5,1,2][a];
 if(k==='crew'){const e=ents.find(x=>x.id==a);if(e&&e!==P){if(!e.crew&&crew().length>=6)log('Your crew is full (6).');else e.crew=!e.crew}}
 if(k==='auto'){b.auto[a]=!b.auto[a];if(!b.auto[a])b.man[a]=Math.round(b.tgt[a])}
 if(k==='tgt'){b.man[a]=clamp(b.man[a]+(a==='ammo'?20:5)*c,0,b.cap[a]);computeTargets(b)}
 if(k==='lock')b.lock[a]=!b.lock[a];
 if(k==='build')placeFac(b,a);
 if(k==='upw'){const uc=20*b.lvl;if(b.stock.scrap>=uc&&b.lvl<5){b.stock.scrap-=uc;b.lvl++;b.wall=null;buildBase(b);log(`${b.name} walls are now level ${b.lvl}.`,'#6fd36a')}}
 if(k==='dep'){const m=deposit(P,b);log(m>=1?`Unloaded ${Math.round(m)} into ${b.name}.`:'Nothing to unload.')}
 if(k==='take'){for(const[r,v]of[['food',4],['water',4],['meds',2]]){const a2=Math.min(v,Math.floor(b.stock[r]),Math.floor((carryCap(P)-wt(P.inv))/RI[r].w));if(a2>0){b.stock[r]-=a2;P.inv[r]+=a2}}}
 if(k==='sleep'){P.sleeping=true;S.sleepFF=true;S.speed=4;S.pausedU=false;closeWin();log('You bed down until morning.');return}
 if(k==='fol'||k==='sel'){const g=k==='fol'?COL.filter(e=>e!==P&&(!e.home||!e.home.cap||e.job==='follow')&&dist(e,P)<60):sel.filter(e=>e!==P);
  g.forEach(e=>{clearFor(e);e.home=b;e.job=a});b.res=COL.filter(e=>e.home===b);log(`${g.length} now live at ${b.name} as ${JOBS[a].toLowerCase()}s.`,'#6fd36a')}
 renderWin(true);ev.preventDefault()});
$('win').addEventListener('change',ev=>{const s=ev.target.dataset.s;if(!s)return;const[k,id]=s.split(':'),b=W.base,v=ev.target.value;
 if(k==='scav')b.scavPri=v;if(k==='recipe')b.recipe=v;
 if(k==='job'||k==='home'||k==='team'){const e=ents.find(x=>x.id==id);if(e){if(k==='team')e.team=v||null;else{clearFor(e);if(k==='job')e.job=v;else{e.home=bases.find(x=>x.id==v);b.res=COL.filter(x=>x.home===b)}}}}
 ev.target.blur();renderWin(true)});

