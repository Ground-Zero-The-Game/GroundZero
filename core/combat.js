'use strict';
/* ================= combat ================= */
const TRM=256,trA=[],trGeo=new THREE.BufferGeometry();trGeo.setAttribute('position',new THREE.BufferAttribute(new Float32Array(TRM*6),3));trGeo.setAttribute('color',new THREE.BufferAttribute(new Float32Array(TRM*6),3));
const trL=new THREE.LineSegments(trGeo,new THREE.LineBasicMaterial({vertexColors:true}));trL.frustumCulled=false;scene.add(trL);
function tracer(a,b,col){if(trA.length>=TRM)trA.shift();trA.push({ax:a.x,az:a.z,ay:a.y||0,by:b.y||0,bx:b.x,bz:b.z,c:col,t:.07})}
function drawTracers(dt){for(let i=trA.length-1;i>=0;i--){trA[i].t-=dt;if(trA[i].t<=0)trA.splice(i,1)}const p=trGeo.attributes.position.array,c=trGeo.attributes.color.array;
 trA.forEach((t,i)=>{const o=i*6,k=ccol(t.c);p[o]=t.ax;p[o+1]=1.2+t.ay;p[o+2]=t.az;p[o+3]=t.bx;p[o+4]=1.15+t.by;p[o+5]=t.bz;c[o]=c[o+3]=k.r;c[o+1]=c[o+4]=k.g;c[o+2]=c[o+5]=k.b});
 trGeo.setDrawRange(0,trA.length*2);trGeo.attributes.position.needsUpdate=trGeo.attributes.color.needsUpdate=true}
function alertZ(e){if(S.clock<e.alT)return;e.alT=S.clock+.8;for(const z of hQuery(e.x,e.z,30))if(z.zed&&!z.dead&&!z.tgt)z.raid={x:e.x+R(-4,4),z:e.z+R(-4,4),lv:e.lv}}
function fire(a,t,dmg,acc){WEAP.muzzle(a);tracer(a,t,a.fac==='you'?0xfff0b0:0xffb080);bang(Math.max(0,1-dist(a,P)/50)*.5);if(a.fac==='you')alertZ(a);if(Math.random()<acc)hurt(t,dmg,a)}
function hurt(t,dmg,src){if(t.dead)return;t.hp-=dmg;t.hit=.15;if(t===P)S.flash=.5;if(t.sleeping)t.sleeping=false;
 if(src&&src.fac==='you'&&!t.zed&&t.fac!=='you'){adjRep(t.fac,-4);t.trust-=10;t.tgt=src}
 if(t.hp<=0)kill(t,src)}
function cancelTask(e){const t=e.task;if(!t)return;
 if(t.k==='haul'){if(t.st==='to')t.fr.reserved[t.r]-=t.amt;t.to.inbound[t.r]-=t.amt}
 if(t.k==='scav'&&t.s&&t.st!=='back')t.s.claim=Math.max(0,t.s.claim-1);e.task=null}
function kill(t,src){t.dead=true;WEAP.onKill(t);if(CORPSES.length>=260)CORPSES.shift();t.look=HUM.look(t);CORPSES.push({id:t.id,zed:t.zed,col:t.col,lk:t.lk,lkc:t.lkc,x:t.x,y:t.y,z:t.z,ry:t.ry+R(-.6,.6),lv:t.lv,B:t.B,t:0,down:Math.random()<.5,ph:0,hit:0});if(t.sel){t.sel=false;sel=sel.filter(x=>x!==t)}
 if(t.zed){S.kills++;if(src&&src.fac==='you'){const v=t.tgt;if(v&&!v.dead&&!v.zed&&v.fac!=='you'&&dist(v,t)<5){v.trust+=12;if(Math.random()<.4)log(`${v.name} (${FAC[v.fac].name}) saw you save them.`,FAC[v.fac].css)}
   const seen=new Set();for(const o of hQuery(t.x,t.z,25))if(!o.dead&&!o.zed&&o.fac!=='you'&&dist(o,t)<25)seen.add(o.fac);seen.forEach(f=>adjRep(f,1.2))}}
 else if(t.fac==='you'){cancelTask(t);if(t.home&&t.home.cap)t.home.deaths++;if(t.inv&&wt(t.inv)>=1)addCrate(t.x,t.z,{...t.inv,drop:1});
   if(t!==P)log(`${t.name} was killed${t.home&&t.home.name?' ('+t.home.name+')':''}.`,'#e0573f')}
 else if(src&&src.fac==='you'){log(`You killed ${t.name} of the ${FAC[t.fac].name}.`,FAC[t.fac].css);adjRep(t.fac,-20);
   for(const f of FL)if(f!==t.fac){const r=frel(f,t.fac);if(r>0)adjRep(f,-8);else if(r<-25)adjRep(f,6)}}
 if(t===P)playerDown()}
