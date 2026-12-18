'use strict';
// Weapons thread: the weapon database, attachments and model mounting.
// Stats: dmg per hit, rng metres, rpm rounds/min, mag size, spread (deg), pel pellets, w weight kg, cls class, hand 1|2.
// Attachment slots on every gun: scope, muzzle, grip, stock. Models are Quaternius glb in assets/quaternius/guns.
const WEAP={
 DIR:'assets/quaternius/guns/Ultimate%20Gun%20Pack%20-%20July%202019/FBX/',
 // id -> stats + model file. Real-ish numbers, tuned for the prototype's 46m engagement range.
 W:{
  pistol:   {n:'Pistol',        m:'Pistol_1',          cls:'pistol',  dmg:24,rng:30, rpm:300,mag:15,spr:2.5,pel:1,w:1.0,hand:1,slots:['scope','muzzle']},
  pistol2:  {n:'Heavy Pistol',  m:'Pistol_3',          cls:'pistol',  dmg:34,rng:32, rpm:220,mag:8, spr:2.2,pel:1,w:1.3,hand:1,slots:['scope','muzzle']},
  revolver: {n:'Revolver',      m:'Revolver_1',        cls:'pistol',  dmg:48,rng:36, rpm:110,mag:6, spr:1.6,pel:1,w:1.2,hand:1,slots:['muzzle']},
  smg:      {n:'SMG',           m:'SubmachineGun_1',   cls:'smg',     dmg:20,rng:28, rpm:800,mag:30,spr:3.5,pel:1,w:2.8,hand:2,slots:['scope','muzzle','grip']},
  smg2:     {n:'Compact SMG',   m:'SubmachineGun_3',   cls:'smg',     dmg:18,rng:25, rpm:900,mag:25,spr:4.0,pel:1,w:2.2,hand:2,slots:['scope','muzzle','grip']},
  ar:       {n:'Assault Rifle', m:'AssaultRifle2_1',   cls:'rifle',   dmg:34,rng:46, rpm:400,mag:30,spr:2.0,pel:1,w:3.6,hand:2,slots:['scope','muzzle','grip','stock']},
  ak:       {n:'AK Rifle',      m:'AssaultRifle_1',    cls:'rifle',   dmg:40,rng:44, rpm:560,mag:30,spr:2.6,pel:1,w:3.8,hand:2,slots:['scope','muzzle','grip']},
  bullpup:  {n:'Bullpup',       m:'Bullpup_1',         cls:'rifle',   dmg:32,rng:46, rpm:650,mag:30,spr:1.8,pel:1,w:3.4,hand:2,slots:['scope','muzzle','grip']},
  shotgun:  {n:'Shotgun',       m:'Shotgun_1',         cls:'shotgun', dmg:12,rng:16, rpm:70, mag:6, spr:7.0,pel:8,w:3.5,hand:2,slots:['muzzle','grip']},
  sawedoff: {n:'Sawed-Off',     m:'Shotgun_SawedOff',  cls:'shotgun', dmg:14,rng:10, rpm:90, mag:2, spr:9.0,pel:8,w:1.8,hand:2,slots:[]},
  sniper:   {n:'Sniper Rifle',  m:'SniperRifle_1',     cls:'sniper',  dmg:110,rng:90,rpm:45, mag:5, spr:.4, pel:1,w:5.0,hand:2,slots:['muzzle','bipod']}
 },
 // Attachments: file, slot, and stat modifiers (multipliers unless noted). off = local offset on the gun [x,y,z] (tuned per class in OFF).
 A:{
  scope1:  {n:'Red-dot Scope', m:'Accessories/Scope_1',   slot:'scope', rng:1.1,spr:.9},
  scope2:  {n:'Mid Scope',     m:'Accessories/Scope_2',   slot:'scope', rng:1.3,spr:.8},
  scope3:  {n:'Long Scope',    m:'Accessories/Scope_3',   slot:'scope', rng:1.6,spr:.6},
  sil:     {n:'Suppressor',    m:'Accessories/Silencer_1',slot:'muzzle',loud:.25,rng:.95},
  silLong: {n:'Long Suppressor',m:'Accessories/Silencer_long',slot:'muzzle',loud:.15,rng:.9},
  grip:    {n:'Foregrip',      m:'Accessories/Grip',      slot:'grip',  spr:.8},
  bipod:   {n:'Bipod',         m:'Accessories/Bipod',     slot:'bipod', spr:.7},
  stock:   {n:'Stock',         m:'Accessories/Stock',     slot:'stock', spr:.85}
 },
 _cache:{},_loader:null,
 get(id){return this.W[id]||this.W.pistol},
 // Which gun an entity carries: e.gun if set, else a stable pick from its id (player: assault rifle).
 POOL:['ar','ak','bullpup','smg','ar','pistol2'],
 gunFor(e){if(!e)return 'ar';if(e.gun)return e.gun;if(e===P)return 'ar';return this.loadout?this.loadout(e).gun:this.POOL[(e.id|0)%this.POOL.length]},
 // Final stats of an entity's gun with its attachments applied. e.gun='ar', e.att=['scope2','sil'].
 of(e){const b=this.get(this.gunFor(e)),s=Object.assign({},b);s.cd=60/b.rpm;s.loud=1;
  for(const a of (e&&e.att)||[]){const A=this.A[a];if(!A||!b.slots.includes(A.slot))continue;
   if(A.rng)s.rng*=A.rng;if(A.spr)s.spr*=A.spr;if(A.loud)s.loud*=A.loud}
  return s},
 // Load a model once (async), then clone it for each use. cb(clone) fires when ready; also returns clone if already cached.
 load(file,cb){const c=this._cache;if(c[file]&&c[file].obj){const o=c[file].obj.clone();cb&&cb(o);return o}
  if(c[file]){c[file].q.push(cb);return null}
  c[file]={q:[cb],obj:null};
  (this._loader=this._loader||new THREE.GLTFLoader()).load(this.DIR+file+'.glb',g=>{
   g.scene.traverse(o=>{if(o.isMesh){o.castShadow=true;if(o.material){o.material.flatShading=true;o.material.metalness=Math.min(o.material.metalness||0,.3);o.material.needsUpdate=true}}});
   c[file].obj=g.scene;for(const f of c[file].q)f&&f(g.scene.clone());c[file].q=[]},undefined,()=>console.warn('weapon model missing',file));
  return null},
 // Build a gun (with attachments) as a THREE.Group, async-filled. Barrel points along +Z, grip at origin. Hook for Characters:
 // parent it to the right-hand bone (or e.mesh) and keep it there.
 // ---- Models. Every pack model shares one scale and one frame: origin at the grip, barrel along +X, up +Y; attachments are authored to snap on at their own origin.
 // So guns are NOT rescaled per class (that mismatched sizes); one global SCALE turns pack units into metres (M4 = 0.85 m). FIX: models authored at the wrong size.
 SCALE:.165,FIX:{},
 _anc:{},
 // Anchor points of a model in its native frame (cached): extent plus height queries over a slice of the barrel axis.
 anchors(file,o){let A=this._anc[file];if(A)return A;o.updateMatrixWorld(true);const V=[],v=new THREE.Vector3();
  // vertices plus points along long triangle edges, so thin tubes (barrels) have samples all along their length
  o.traverse(m=>{if(m.isMesh){const p=m.geometry.attributes.position,ix=m.geometry.index,P=[];for(let i=0;i<p.count;i++){v.fromBufferAttribute(p,i).applyMatrix4(m.matrixWorld);P.push(v.x,v.y,v.z);V.push(v.x,v.y,v.z)}
   if(ix)for(let t=0;t<ix.count;t+=3)for(let e=0;e<3;e++){const a=ix.getX(t+e)*3,b=ix.getX(t+(e+1)%3)*3,L=Math.abs(P[a]-P[b]);if(L>.15){const n=Math.ceil(L/.1);for(let k=1;k<n;k++){const f=k/n;V.push(P[a]+(P[b]-P[a])*f,P[a+1]+(P[b+1]-P[a+1])*f,P[a+2]+(P[b+2]-P[a+2])*f)}}}}});
  let mn=1e9,Mx=-1e9,my=1e9,My=-1e9;for(let i=0;i<V.length;i+=3){mn=Math.min(mn,V[i]);Mx=Math.max(Mx,V[i]);my=Math.min(my,V[i+1]);My=Math.max(My,V[i+1])}
  const win=(x0,x1)=>{let lo=1e9,hi=-1e9;for(let i=0;i<V.length;i+=3)if(V[i]>=x0&&V[i]<=x1){lo=Math.min(lo,V[i+1]);hi=Math.max(hi,V[i+1])}return lo>hi?[my,My]:[lo,hi]};
  return this._anc[file]=A={minX:mn,maxX:Mx,minY:my,maxY:My,top:(x,r=.3)=>win(x-r,x+r)[1],bot:(x,r=.3)=>win(x-r,x+r)[0],mid:(x,r=.3)=>{const w=win(x-r,x+r);return(w[0]+w[1])/2}}},
 // Where an attachment's origin goes on a gun (native frame): [x,y,z, flipX]. Flipped parts hang below the rail instead of standing on it.
 slotPoint(A,slot){const M=A.maxX,m=A.minX;
  switch(slot){
   case 'scope':{const x=M*.33;return [x,A.top(x)-.03,0,0]}
   case 'muzzle':return [M-.08,A.mid(M-.1,.12),0,0];
   case 'grip':{const x=M*.58;return [x,A.bot(x,.25)+.02,0,1]}
   case 'light':{const x=M*.8;return [x,A.bot(x,.2)+.02,0,1]}
   case 'bipod':{const x=M*.68;return [x,A.bot(x,.3)+.06,0,0]}
   case 'bayonet':return [M-.55,A.bot(M-.45,.2)+.08,0,0];
   case 'stock':return [m+.04,A.top(m+.15,.2)-.1,0,0]}
  return [0,0,0,0]},
 // Build a gun (with attachments) as a Group, async-filled. In the group: metres, barrel along +Z, up +Y, origin at the grip.
 build(id,att){const g=new THREE.Group(),d=this.get(id);g.name='gun:'+id;
  this.load(d.m,o=>{
   const w=new THREE.Group(),S=this.SCALE*(this.FIX[d.m]||1);w.add(o);const A=this.anchors(d.m,o);
   w.scale.setScalar(S);w.rotation.y=-Math.PI/2;g.add(w); // native +X (barrel) -> +Z
   // box of the bare gun in group space: (x,y,z)native -> (-z,y,x)*S
   g.userData.box=new THREE.Box3(new THREE.Vector3(-.2*S,A.minY*S,A.minX*S),new THREE.Vector3(.2*S,A.maxY*S,A.maxX*S));
   g.userData.muz=[0,A.mid(A.maxX-.1,.12)*S,A.maxX*S];g.userData.grip=[0,0,0];
   for(const a of att||[]){const T=this.A[a];if(!T||!d.slots.includes(T.slot))continue;
    this.load(T.m,p=>{const q=new THREE.Group();q.add(p);const pt=this.slotPoint(A,T.slot);q.position.set(pt[0],pt[1],pt[2]);if(pt[3])q.rotation.x=Math.PI;w.add(q)})}});
  return g},
 // ---- Held guns (hook for characters/people.js `put`). The voxel rifle is bone 17 in the people shader; this reproduces its chain on the CPU
 // (same maths as the vertex shader) so a real model can sit exactly where the voxel rifle would. Close and mid range (LOD 0-1), standing people.
 MAXHELD:24,_f:0,_held:[],
 _M:new THREE.Matrix4(),_Mb:new THREE.Matrix4(),_T:new THREE.Matrix4(),_V:new THREE.Vector3(),
 // Body-space matrix of the rifle bone for an entity (feet origin, unscaled), into this._Mb.
 boneMatrix(e){const aim=Math.min(1,Math.max(0,e.aimW||0)),wk=Math.min(1,Math.max(0,e.gait||0)),rn=Math.min(1,Math.max(0,(e.gait||0)-1)),ph=e.ph||0,sL=Math.sin(ph),cL=Math.cos(ph);
  const Ah=wk*(.42+(.72-.42)*rn),thL=Ah*sL+rn*.12,thR=-Ah*sL+rn*.12,kf=q=>.05+wk*(.6+(1.35-.6)*rn)*Math.pow(Math.max(0,Math.cos(q)),1.5),kL=kf(ph+.8),kR=kf(ph+.8+3.14159);
  const pY=Math.max(.37*Math.cos(thL)+.375*Math.cos(thL-kL),.37*Math.cos(thR)+.375*Math.cos(thR-kR))+.12;
  const lean=.03*wk+.2*rn+aim*.04,pvY=-wk*.13*sL*.5,pvZ=wk*.035*cL,chY=-aim*.35;
  const M=this._Mb.identity(),T=this._T,rx=a=>T.makeRotationX(a),ry=a=>T.makeRotationY(a),rz=a=>T.makeRotationZ(a);
  const mix=(a,b)=>a+(b-a)*aim;
  // leaf -> root, each step: rotate then translate (premultiply)
  M.premultiply(rx(mix(.6,0)));M.premultiply(ry(mix(.6,.35)));M.premultiply(T.makeTranslation(mix(-.078,-.047),mix(-.062,.2),mix(.233,.354)));
  M.premultiply(rz(0));M.premultiply(rx(lean*.45));M.premultiply(ry(chY));M.premultiply(T.makeTranslation(0,.2,0));
  M.premultiply(rx(lean*.45));M.premultiply(ry(chY*.3));M.premultiply(T.makeTranslation(0,.1,0));
  M.premultiply(rz(pvZ));M.premultiply(ry(pvY));M.premultiply(T.makeTranslation(0,pY,0));return M},
 begin(){this._f++},
 // Called from HUM.put for a standing person at full detail. Returns true if a real gun model now stands in for the voxel rifle.
 mount(e,x,y,z,yaw,sc){if(e.zed||!this.get(this.gunFor(e))||this._n>=this.MAXHELD)return false;
  const id=this.gunFor(e),key=id+'|'+((e.att||[]).join());let g=e._wg;
  if(!g||g.userData.key!==key){if(g)scene.remove(g);g=e._wg=this.build(id,e.att);g.userData.key=key;g.userData.e=e;g.visible=false;scene.add(g)}
  if(!g.userData.box)return false; // model still loading: keep the voxel rifle for now
  if(g.userData.f!==this._f){g.userData.f=this._f;this._held.push(g);this._n=(this._n|0)+1}
  const b=g.userData.box,B=this.boneMatrix(e),M=this._M;
  // Put the grip (gun centre, slightly low and back) on the bone origin; the voxel rifle's own origin sits at its stock/receiver.
  T0.identity();
  M.makeRotationY(yaw);M.setPosition(x,y,z);const S=T1.makeScale(sc,sc,sc);M.multiply(S).multiply(B).multiply(T0);
  g.matrixAutoUpdate=false;g.matrix.copy(M);g.matrixWorldNeedsUpdate=true;g.visible=true;g.updateMatrixWorld(true);g.userData.used=1;return true},
 // Polyart people (POLY, baked clips). No rifle clips exist yet, so the gun is carried at an anchor in front of the body (low ready, or raised when aiming)
 // and pulled 85% toward (low ready; 0% when aiming) the baked right hand so it still bobs with the stride. Hook: POLY.put calls this for near people.
 ANCHOR:{low:[-.16,.92,.16],aim:[-.12,1.36,.22]},
 mountPoly(e,x,y,z,ry){if(e.zed||(e!==P&&!(HUM.look(e).f&2))||this._n>=this.MAXHELD)return;
  const g=this.heldGroup(e);if(!g)return;const b=g.userData.box,aim=Math.min(1,e.aimW||0),a0=this.ANCHOR.low,a1=this.ANCHOR.aim,
   h=POLY.hand(e,this._H),hp=this._V.set(a0[0],a0[1],a0[2]);
  const px=a0[0]+(a1[0]-a0[0])*aim,py=a0[1]+(a1[1]-a0[1])*aim,pz=a0[2]+(a1[2]-a0[2])*aim;
  let X=px,Y=py,Z=pz;if(h){const k=.85*(1-aim),hx=h.elements[12],hy=h.elements[13],hz=h.elements[14];X+=(hx+.03-px)*k;Y+=(hy+.02-py)*k;Z+=(hz+.05-pz)*k}
  const M=this._M;T0.identity();
  M.makeRotationY(ry);M.setPosition(x,y,z);M.multiply(T1.makeTranslation(X,Y,Z)).multiply(T2.makeRotationX(.28*(1-aim))).multiply(T0);
  g.matrixAutoUpdate=false;g.matrix.copy(M);g.matrixWorldNeedsUpdate=true;g.visible=true;g.updateMatrixWorld(true)},
 // The cached gun group for an entity (built on demand, null while its model loads). Counts it as held this frame.
 heldGroup(e){const id=this.gunFor(e),key=id+'|'+((e.att||[]).join());let g=e._wg;
  if(!g||g.userData.key!==key){if(g)scene.remove(g);g=e._wg=this.build(id,e.att);g.userData.key=key;g.userData.e=e;g.visible=false;scene.add(g)}
  if(!g.userData.box)return null;
  if(!g.userData.fl){const b=g.userData.box,fl=new THREE.Sprite(new THREE.SpriteMaterial({map:this.flashTex(),color:0xffd890,blending:THREE.AdditiveBlending,depthWrite:false,transparent:true,fog:false}));
   fl.position.set(0,g.userData.muz[1],g.userData.muz[2]+.06);fl.scale.setScalar(.3);fl.visible=false;fl.renderOrder=5;g.add(fl);g.userData.fl=fl}
  if(g.userData.f!==this._f){g.userData.f=this._f;this._held.push(g);this._n=(this._n|0)+1}return g},
 _H:new THREE.Matrix4(),
 // Small soft star used for muzzle flashes (drawn once).
 flashTex(){if(this._ft)return this._ft;const c=document.createElement('canvas');c.width=c.height=64;const x=c.getContext('2d'),g=x.createRadialGradient(32,32,0,32,32,32);g.addColorStop(0,'#fff');g.addColorStop(.25,'rgba(255,220,140,.9)');g.addColorStop(1,'rgba(255,160,60,0)');x.fillStyle=g;x.fillRect(0,0,64,64);
  x.strokeStyle='rgba(255,230,170,.9)';x.lineWidth=3;for(let i=0;i<6;i++){const a=i*Math.PI/3;x.beginPath();x.moveTo(32,32);x.lineTo(32+Math.cos(a)*31,32+Math.sin(a)*31);x.stroke()}
  return this._ft=new THREE.CanvasTexture(c)},
 // Fire hook (called by core combat/sim when e shoots): flashes the held gun's muzzle for ~60 ms. Suppressed guns barely flash.
 muzzle(e){const g=e&&e._wg;if(!g||!g.userData.fl)return;const loud=this.of(e).loud;g.userData.flT=performance.now()+60;g.userData.fl.scale.setScalar(.12+.3*loud);g.userData.fl.material.rotation=Math.random()*6},
 // --- first person: swap the Quaternius animated rifle for the player's own gun (from fpgun.js: fpUpdate each frame). Kick/ADS/bob stay in fpgun.js.
 fpUpdate(dt){if(typeof P!=='undefined'&&P.ammo!==undefined)this.tick(dt||0);if(this.lootTick)this.lootTick();if(!FPG.ready)return;const id=this.gunFor(P),key=id+'|'+((P.att||[]).join());
  if(this._fpKey!==key){this._fpKey=key;if(this._fpG)FPG.root.remove(this._fpG);this._fpG=null;const g=this.build(id,P.att);g.userData.pend=true;this._fpPend=g}
  const g=this._fpPend;if(g&&g.userData.box){this._fpPend=null;const b=g.userData.box,piv=new THREE.Group();g.position.set(0,-.02,0);
   piv.rotation.y=Math.PI;piv.add(g);g.traverse(o=>{if(o.isMesh){o.frustumCulled=false;o.renderOrder=999;o.castShadow=false}});piv.scale.setScalar(this.FPSCALE[this.get(id).cls]||1);FPG.root.add(piv);this._fpG=piv;
   FPG.fl.position.set(0,g.userData.muz[1]*piv.scale.x-.02,-(g.userData.muz[2]*piv.scale.x)-.06)}
  if(FPG.g)FPG.g.visible=!this._fpG;
  if(this._fpG){const k=P.rel>0&&P.relT?Math.sin(Math.min(1,1-P.rel/P.relT)*Math.PI):0;this._fpG.position.y=-.22*k;this._fpG.rotation.x=.5*k}
  if(!FPG.fl.material.map){FPG.fl.material.map=this.flashTex();FPG.fl.material.needsUpdate=true}FPG.fl.material.depthTest=false;FPG.fl.renderOrder=1000;
  const loud=this.of(P).loud;FPG.fl.scale.setScalar((.2+.55*loud)*(1-FPG.ads*.4));FPG.fl.material.opacity=loud<.4?.25:.95},
 // ---- magazines and reload. P.ammo stays the TOTAL rounds carried (loot/trade code unchanged); P.mag is the part loaded in the gun.
 RELOAD:{pistol:1.3,smg:1.8,rifle:2.2,shotgun:.5,sniper:2.8}, // seconds; the shotgun is per shell
 // Called before every player shot. False while reloading or when the magazine is empty (which starts a reload).
 canFire(e,WS){if(e._mg!==this.gunFor(e)){e._mg=this.gunFor(e);e.mag=Math.min(WS.mag,e.ammo);e.rel=0}
  if(e.rel>0)return false;if(e.mag<=0){this.reload(e,WS);return false}return true},
 reload(e,WS){WS=WS||this.of(e);if(e.rel>0||e.mag>=WS.mag||e.ammo<=e.mag)return;const need=Math.min(WS.mag,e.ammo)-e.mag;
  e.relT=WS.cls==='shotgun'?this.RELOAD.shotgun*need:this.RELOAD[WS.cls]||2;e.rel=e.relT;e.relN=need},
 // Per-frame: finish reloads, show the ammo readout. Called from fpUpdate.
 tick(dt){const WS=this.of(P);if(P._mg!==this.gunFor(P)){P._mg=this.gunFor(P);P.mag=Math.min(WS.mag,P.ammo);P.rel=0}
  if(P.rel>0){P.rel-=dt;if(P.rel<=0){P.rel=0;P.mag=Math.min(WS.mag,P.ammo)}}
  if(P.mag>P.ammo)P.mag=P.ammo;
  let h=this._hud;if(!h){h=this._hud=document.createElement('div');h.style.cssText='position:fixed;right:22px;bottom:22px;z-index:5;pointer-events:none;font:500 15px Oswald,sans-serif;color:#eee;text-shadow:0 1px 3px #000;text-align:right;background:rgba(20,22,24,.55);padding:8px 12px;border-radius:6px;min-width:120px';document.body.appendChild(h)}
  const show=S.mode==='tps'&&!S.menu&&!anyUI();h.style.display=show?'block':'none';if(!show)return;
  const key=this.get(this.gunFor(P)).n+'|'+P.mag+'|'+P.ammo+'|'+(P.rel>0?Math.ceil(P.rel*5):0);if(h._k===key)return;h._k=key;
  h.innerHTML='<div style="font-size:11px;opacity:.7;letter-spacing:.08em">'+this.get(this.gunFor(P)).n.toUpperCase()+'</div><div style="font-size:24px">'+P.mag+' <span style="font-size:14px;opacity:.7">/ '+Math.max(0,P.ammo-P.mag)+'</span></div>'+(P.rel>0?'<div style="font-size:11px;color:#e8c070">RELOADING</div>':P.mag<=0&&P.ammo>0?'<div style="font-size:11px;color:#e8c070">PRESS X</div>':'')},
 FPSCALE:{pistol:.95,smg:.6,rifle:.55,shotgun:.55,sniper:.5},
 // Test/gameplay keys: Y cycles the player's gun, U cycles attachment sets.
 _keys(){addEventListener('keydown',e=>{if(e.repeat||typeof P==='undefined')return;if(e.code==='KeyY'){const ids=Object.keys(this.W),i=ids.indexOf(this.gunFor(P));P.gun=ids[(i+1)%ids.length];P.att=[]}
   if(e.code==='KeyX'&&!anyUI())this.reload(P);if(e.code==='KeyU'){const sets=[[],['scope1'],['scope2','sil'],['sil'],['scope3','silLong','grip']],i=sets.findIndex(a=>a.join()===(P.att||[]).join());P.att=sets[(i+1)%sets.length]}})},
 // After all people are drawn: hide guns that were not claimed this frame.
 end(){const now=performance.now();const keep=new Set();for(const g of this._held){if(g.userData.f===this._f){keep.add(g);if(g.userData.fl)g.userData.fl.visible=now<(g.userData.flT||0)}else g.visible=false}this._held=[...keep];this._n=keep.size}
};
WEAP._keys();
const T0=new THREE.Matrix4(),T1=new THREE.Matrix4(),T2=new THREE.Matrix4();
