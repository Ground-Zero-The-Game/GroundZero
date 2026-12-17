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
  ar:       {n:'Assault Rifle', m:'AssaultRifle_1',    cls:'rifle',   dmg:34,rng:46, rpm:400,mag:30,spr:2.0,pel:1,w:3.6,hand:2,slots:['scope','muzzle','grip','stock']},
  ak:       {n:'AK Rifle',      m:'AssaultRifle2_1',   cls:'rifle',   dmg:40,rng:44, rpm:560,mag:30,spr:2.6,pel:1,w:3.8,hand:2,slots:['scope','muzzle','grip']},
  bullpup:  {n:'Bullpup',       m:'Bullpup_1',         cls:'rifle',   dmg:32,rng:46, rpm:650,mag:30,spr:1.8,pel:1,w:3.4,hand:2,slots:['scope','muzzle','grip']},
  shotgun:  {n:'Shotgun',       m:'Shotgun_1',         cls:'shotgun', dmg:12,rng:16, rpm:70, mag:6, spr:7.0,pel:8,w:3.5,hand:2,slots:['muzzle','grip']},
  sawedoff: {n:'Sawed-Off',     m:'Shotgun_SawedOff',  cls:'shotgun', dmg:14,rng:10, rpm:90, mag:2, spr:9.0,pel:8,w:1.8,hand:2,slots:[]},
  sniper:   {n:'Sniper Rifle',  m:'SniperRifle_1',     cls:'sniper',  dmg:110,rng:90,rpm:45, mag:5, spr:.4, pel:1,w:5.0,hand:2,slots:['scope','muzzle','bipod']}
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
 // Final stats of an entity's gun with its attachments applied. e.gun='ar', e.att=['scope2','sil'].
 of(e){const b=this.get(e&&e.gun||'ar'),s=Object.assign({},b);s.cd=60/b.rpm;s.loud=1;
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
 build(id,att){const g=new THREE.Group(),d=this.get(id);g.name='gun:'+id;
  this.load(d.m,o=>{
   const w=new THREE.Group();w.add(o);let box=new THREE.Box3().setFromObject(w),sz=box.getSize(new THREE.Vector3());
   if(sz.x>sz.z){o.rotation.y=-Math.PI/2;box.setFromObject(w);sz=box.getSize(new THREE.Vector3())} // barrel along the longest axis -> +Z
   const L=Math.max(sz.x,sz.y,sz.z),want=d.cls==='pistol'?.22:d.cls==='smg'?.45:d.cls==='sniper'?1.1:.85,f=want/L;
   w.scale.setScalar(f);g.userData.fit=f;g.add(w);
   const b2=new THREE.Box3().setFromObject(w);b2.min.sub(g.position);b2.max.sub(g.position);g.userData.box=b2;
   for(const a of att||[]){const A=this.A[a];if(!A||!d.slots.includes(A.slot))continue;
    this.load(A.m,p=>{const q=new THREE.Group();q.add(p);const pb=new THREE.Box3().setFromObject(q),ps=pb.getSize(new THREE.Vector3());if(ps.x>ps.z)p.rotation.y=-Math.PI/2;
     q.scale.setScalar(f);const pt=this.mountPoint(b2,A.slot,new THREE.Box3().setFromObject(q));q.position.copy(pt);g.add(q)})}});
  return g},
 // Where each slot sits relative to the gun's bounding box (first pass; refined once a model is previewed).
 mountPoint(b,slot,pb){const c=b.getCenter(new THREE.Vector3()),s=b.getSize(new THREE.Vector3()),pc=pb.getCenter(new THREE.Vector3()),ps=pb.getSize(new THREE.Vector3());
  const P=slot==='scope'?[c.x,b.max.y+ps.y/2,c.z]:slot==='muzzle'?[c.x,c.y+s.y*.15,b.max.z+ps.z/2]:
   slot==='grip'||slot==='bipod'?[c.x,c.y-s.y*.2-ps.y/2,c.z+s.z*.3]:[c.x,c.y,b.min.z-ps.z/2];
  return new THREE.Vector3(P[0]-pc.x,P[1]-pc.y,P[2]-pc.z)}
};