function playerDown(){const col=COL.filter(e=>e!==P&&!e.dead);
 if(col.length){col.sort((a,b)=>((b.crew?1:0)-(a.crew?1:0))||(dist(a,P)-dist(b,P)));const n=col[0];log(`You fell. You carry on as ${n.name}.`,'#e0573f');possess(n)}
 else{let p=null;for(let i=0;i<60&&!p;i++){const q=i<20&&bases.length?freePt(pick(bases).x,pick(bases).z,8):freePt(R(-HALF+20,HALF-20),R(-HALF+20,HALF-20),5);if(!hQuery(q.x,q.z,40).some(z=>z.zed&&!z.dead))p=q}p=p||{x:0,z:0};
  P=spawn(false,'you',p.x,p.z);P.name='You';initCol(P);P.crew=true;P.home=homeBase();P.inv.food=2;P.inv.water=2;P.ammo=20;P.amax=150;P.gren=4;P.hp=P.max;COL.push(P);log('You blacked out and came to somewhere quiet, with a few rounds.','#e0573f')}}
function possess(n){if(P&&!P.dead){P.order=null;P.sleeping=false}cancelTask(n);n.oq=[];n.crew=true;P=n;P.amax=Math.max(P.amax,150);n.order=S.mode==='rts'?{t:'hold',x:n.x,z:n.z,lv:n.lv}:null;n.sleeping=false}
function findTgt(e,night){const r=e.zed?(night?32:20):e.rng||RNG+2;let best=null,bd=r*r;
 for(const o of hQuery(e.x,e.z,r)){if(o.dead||o===e)continue;const dx=o.x-e.x,dz=o.z-e.z,d=dx*dx+dz*dz;if(d<bd&&hostile(e,o)&&(e.zed?(o.lv===e.lv||d<196):los(e,o))){best=o;bd=d}}return best}
const zNear=(e,r)=>{let n=0;for(const z of hQuery(e.x,e.z,r))if(z.zed&&!z.dead&&Math.abs(z.x-e.x)<r&&Math.abs(z.z-e.z)<r)n++;return n};

/* ================= UI helpers ================= */
const LOGALL=[];
function log(s,c,say){LOGALL.push(`[${S.day}.${Math.floor(S.time*100)}] ${s}`);if(LOGALL.length>4000)LOGALL.splice(0,1000);const d=document.createElement('div');d.textContent=s;if(c)d.style.color=c;if(say)d.className='say';$('log').prepend(d);while($('log').children.length>4)$('log').lastChild.remove();setTimeout(()=>d.classList.add('old'),7000);setTimeout(()=>d.remove(),8500)}
function lockMouse(){try{const p=cvs.requestPointerLock();if(p&&p.catch)p.catch(()=>{S.lockFail=true})}catch(e){S.lockFail=true}}
const locked=()=>document.pointerLockElement===cvs;
const unlock=()=>{if(document.exitPointerLock&&locked())document.exitPointerLock()};
document.addEventListener('pointerlockerror',()=>S.lockFail=true);

/* ================= movement ================= */
let DT=0,NIGHT=false,SLEEPT=false;
function moveTo(e,x,z,sp){let dx=x-e.x,dz=z-e.z;const d=Math.hypot(dx,dz);if(d<.08)return;dx/=d;dz/=d;
 if(e.unst>0){const a=1.2*e.side,c=Math.cos(a),s=Math.sin(a);const nx=dx*c-dz*s;dz=dx*s+dz*c;dx=nx}
 e.cs=Math.min(sp,(e.cs||sp*.3)+sp*DT*3.5);const st=Math.min(d,e.cs*DT);e.x+=dx*st;e.z+=dz*st;e.face=Math.atan2(dx,dz);e.mv=1;e.want=true}
