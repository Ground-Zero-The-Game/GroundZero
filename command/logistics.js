'use strict';
/* ================= RTS tabs: Military and Logistics =================
   Logistics is a supervisor's view over the colony's hauling. Workers do the job on their own:
   an autonomous manager hires idle colonists as haulers when bases are short of something another
   base has spare, and the haulers (economy/colony.js pickHaul) pick the highest-yield run themselves.
   You watch the runs, regroup people into squads, set a priority resource or pin a standing run.
   Routes are drawn along the path each person is really walking (their A* path), not a straight line.
   Everything the tab does goes through plain functions on LOG (assign, standDown, setSquad,
   setRoute, focus) so NPC brains can call the same ones later. Vehicles are not handled yet. */
const LOG={
 tab:'mil',auto:true,focus:'',hover:null,hline:null,form:{fr:'',to:'',r:'food'},legs:new Map(),q:[],runsC:[],ptick:0,stick:0,over:false,
 SQ:['Supply A','Supply B','Supply C','Supply D'],
 COLS:{'Supply A':'#3fb6ff','Supply B':'#ffcf33','Supply C':'#b77bff','Supply D':'#ff7a45','':'#44e07a'},
 TEAMS:['alpha','bravo','charlie','delta'],
 haulers(){return COL.filter(e=>e!==P&&!e.dead&&e.job==='haul')},
 /* ---------- actions (plain functions, same ones an NPC brain can call) ---------- */
 assign(units,sq){for(const e of units){if(e===P||e.dead)continue;clearFor(e);e.job='haul';e.auto=false;e.lsq=sq||e.lsq||'';if(!e.home||!e.home.cap)e.home=homeBase()}},
 standDown(units){for(const e of units){clearFor(e);e.job='idle';e.auto=false;e.lsq=''}},
 setSquad(units,sq){for(const e of units)e.lsq=sq},
 setRoute(units,fr,to,r){for(const e of units){cancelTask(e);e.route=to?{fr:fr||null,to,r:r||null}:null}},
 setFocus(r){this.focus=r||''},
 /* ---------- what is worth moving: the same scoring the haulers use, without a hauler position ---------- */
 opps(){const out=[],min=r=>r==='ammo'?10:1,cap=15;
  for(const to of bases)for(const r of RES){const need=to.tgt[r]-to.stock[r]-to.inbound[r];if(need<min(r))continue;
   const urg=(need/(to.tgt[r]+1)+.2)*to.pri;let best=null;
   for(const fr of bases){if(fr===to||fr.lock[r])continue;const sur=fr.stock[r]-fr.tgt[r]-fr.reserved[r];if(sur<min(r))continue;
    const amt=Math.floor(Math.min(need,sur,cap/RI[r].w));if(amt<Math.min(r==='ammo'?20:4,need))continue;
    const sc=urg*amt*RI[r].w/(dist(fr,to)+30)*(this.focus===r?2.5:1);if(!best||sc>best.sc)best={fr,to,r,amt,sc,y:sc*100}}
   if(best)out.push(best)}
  return out.sort((a,b)=>b.sc-a.sc)},
 /* ---------- the autonomous manager: staff logistics to match demand ---------- */
 staff(){if(!this.auto||bases.length<2)return;const op=this.opps(),hs=this.haulers(),busy=hs.filter(e=>e.task).length;
  for(const e of hs)if(e.task)e.busyT=S.clock;
  const want=Math.min(6,busy+Math.ceil(op.length/1.5));
  if(hs.length<want){const c=COL.filter(e=>e!==P&&!e.dead&&!e.crew&&e.job==='idle'&&!e.order&&!e.sel&&e.home&&e.home.cap).sort((a,b)=>b.hp-a.hp)[0];
   if(c){clearFor(c);c.job='haul';c.auto=true;c.autoT=S.clock;c.busyT=S.clock;
    const cnt={};for(const e of hs)if(e.lsq)cnt[e.lsq]=(cnt[e.lsq]||0)+1;c.lsq=this.SQ.find(s=>(cnt[s]||0)<2)||this.SQ[this.SQ.length-1];
    log(`${c.name} took up logistics (${c.lsq}): ${op.length} run${op.length===1?'':'s'} waiting.`,this.COLS[c.lsq])}}
  else if(hs.length>want){const e=hs.find(e=>e.auto&&!e.task&&S.clock-(e.busyT||e.autoT||0)>90);
   if(e){clearFor(e);e.job='idle';e.auto=false;e.lsq='';log(`${e.name} stood down from logistics: nothing left to move.`,'#a8a89c')}}},
 /* ---------- routes ---------- */
 leg(a,b){const k=a.id+'>'+b.id,c=this.legs.get(k);
  if((!c||S.clock-c.t>40)&&!this.q.some(x=>x.k===k))this.q.push({k,a,b});
  return c?c.pts:[{x:a.x,z:a.z},{x:b.x,z:b.z}]},
 pump(){const j=this.q.shift();if(!j)return;let p=null;try{p=astar(j.a.x,j.a.z,0,j.b.x,j.b.z,0)}catch(e){}
  this.legs.set(j.k,{t:S.clock,pts:[{x:j.a.x,z:j.a.z}].concat(p||[{x:j.b.x,z:j.b.z}])})},
 /* the remaining route for one hauler: the path they are walking now, then the next leg */
 path(e,t){const g=t.st==='to'?t.fr:t.to,pts=[{x:e.x,z:e.z}];
  if(e.path&&e.pd&&Math.hypot(e.pd.x-g.x,e.pd.z-g.z)<16){for(let i=e.pi||0;i<e.path.length;i++)pts.push(e.path[i])}else pts.push({x:g.x,z:g.z});
  if(t.st==='to')for(const p of this.leg(t.fr,t.to))pts.push(p);
  return pts},
 runs(){const out=[];for(const e of this.haulers()){const t=e.task&&e.task.k==='haul'?e.task:null,r={e,t,sq:e.lsq||'',col:this.COLS[e.lsq||'']||this.COLS[''],pts:null,len:0,eta:0,prog:0};
   if(t){r.pts=this.path(e,t);let L=0;for(let i=1;i<r.pts.length;i++)L+=Math.hypot(r.pts[i].x-r.pts[i-1].x,r.pts[i].z-r.pts[i-1].z);r.len=L;
    if(!t.l0||(t.st==='to'&&!t.l0s)){t.l0=Math.max(L,t.l0||0);t.l0s=1}r.prog=clamp(1-L/Math.max(t.l0,1),0,1);r.eta=L/(e.spd*.85)}
   out.push(r)}
  return out},
 /* ---------- rendering of route ribbons ---------- */
 init(){const MV=16000;this.MV=MV;const g=new THREE.BufferGeometry();
  this.P=new Float32Array(MV*3);this.S=new Float32Array(MV);this.C=new Float32Array(MV*3);this.E=new Float32Array(MV);this.H=new Float32Array(MV);this.I=new Uint32Array(MV*3);
  const mk=(a,n)=>{const at=new THREE.BufferAttribute(a,n);at.setUsage(THREE.DynamicDrawUsage);return at};
  g.setAttribute('position',mk(this.P,3));g.setAttribute('aS',mk(this.S,1));g.setAttribute('aC',mk(this.C,3));g.setAttribute('aE',mk(this.E,1));g.setAttribute('aH',mk(this.H,1));g.setIndex(new THREE.BufferAttribute(this.I,1));g.index.setUsage(THREE.DynamicDrawUsage);
  const m=new THREE.ShaderMaterial({transparent:true,depthWrite:false,side:THREE.DoubleSide,polygonOffset:true,polygonOffsetFactor:-4,polygonOffsetUnits:-4,uniforms:{uTime:{value:0}},
   vertexShader:`attribute float aS;attribute vec3 aC;attribute float aE;attribute float aH;varying float vS;varying vec3 vC;varying float vE;varying float vH;void main(){vS=aS;vC=aC;vE=aE;vH=aH;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
   fragmentShader:`uniform float uTime;varying float vS;varying vec3 vC;varying float vE;varying float vH;void main(){
    float f=fract((vS-uTime*16.)/10.);float dash=smoothstep(0.,.1,f)*(1.-smoothstep(.55,.68,f));
    float edge=1.-smoothstep(.55,1.,abs(vE));float a=edge*(.42+.5*dash)*(.75+.25*vH);
    vec3 c=mix(vC,vec3(1.),.1*dash+.15*vH);gl_FragColor=vec4(c,min(1.,a*1.25));}`});
  this.mesh=new THREE.Mesh(g,m);this.mesh.frustumCulled=false;this.mesh.renderOrder=6;this.mesh.visible=false;scene.add(this.mesh);
  this.v3=new THREE.Vector3();this.col=new THREE.Color();
  // UI
  const st=document.createElement('style');st.textContent=`
  #lgtabs{position:fixed;top:42px;left:50%;transform:translateX(-50%);z-index:4;display:none;gap:4px}
  #lgtabs button{min-height:30px;padding:0 16px;font:600 14px Oswald,sans-serif;letter-spacing:.06em;text-transform:uppercase;opacity:.75}
  #lgtabs button.on{opacity:1;border-color:#6fd36a;color:#fff}
  #lgp{position:fixed;left:12px;top:104px;width:344px;max-height:calc(100vh - 290px);overflow:auto;z-index:4;display:none;font-size:14px}
  #lgp h4{margin:10px 0 4px;font:600 13px Oswald,sans-serif;letter-spacing:.08em;text-transform:uppercase;color:var(--dim)}
  #lgp .lh{display:flex;align-items:center;gap:6px;padding:4px 6px;margin-top:6px;background:#23241f;border-left:4px solid #9be08f}
  #lgp .lh b{flex:1}
  #lgp .lr{padding:4px 6px 5px;border-bottom:1px dashed #33342e;cursor:default}
  #lgp .lr.hov{background:#2c2e27}
  #lgp .pb{height:4px;background:#33342e;margin-top:3px;border-radius:2px}
  #lgp .pb i{display:block;height:100%;border-radius:2px}
  #lgp .eta{float:right;color:var(--dim);font-size:13px}
  #lgp button{min-height:24px;padding:0 8px;font-size:12px}
  #lgp select{font-size:13px;min-width:104px;max-width:130px}
  #lgtip{position:fixed;z-index:5;pointer-events:none;display:none;background:#14150f;border:1px solid #3d3f35;border-radius:5px;padding:6px 9px;font-size:13px;max-width:260px}`;
  document.head.appendChild(st);
  const tabs=document.createElement('div');tabs.id='lgtabs';tabs.innerHTML='<button data-t="mil">Military</button><button data-t="log">Logistics</button>';document.body.appendChild(tabs);
  const pan=document.createElement('div');pan.id='lgp';pan.className='panel';document.body.appendChild(pan);
  const tip=document.createElement('div');tip.id='lgtip';document.body.appendChild(tip);
  this.tabs=tabs;this.pan=pan;this.tip=tip;
  tabs.addEventListener('click',ev=>{const b=ev.target.closest('button');if(b)this.setTab(b.dataset.t)});
  pan.addEventListener('mouseenter',()=>this.over=true);pan.addEventListener('mouseleave',()=>{this.over=false;this.hover=null});
  pan.addEventListener('mouseover',ev=>{const r=ev.target.closest('[data-e]');this.hover=r?+r.dataset.e:null});
  pan.addEventListener('click',ev=>{const b=ev.target.closest('[data-a]');if(b)this.act(b.dataset.a);else{const r=ev.target.closest('[data-e]');if(r){const e=ents.find(x=>x.id==r.dataset.e);if(e){RC.x=e.x;RC.z=e.z}}}});
  pan.addEventListener('change',ev=>{const t=ev.target,k=t.dataset.f;if(!k)return;
   if(k==='auto')this.auto=t.checked;else if(k==='focus')this.setFocus(t.value);else if(k==='fr'||k==='to'||k==='r')this.form[k]=t.value;
   else if(k==='sq'){const e=ents.find(x=>x.id==t.dataset.id);if(e)e.lsq=t.value}this.pt=0});
  // L toggles the tabs while in the command view (the colony ledger keeps L on foot)
  addEventListener('keydown',ev=>{if(S.mode==='rts'&&ev.code==='KeyL'&&!ev.repeat&&!anyUI()&&!(ev.target&&/INPUT|SELECT|TEXTAREA/.test(ev.target.tagName))){ev.stopImmediatePropagation();ev.preventDefault();this.setTab(this.tab==='log'?'mil':'log')}},true);
  addEventListener('mousemove',ev=>{if(this.tip.style.display==='block'){this.tip.style.left=Math.min(ev.clientX+14,innerWidth-270)+'px';this.tip.style.top=(ev.clientY+14)+'px'}});
  this.pt=0},
 setTab(t){this.tab=t;this.pt=0},
 act(a){const [k,v]=a.split(':');const sl=sel.filter(e=>e!==P);
  if(k==='assign'){if(!sl.length)return log('Select some people first.');this.assign(sl,v||this.SQ[0]);log(`${sl.length} assigned to logistics${v?' ('+v+')':''}.`,'#6fd36a')}
  else if(k==='selsq'){const m=this.haulers().filter(e=>(e.lsq||'')===v);sel.forEach(e=>e.sel=false);sel=m;m.forEach(e=>e.sel=true)}
  else if(k==='standsq'){this.standDown(this.haulers().filter(e=>(e.lsq||'')===v));log('Squad stood down.')}
  else if(k==='stand'){const e=ents.find(x=>x.id==v);if(e)this.standDown([e])}
  else if(k==='unroute'){const e=ents.find(x=>x.id==v);if(e)e.route=null}
  else if(k==='run'){const F=this.form,fr=bases.find(b=>b.id==F.fr)||null,to=bases.find(b=>b.id==F.to);if(!to)return log('Pick a destination.');
   const who=sl.length?sl:this.haulers();if(!who.length)return log('No one to send: assign haulers first.');
   if(sl.length)this.assign(sl,sl[0].lsq||this.SQ[0]);this.setRoute(who,fr,to,F.r||null);log(`Standing run set for ${who.length}: ${fr?fr.name:'anywhere'} → ${to.name}.`,'#6fd36a')}
  else if(k==='team'){const m=COL.filter(e=>e!==P&&e.team===v);sel.forEach(e=>e.sel=false);sel=m;m.forEach(e=>e.sel=true)}
  else if(k==='setteam'){const [t]=[v];if(!sl.length)return log('Select some people first.');sl.forEach(e=>e.team=t)}
  this.pt=0},
 /* ---------- panel contents ---------- */
 fmt(s){s=Math.max(0,Math.round(s));return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')},
 cargo(t){return t?(t.st==='to'?`Pick up ${t.amt} ${t.r} at ${t.fr.name}`:`Carrying ${t.got} ${t.r}`)+` → ${t.to.name}`:''},
 milHTML(){let h='<h4>Squads</h4>';const T=this.TEAMS;let any=false;
  for(const t of T){const m=COL.filter(e=>e!==P&&!e.dead&&e.team===t);if(!m.length)continue;any=true;
   const hp=Math.round(100*m.reduce((s,e)=>s+e.hp/e.max,0)/m.length),ord={};for(const e of m){const k=e.order?e.order.t:JOBS[e.job]||e.job;ord[k]=(ord[k]||0)+1}
   h+=`<div class="lh"><b>${t[0].toUpperCase()+t.slice(1)} · ${m.length}</b><span class="sm">${hp}% hp</span><button data-a="team:${t}">Select</button></div><div class="sm" style="padding:2px 6px">${Object.entries(ord).map(([k,n])=>n+' '+k).join(' · ')}</div>`}
  if(!any)h+='<div class="sm">No squads yet. Select people, then pick a team below (or say "you are team alpha").</div>';
  const un=COL.filter(e=>e!==P&&!e.dead&&!e.team).length;h+=`<div class="sm" style="margin-top:6px">${un} not in a squad</div>`;
  h+='<h4>Put selected in</h4><div>'+T.map(t=>`<button data-a="setteam:${t}">${t[0].toUpperCase()+t.slice(1)}</button>`).join(' ')+'</div>';return h},
 logHTML(){const rs=this.runsC,op=this.opps(),hs=rs.length,sl=sel.filter(e=>e!==P).length;
  let h=`<label class="sm" style="display:flex;gap:6px;align-items:center"><input type="checkbox" data-f="auto" ${this.auto?'checked':''}> Autonomous: workers are hired and pick the best run themselves</label>`;
  h+=`<div style="margin-top:6px" class="sm">Priority <select data-f="focus"><option value="">Best yield</option>${RES.map(r=>`<option value="${r}" ${this.focus===r?'selected':''}>${RI[r].n}</option>`).join('')}</select> · ${hs} hauler${hs===1?'':'s'} · ${op.length} run${op.length===1?'':'s'} waiting</div>`;
  const grp={};for(const r of rs)(grp[r.sq]=grp[r.sq]||[]).push(r);
  const order=['',...this.SQ].filter(s=>grp[s]);
  if(!order.length)h+='<div class="sm" style="margin-top:8px">No haulers yet.'+(bases.length<2?' Haul runs need two bases.':this.auto?' The manager will hire some when a base runs short.':'')+'</div>';
  for(const s of order){const c=this.COLS[s]||this.COLS[''];
   h+=`<div class="lh" style="border-left-color:${c}"><b>${s||'Unassigned'} · ${grp[s].length}</b><button data-a="selsq:${s}">Select</button><button data-a="standsq:${s}">Stand down</button></div>`;
   for(const r of grp[s]){const e=r.e,t=r.t;
    h+=`<div class="lr ${this.hover===e.id||this.hline===e.id?'hov':''}" data-e="${e.id}"><b>${e.name}</b>${e.auto?' <span class="sm">auto</span>':''}<span class="eta">${t?'ETA '+this.fmt(r.eta):''}</span><div class="sm">${t?this.cargo(t):e.status||'Idle'}</div>${t?`<div class="pb"><i style="width:${Math.round(r.prog*100)}%;background:${r.col}"></i></div>`:''}
     <div style="margin-top:3px"><select data-f="sq" data-id="${e.id}">${['',...this.SQ].map(q=>`<option value="${q}" ${q===(e.lsq||'')?'selected':''}>${q||'Unassigned'}</option>`).join('')}</select> ${e.route?`<button data-a="unroute:${e.id}">Clear pinned run</button>`:''}<button data-a="stand:${e.id}">Stand down</button></div></div>`}}
  h+='<h4>Waiting runs (best yield first)</h4>';
  h+=op.slice(0,5).map(o=>`<div class="row"><span><i style="display:inline-block;width:8px;height:8px;border-radius:50%;background:${RI[o.r].css}"></i> ${o.amt} ${o.r}: ${o.fr.name} → ${o.to.name}</span><span class="sm">${o.y.toFixed(1)}</span></div>`).join('')||'<div class="sm">Every base has what it needs.</div>';
  h+=`<h4>People</h4><button data-a="assign:${this.SQ[0]}" ${sl?'':'disabled'}>Make selected (${sl}) haulers</button>`;
  h+=`<h4>Pin a standing run</h4><div class="sm"><select data-f="fr"><option value="">Anywhere</option>${bases.map(b=>`<option value="${b.id}" ${this.form.fr==b.id?'selected':''}>${b.name}</option>`).join('')}</select> → <select data-f="to"><option value="">Pick…</option>${bases.map(b=>`<option value="${b.id}" ${this.form.to==b.id?'selected':''}>${b.name}</option>`).join('')}</select> <select data-f="r"><option value="">Anything</option>${RES.map(r=>`<option value="${r}" ${this.form.r===r?'selected':''}>${RI[r].n}</option>`).join('')}</select> <button data-a="run:">Send ${sl?'selected':'all haulers'}</button></div>`;
  return h},
 /* ---------- per frame ---------- */
 update(dt){if(!this.mesh)this.init();
  const rts=S.mode==='rts',lg=rts&&this.tab==='log';
  const vis=rts?'':'none';if(this.tabs.style.display!==(rts?'flex':'none'))this.tabs.style.display=rts?'flex':'none';
  if(this.pan.style.display!==(rts?'block':'none'))this.pan.style.display=rts?'block':'none';
  this.mesh.visible=lg;
  this.stick-=dt;if(this.stick<=0){this.stick=5;this.staff()}
  if(!rts){this.tip.style.display='none';return}
  this.pump();
  this.ptick-=dt;
  if(lg||this.ptick<=0){this.runsC=this.runs()}
  if(this.ptick<=0){this.ptick=.5;const ae=document.activeElement;if(!(ae&&/SELECT|INPUT/.test(ae.tagName)&&this.pan.contains(ae))||this.pt===0){
    const sc=this.pan.scrollTop;this.pan.innerHTML=this.tab==='log'?this.logHTML():this.milHTML();this.pan.scrollTop=sc;this.pt=1}
   for(const b of this.tabs.children)b.classList.toggle('on',b.dataset.t===this.tab)}
  if(this.pt===0)this.ptick=0;
  if(lg)this.draw()
  else this.tip.style.display='none'},
 draw(){const rs=this.runsC.filter(r=>r.pts&&r.pts.length>1),P_=this.P,w0=Math.max(.9,RC.h*.006);let nv=0,ni=0;
  this.mesh.material.uniforms.uTime.value=performance.now()/1000;
  let best=null,bd=14;const mx=S.mx,my=S.my,hv=this.hover,hasMouse=!this.over&&mx!=null;
  for(const r of rs){const hot=hv===r.e.id||this.hline===r.e.id,w=w0*(hot?1.7:1);
   // resample so the ribbon hugs the hills
   const R=[];let s=0,prev=null;for(const p of r.pts){if(prev){const d=Math.hypot(p.x-prev.x,p.z-prev.z),n=Math.max(1,Math.ceil(d/4));for(let k=1;k<=n;k++){const u=k/n;R.push({x:prev.x+(p.x-prev.x)*u,z:prev.z+(p.z-prev.z)*u,s:s+d*u})}s+=d}else R.push({x:p.x,z:p.z,s:0});prev=p}
   if(R.length<2||nv+R.length*2>=this.MV-4)continue;this.col.set(r.col);const base=nv;
   for(let i=0;i<R.length;i++){const a=R[Math.max(0,i-1)],b=R[Math.min(R.length-1,i+1)];let tx=b.x-a.x,tz=b.z-a.z;const l=Math.hypot(tx,tz)||1;tx/=l;tz/=l;const nx=-tz*w,nz=tx*w,y=groundY(R[i].x,R[i].z)+.9;
    for(let k=0;k<2;k++){const sg=k?-1:1,o=nv++;P_[o*3]=R[i].x+nx*sg;P_[o*3+1]=y;P_[o*3+2]=R[i].z+nz*sg;this.S[o]=R[i].s;this.C[o*3]=this.col.r;this.C[o*3+1]=this.col.g;this.C[o*3+2]=this.col.b;this.E[o]=sg;this.H[o]=hot?1:0}
    if(i<R.length-1){const a0=base+i*2;this.I[ni++]=a0;this.I[ni++]=a0+1;this.I[ni++]=a0+2;this.I[ni++]=a0+1;this.I[ni++]=a0+3;this.I[ni++]=a0+2}}
   if(hasMouse&&r.t){for(let i=0;i<R.length-1;i+=2){this.v3.set(R[i].x,groundY(R[i].x,R[i].z)+.9,R[i].z).project(cam);const sx=(this.v3.x*.5+.5)*innerWidth,sy=(-this.v3.y*.5+.5)*innerHeight,d=Math.hypot(sx-mx,sy-my);if(d<bd&&this.v3.z<1){bd=d;best=r}}}}
  const g=this.mesh.geometry;g.setDrawRange(0,ni);for(const a of['position','aS','aC','aE','aH'])g.attributes[a].needsUpdate=true;g.index.needsUpdate=true;
  const prevH=this.hline;this.hline=best?best.e.id:null;
  if(best){const t=best.t;this.tip.innerHTML=`<b style="color:${best.col}">${best.sq||'Unassigned'}</b> · ${best.e.name}<br>${this.cargo(t)}<br>ETA ${this.fmt(best.eta)} · ${Math.round(best.len)} m · ${Math.round(best.prog*100)}% done`;this.tip.style.display='block';this.tip.style.left=Math.min(mx+14,innerWidth-270)+'px';this.tip.style.top=(my+14)+'px'}
  else this.tip.style.display='none';
  if(prevH!==this.hline)this.ptick=0}
};
