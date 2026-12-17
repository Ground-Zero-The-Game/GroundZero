'use strict';
// Weapons thread: who carries what (NPC loadouts), gun loot on the ground, pickups and drops on death.
// Hooks: WEAP.gunFor(e) asks WEAP.loadout(e); core/combat.js kill() calls WEAP.onKill(t); weapons.js fpUpdate ticks WEAP.lootTick().
Object.assign(WEAP,{
 // Loadout per archetype (characters/people.js lk.arch): weighted gun ids, chance of a scope, chance of a suppressor.
 LOADOUT:{
  soldier:{g:[['ar',4],['bullpup',3],['smg',1],['sniper',.5]],scope:.45,sil:.12},
  raider: {g:[['ak',3],['shotgun',2],['smg',2],['sawedoff',1.5],['pistol2',1]],scope:.1,sil:0},
  hooded: {g:[['smg',2],['pistol',2],['pistol2',1.5],['ak',1],['shotgun',1]],scope:.08,sil:.1},
  scav:   {g:[['pistol',3],['revolver',2],['sawedoff',2],['shotgun',1.5]],scope:0,sil:0},
  civil:  {g:[['pistol',3],['revolver',2],['sawedoff',1]],scope:0,sil:0},
  tee:    {g:[['pistol',3],['revolver',1.5]],scope:0,sil:0}
 },
 // Ground loot: rarity weights (common guns turn up everywhere, snipers almost never).
 LOOT:[['pistol',5],['revolver',3],['sawedoff',3],['shotgun',2.5],['smg',2],['pistol2',2],['ak',1.5],['ar',1.2],['bullpup',1],['smg2',1],['sniper',.4]],
 _pick(tab){let t=0;for(const x of tab)t+=x[1];let r=Math.random()*t;for(const x of tab){if((r-=x[1])<0)return x[0]}return tab[0][0]},
 _roll(id,scope,sil){const d=this.get(id),att=[];if(d.slots.includes('scope')&&Math.random()<scope)att.push(['scope1','scope1','scope2'][(Math.random()*3)|0]);
  if(d.slots.includes('muzzle')&&Math.random()<sil)att.push(this.ATT_MUZZLE[(Math.random()*this.ATT_MUZZLE.length)|0]);return att},
 // Assign (once) a gun and attachments to an NPC from its archetype. Until the look exists (first draw) a stable id-based pick is used.
 loadout(e){const arch=e.lk&&e.lk.arch,L=arch&&this.LOADOUT[arch];
  if(!L){const id=this.POOL[((e.id|0))%this.POOL.length];return {gun:id,att:[]}}
  e.att=this._roll(e.gun=this._pick(L.g),L.scope,L.sil);return {gun:e.gun,att:e.att}},
 // ---- ground pickups ----
 drops:[],_seeded:false,
 drop(x,z,gun,att){const d={x,z,gun,att:att||[],g:null};this.drops.push(d);if(this.drops.length>120)this._free(this.drops.shift());return d},
 _free(d){if(d&&d.g){scene.remove(d.g);if(d.m)scene.remove(d.m);d.m=null;d.g=null}},
 // glow colour by rarity: common white, uncommon blue, rare gold
 _glow(id){return ({sniper:0xffc040,bullpup:0xffc040,ar:0x60b0ff,ak:0x60b0ff,smg2:0x60b0ff,shotgun:0x60b0ff})[id]||0xe8e8e0},
 seed(){this._seeded=true;
  // two near the start camp so a new player can find one, the rest scattered over the map
  for(const [x,z,g] of [[5,-4,'shotgun'],[-5,-6,'pistol2']]){const p=freePt(x,z,2);this.drop(p.x,p.z,g,[])}
  for(let i=0;i<24;i++){const p=freePt(R(-HALF+12,HALF-12),R(-HALF+12,HALF-12),4);const id=this._pick(this.LOOT);this.drop(p.x,p.z,id,this._roll(id,.25,.12))}},
 onKill(t){if(t.zed||!t.fac||t===P)return;const id=t.gun;if(id&&Math.random()<.4)this.drop(t.x+R(-.4,.4),t.z+R(-.4,.4),id,t.att||[])},
 _near(){let best=null,bd=2.2;for(const d of this.drops){const k=Math.hypot(d.x-P.x,d.z-P.z);if(k<bd){bd=k;best=d}}return best},
 pickup(){const d=this._near();if(!d||P.lv>0)return;const old={g:this.gunFor(P),a:(P.att||[]).slice()};
  P.gun=d.gun;P.att=d.att;P.ammo=Math.min(P.amax||150,P.ammo+this.get(d.gun).mag);
  this._free(d);this.drops.splice(this.drops.indexOf(d),1);this.drop(P.x+.5,P.z+.5,old.g,old.a)},
 // Per frame: seed once, show nearby guns lying on the ground, keep the pickup prompt.
 lootTick(){if(!this._seeded&&typeof freePt==='function'&&S&&S.mode)this.seed();
  const pr=this._pr||(this._pr=Object.assign(document.createElement('div'),{}));if(!pr.parentNode){pr.style.cssText='position:fixed;left:50%;bottom:92px;transform:translateX(-50%);z-index:5;pointer-events:none;font:500 14px Oswald,sans-serif;color:#f2e6c8;text-shadow:0 1px 3px #000;background:rgba(20,22,24,.6);padding:6px 12px;border-radius:6px;display:none';document.body.appendChild(pr)}
  for(const d of this.drops){const k=(d.x-P.x)**2+(d.z-P.z)**2;
   if(k<2500){if(!d.g){const g=this.build(d.gun,d.att);g.userData.d=d;d.g=g;scene.add(g)}
    if(d.g.userData.box&&!d.g.userData.placed){d.g.userData.placed=1;const b=d.g.userData.box;d.g.rotation.set(0,(d.x*7.3+d.z*3.1)%6.28,Math.PI/2);d.g.position.set(d.x,groundY(d.x,d.z)-b.min.x+.03,d.z);d.g.updateMatrixWorld(true);const m=new THREE.Sprite(new THREE.SpriteMaterial({map:this.flashTex(),color:this._glow(d.gun),blending:THREE.AdditiveBlending,depthWrite:false,transparent:true,opacity:.55,fog:false}));m.scale.setScalar(.9);m.position.set(d.x,groundY(d.x,d.z)+.45,d.z);d.m=m;scene.add(m)}
    if(d.g.userData.fl)d.g.userData.fl.visible=false}
   else if(d.g){scene.remove(d.g);d.g=null}}
  const n=S.mode==='tps'&&!S.menu&&!anyUI()?this._near():null;
  if(n){const t=this.get(n.gun).n+(n.att.length?' + '+n.att.map(a=>this.A[a].n).join(', '):'');const key=t;if(pr._k!==key){pr._k=key;pr.textContent='Z · swap for '+t}pr.style.display='block'}else pr.style.display='none'}
});
addEventListener('keydown',e=>{if(e.code==='KeyZ'&&!e.repeat&&!anyUI())WEAP.pickup()});