function clearTo(e,x,z){if(S.clock<e.lcT&&Math.abs(e.lcX-x)<1&&Math.abs(e.lcZ-z)<1&&e.lcL===e.lv)return e.lcOk;e.lcT=S.clock+.3;e.lcX=x;e.lcZ=z;e.lcL=e.lv;return e.lcOk=gridLos(e.x,e.z,x,z,e.lv)}
// walk to (x,z) on floor lv: straight when the way is open, otherwise along an A* path that may use stairs
function nav(e,x,z,sp,lv=0){const d=Math.hypot(x-e.x,z-e.z);
 if(lv===e.lv&&(d<1.5||(d<40&&clearTo(e,x,z)))){e.path=null;return moveTo(e,x,z,sp)}
 if(!e.path||Math.hypot(e.pd.x-x,e.pd.z-z)>4||e.pd.lv!==lv||e.repath){if(S.pathBudget>0){S.pathBudget--;e.repath=false;e.path=astar(e.x,e.z,e.lv,x,z,lv)||[{x,z,lv}];e.pi=0;e.pd={x,z,lv}}else if(lv===e.lv||!e.path)return moveTo(e,x,z,sp)}
 const P2=e.path;let w=P2[e.pi];
 for(;;){if(!w||e.pi>=P2.length-1)break;const nx=P2[e.pi+1];
  if(w.p&&(w.lv??0)!==e.lv&&(nx.lv??0)===e.lv){e.pi++;w=nx;continue}   // took the stairs already
  if((w.lv??0)===e.lv&&Math.hypot(w.x-e.x,w.z-e.z)<(w.p||nx.p?.5:1.3)){e.pi++;w=nx;continue}break}
 if(!w.p&&(w.lv??0)!==e.lv)e.repath=true;
 moveTo(e,w.x,w.z,sp)}
function wgoal(e,cx,cz,rad){if(e.wait>0){e.wait-=DT;return null}
 if(!e.wp||dist(e,e.wp)<1.2){if(e.wp){e.wp=null;e.wait=R(1,5);return null}e.wp=freePt(cx,cz,rad,0,e.lv)}return e.wp}
const at=(e,g,r)=>dist(e,g)<r&&e.lv===(g.lv||0);
// stairs: climbing past 78% puts you on the floor above; dropping under 70% puts you back down
function levelUpdate(e){const st=stairFor(e.x,e.z,e.lv);
 if(st){const t=stT(st,e.x,e.z);if(e.lv===st.lv&&t>.78&&st.lv+1<=st.B.top){e.lv=st.lv+1;e.B=st.B}else if(e.lv===st.lv+1&&t<.7)e.lv=st.lv;e.y=st.lv*FH+clamp(t/.8,0,1)*FH}
 else e.y=e.lv?e.lv*FH:groundY(e.x,e.z);
 if(e.lv>0&&!roomAt(e.x,e.z,e.lv)){e.x=e.ox;e.z=e.oz}
 if(e.lv>0&&!st&&!floorOK(e.x,e.z,e.lv)){e.lv--;e.y=e.lv*FH;hurt(e,12,null)}}
// doors open for people and swing shut behind them; zombies have to break them down, or come through the glass
function doorTick(dt){for(const e of ents){if(e.dead||e.zed)continue;for(const d of bucket(dmap,e.x,e.z)){if(d.open||d.broken||d.lv!==e.lv)continue;if(Math.abs(e.x-d.x)<1.5&&Math.abs(e.z-d.z)<1.5){d.open=true;d.hold=2.5;openDoors.add(d);doorDirty=true}}}
 for(const d of openDoors){d.hold-=dt;if(d.hold>0)continue;if(hQuery(d.x,d.z,1.6).some(o=>!o.dead&&o.lv===d.lv&&Math.abs(o.x-d.x)<1.3&&Math.abs(o.z-d.z)<1.3)){d.hold=.8;continue}d.open=false;openDoors.delete(d);doorDirty=true}}
function bashHit(o,e){o.hp-=(o.kd==='door'?9:6)*(o.barr?.2:1);e.face=Math.atan2(o.x-e.x,o.z-e.z);if(o.hp>0||o.broken)return;o.broken=true;
 if(o.kd==='win'){winDirty=true;if(o.lv===0)navPatch(o.x-1,o.z-1,o.x+1,o.z+1,0)}else{doorDirty=true;o.open=false;openDoors.delete(o)}
 const d=Math.hypot(o.x-P.x,o.z-P.z);bang(Math.max(0,1-d/40)*.7);if(d<30&&S.clock>(S.brkT||0)){S.brkT=S.clock+4;log(o.kd==='win'?'Glass shatters nearby. They are coming in through a window.':'A door splinters nearby. They are inside.','#e0573f')}}

