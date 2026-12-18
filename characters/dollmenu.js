'use strict';
// Outfit screen (press O): a 3D dummy you can spin and zoom, with every gear slot beside it. It has its own tiny scene and renderer, so it never touches the game's.
// The dummy is the Polyart body; gear is drawn as simple placeholder shapes pinned to its head, chest and pelvis. Choices are stored in e.kit through LOADOUT.
// When real gear art exists, replace the shapes in ITEMS (or have Gear's models plug into the same ids); the menu and kit data stay as they are.
const DOLL=(()=>{
 const DIR='assets/polyart/',BODY='male-basic-walk-30-frames-loop',IDLE='idle-1-male-free-animation-200-frames-lo';
 const COL={ // colour names -> hex for clothing items
  grey:0x8a8d8f,olive:0x5d6140,navy:0x2c3a55,red:0x8a3a32,tan:0xa89573,black:0x1e1f22,denim:0x3f5575,leather:0x3b2a20,field:0x6b6a4a,parka:0x4a5a48,
  jeans:0x3d5170,khaki:0x9a8e6a,camo:0x56603f,brown:0x4a3526,white:0xd8d8d4};
 const SKIN_CLS={1:'skin',2:'shirt',3:'pants',4:'hair',5:'boots'};
 let ui=null,R=null,scene=null,cam=null,spin=null,body=null,gear=null,mixer=null,bones={},colorAttr=null,baseCol=null,cls=null,ent=null,ready=false,failed=null,rot=.5,zoom=4.9,loading=false,raf=0,last=0;
 const mat=(c,r=.8)=>new THREE.MeshStandardMaterial({color:c,roughness:r,flatShading:true});
 const box=(g,w,h,d,x,y,z,c,r)=>{const m=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),mat(c,r));m.position.set(x,y,z);g.add(m);return m};
 const cyl=(g,rt,rb,h,x,y,z,c)=>{const m=new THREE.Mesh(new THREE.CylinderGeometry(rt,rb,h,10),mat(c));m.position.set(x,y,z);g.add(m);return m};
 const sph=(g,r,x,y,z,c,sy=1)=>{const m=new THREE.Mesh(new THREE.SphereGeometry(r,10,7),mat(c));m.position.set(x,y,z);m.scale.y=sy;g.add(m);return m};
 // ---- placeholder gear: each builder draws round its anchor point (metres, +z is the front, +y up). a = anchor name.
 const ITEMS={
  head:{cap:['head',g=>{sph(g,.125,0,.1,-.005,0x3a4a30,.7);box(g,.16,.015,.12,0,.065,.12,0x3a4a30)}],beanie:['head',g=>sph(g,.125,0,.09,0,0x2a2d33,.9)],
   boonie:['head',g=>{cyl(g,.12,.12,.09,0,.12,0,0x6b6a4a);cyl(g,.21,.21,.01,0,.07,0,0x6b6a4a)}],helmet:['head',g=>{sph(g,.14,0,.1,0,0x4a5240,.85);box(g,.3,.02,.3,0,.04,0,0x4a5240)}],
   tachelm:['head',g=>{sph(g,.15,0,.1,0,0x33372f,.9);box(g,.1,.04,.12,0,.2,.1,0x22241f);box(g,.04,.12,.06,.15,.07,0,0x22241f);box(g,.04,.12,.06,-.15,.07,0,0x22241f)}]},
  face:{balaclava:['head',g=>{sph(g,.118,0,.03,.01,0x1d1e21,1.1);box(g,.15,.035,.01,0,.065,.11,0xcdb08e)}],goggles:['head',g=>{box(g,.17,.06,.05,0,.06,.1,0x1f2328);box(g,.14,.04,.01,0,.06,.13,0x7fb7c9,.2)}],
   gasmask:['head',g=>{sph(g,.09,0,-.01,.1,0x2f3a2c);cyl(g,.035,.035,.07,.06,-.04,.17,0x1d1f1c);box(g,.14,.05,.02,0,.065,.12,0x1f2328)}],bandana:['head',g=>box(g,.15,.09,.12,0,-.05,.07,0x7a2f2a)]},
  jacket:{_:['chest',(g,c)=>{box(g,.4,.5,.26,0,-.07,0,c);box(g,.11,.42,.12,.26,-.05,0,c);box(g,.11,.42,.12,-.26,-.05,0,c);box(g,.42,.1,.28,0,-.34,0,c)}]},
  vest:{vest:['chest',g=>{box(g,.38,.38,.27,0,-.05,0,0x3a3d34)}],carrier:['chest',g=>{box(g,.36,.4,.29,0,-.04,0,0x4a4f3f);box(g,.24,.3,.03,0,-.02,.16,0x2c2f28);box(g,.1,.1,.05,-.1,-.22,.16,0x2c2f28);box(g,.1,.1,.05,.1,-.22,.16,0x2c2f28)}],
   heavy:['chest',g=>{box(g,.42,.46,.32,0,-.06,0,0x2d3029);box(g,.3,.34,.04,0,-.02,.18,0x1c1e1a);for(let i=-1;i<=1;i++)box(g,.08,.12,.06,i*.1,-.27,.18,0x262922);box(g,.12,.08,.2,.27,.08,0,0x2d3029);box(g,.12,.08,.2,-.27,.08,0,0x2d3029)}]},
  bandolier:{rifle:['chest',g=>{const b=box(g,.07,.62,.03,0,-.05,.15,0x4a3a28);b.rotation.z=.75;for(let i=-3;i<=3;i++){const m=box(g,.03,.06,.03,i*.07,-.05+i*.07,.175,0xb08a3a);}}],shotgun:['chest',g=>{const b=box(g,.07,.62,.03,0,-.05,.15,0x3a2d20);b.rotation.z=-.75;for(let i=-3;i<=3;i++)cyl(g,.018,.018,.07,i*.07,-.05-i*.07,.18,0xb0382a)}]},
  pack:{day:['chest',g=>{box(g,.3,.4,.16,0,-.08,-.22,0x4a5a48)}],hiking:['chest',g=>{box(g,.34,.58,.2,0,-.1,-.25,0x6a4a2a);box(g,.3,.2,.1,0,-.38,-.24,0x5a3d22);cyl(g,.06,.06,.32,0,.24,-.24,0x3d3d3a).rotation.z=Math.PI/2}],
   tactical:['chest',g=>{box(g,.36,.52,.2,0,-.08,-.24,0x3a3f33);box(g,.1,.2,.06,.14,-.1,-.36,0x2c3028);box(g,.1,.2,.06,-.14,-.1,-.36,0x2c3028)}]},
  primary:{rifle:['rhand',g=>gun(g,.95,.06,0x1e1e1e,.25)],carbine:['rhand',g=>gun(g,.78,.06,0x2a2a28,.2)],shotgun:['rhand',g=>gun(g,.95,.05,0x4a3524,.3)],smg:['rhand',g=>gun(g,.5,.07,0x1e1e1e,.1)],lmg:['rhand',g=>{gun(g,1.05,.08,0x1e1e1e,.3);box(g,.1,.1,.2,0,-.09,.1,0x2c2f28)}]},
  secondary:{pistol:['pelvis',g=>{box(g,.05,.13,.18,.22,-.05,.02,0x222222)}],revolver:['pelvis',g=>{box(g,.05,.13,.2,.22,-.05,.02,0x6a6a6e)}]},
  melee:{knife:['pelvis',g=>{box(g,.02,.04,.22,-.2,-.1,.08,0x9a9a9e)}],bat:['pelvis',g=>{const b=box(g,.05,.8,.05,-.26,-.1,-.05,0x9a7a4a);b.rotation.z=.1}],axe:['pelvis',g=>{box(g,.03,.7,.03,-.25,-.1,0,0x6a4a2a);box(g,.16,.14,.03,-.2,.18,0,0x8a8a8e)}],machete:['pelvis',g=>{box(g,.02,.5,.07,-.22,-.2,0,0x8a8a8e)}]},
  utility:{grenade:['pelvis',g=>sph(g,.04,.12,.02,.2,0x3a4a2a)],bandage:['pelvis',g=>box(g,.07,.06,.05,.12,.02,.2,0xdcdcd8)],radio:['chest',g=>box(g,.07,.14,.04,-.2,.05,.15,0x1d1f22)],binoculars:['chest',g=>{cyl(g,.03,.03,.1,-.04,-.1,.17,0x1d1f22);cyl(g,.03,.03,.1,.04,-.1,.17,0x1d1f22)}]}};
 function gun(g,len,th,c,off){box(g,th,th*1.4,len,.04,-.02,len*.3,c);box(g,th*.8,th*2.2,.12,.04,-.1,.08,c);box(g,th,th*1.8,.2,.04,-.03,-.12,c)}
 // ---- the dummy: Polyart body, class-coloured so shirt, pants, boots and skin can change
 function build(gltf,idle){
  body=THREE.SkeletonUtils.clone(gltf.scene);const root=new THREE.Group();root.add(body);let sk=null;body.traverse(o=>{if(o.isSkinnedMesh)sk=o});
  const geo=sk.geometry,img=sk.material.map.image,cv=document.createElement('canvas');cv.width=img.width;cv.height=img.height;const cx=cv.getContext('2d');cx.drawImage(img,0,0);const px=cx.getImageData(0,0,cv.width,cv.height).data,uv=geo.getAttribute('uv');
  const C=[[1,253,196,164],[1,252,188,153],[1,251,180,142],[2,155,184,220],[2,120,160,208],[2,214,222,238],[3,6,30,50],[3,5,45,76],[3,8,14,19],[5,242,245,250],[4,0,0,0],[4,40,40,40]];
  cls=new Uint8Array(uv.count);baseCol=new Float32Array(uv.count*3);const tc=new THREE.Color();
  for(let i=0;i<uv.count;i++){const x=Math.min(cv.width-1,Math.floor((uv.getX(i)%1)*cv.width)),y=Math.min(cv.height-1,Math.floor((uv.getY(i)%1)*cv.height)),o=(y*cv.width+x)*4;let best=0,bd=60*60*3;
   for(const c of C){const d=(px[o]-c[1])**2+(px[o+1]-c[2])**2+(px[o+2]-c[3])**2;if(d<bd){bd=d;best=c[0]}}cls[i]=best;tc.setRGB(px[o]/255,px[o+1]/255,px[o+2]/255).convertSRGBToLinear();baseCol.set([tc.r,tc.g,tc.b],i*3)}
  colorAttr=new THREE.BufferAttribute(new Float32Array(uv.count*3),3);geo.setAttribute('color',colorAttr);
  sk.material=new THREE.MeshStandardMaterial({skinning:true,vertexColors:true,roughness:.85,flatShading:true});sk.frustumCulled=false;
  // scale so the skeleton is 1.78 m tall, feet on y=0
  root.updateMatrixWorld(true);let lo=1e9,hi=-1e9;const v=new THREE.Vector3();body.traverse(o=>{if(o.isBone){o.getWorldPosition(v);lo=Math.min(lo,v.y);hi=Math.max(hi,v.y)}});
  const sc=1.78/Math.max(.01,(hi-lo)*1.07);root.scale.setScalar(sc);root.position.y=-lo*sc;
  spin=new THREE.Group();spin.add(root);scene.add(spin);gear=new THREE.Group();spin.add(gear);
  body.traverse(o=>{if(o.isBone){const n=o.name.toLowerCase();if(/head/.test(n)&&!bones.head)bones.head=o;if(/spine1?(?![0-9])/.test(n)&&!/spine0/.test(n)&&!bones.chest&&/spine1/.test(n))bones.chest=o;if(/pelvis/.test(n)&&!bones.pelvis)bones.pelvis=o;if(/r.?hand/.test(n)&&!/finger/.test(n)&&!bones.rhand)bones.rhand=o}});
  bones.chest=bones.chest||bones.pelvis;
  mixer=new THREE.AnimationMixer(body);const clip=idle.animations[0];if(clip)mixer.clipAction(clip).play();
 }
 function paint(){if(!colorAttr)return;const kit=LOADOUT.get(ent),pick=(slot,dflt)=>COL[kit[slot]]??dflt,tc=new THREE.Color(),
  shirt=kit.jacket?COL[kit.jacket]:pick('shirt',0x8a8d8f),pants=pick('pants',0x3d5170),boots=pick('boots',0x4a3526),skin=0xcda583;
  const m={1:skin,2:pick('shirt',0x8a8d8f),3:pants,5:boots};
  const a=colorAttr.array;for(let i=0;i<cls.length;i++){const c=cls[i];if(m[c]!==undefined){tc.setHex(m[c]).convertSRGBToLinear();a[i*3]=tc.r;a[i*3+1]=tc.g;a[i*3+2]=tc.b}else{a[i*3]=baseCol[i*3]*.7;a[i*3+1]=baseCol[i*3+1]*.7;a[i*3+2]=baseCol[i*3+2]*.7}}colorAttr.needsUpdate=true}
 let parts=[];
 function dress(){for(const p of parts)gear.remove(p.g);parts=[];if(!ent||!gear)return;const kit=LOADOUT.get(ent);
  for(const slot of LOADOUT.SLOTS){const id=kit[slot];if(!id)continue;const tab=ITEMS[slot];if(!tab)continue;const it=tab[id]||tab._;if(!it)continue;const g=new THREE.Group();it[1](g,COL[id]);gear.add(g);parts.push({g,a:it[0]})}paint()}
 const V=new THREE.Vector3();
 function pose(){if(!spin)return;spin.updateMatrixWorld(true);const at={};for(const k in bones){bones[k].getWorldPosition(V);spin.worldToLocal(V);at[k]=V.clone()}
  for(const p of parts){const a=at[p.a];if(a){p.g.position.copy(a);p.g.position.y+=({head:.09,chest:.2,pelvis:0,rhand:0})[p.a]||0}}}
 function loop(t){raf=requestAnimationFrame(loop);const dt=Math.min(.05,(t-last)/1000||.016);last=t;if(!R||!ready)return;mixer&&mixer.update(dt);spin.rotation.y=rot;pose();
  const w=ui.cv.clientWidth,h=ui.cv.clientHeight;if(R.domElement.width!==Math.round(w*devicePixelRatio)||R.domElement.height!==Math.round(h*devicePixelRatio)){R.setPixelRatio(Math.min(2,devicePixelRatio));R.setSize(w,h,false);cam.aspect=w/h;cam.updateProjectionMatrix()}
  cam.position.set(0,1.0,zoom);cam.lookAt(0,.74,0);R.render(scene,cam)}
 // ---- page
 const IC={ // tiny line pictograms, 24x24
  head:'<path d="M4 15a8 8 0 0116 0v2H4zM3 17h18"/>',face:'<path d="M6 9a6 6 0 0112 0v4a6 6 0 01-12 0zM9 11h6M9 15h6"/>',shirt:'<path d="M8 4l-5 3 2 4 3-1v10h8V10l3 1 2-4-5-3a4 4 0 01-8 0z"/>',
  jacket:'<path d="M8 4l-5 3 2 5v8h5V9h4v11h5v-8l2-5-5-3-3 3z"/>',pants:'<path d="M7 3h10l1 18h-5l-1-10-1 10H6z"/>',boots:'<path d="M8 3h6v8l6 3v5H6V3"/>',
  vest:'<path d="M7 3l-2 5v13h14V8l-2-5-3 3h-4zM9 12h6M9 16h6"/>',bandolier:'<path d="M4 6l16 12M7 4l13 11M4 9l11 9"/>',pack:'<path d="M7 7a5 5 0 0110 0v14H7zM9 13h6v5H9z"/>',
  primary:'<path d="M2 12h13l2-2h5v3h-4l-1 2h-3l-1 4H9l1-4H2z"/>',secondary:'<path d="M3 8h14v4h-5l-1 6H7l1-6H3z"/>',melee:'<path d="M4 20L18 6l2-3 1 1-3 2L5 21z"/>',utility:'<circle cx="12" cy="14" r="6"/><path d="M10 5h4M12 5v3"/>'};
 const ico=k=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round">${IC[k]||''}</svg>`;
 const LEFT=['head','face','shirt','jacket','pants','boots'],RIGHT=['vest','bandolier','pack','primary','secondary','melee','utility'];
 const CSS=`#doll{--a:#e3b04b;--a2:#f3d58a;--bg:#0b0e10;--ln:#2a3237;--tx:#e4e8e6;--mut:#8b979c;position:fixed;inset:0;z-index:60;display:none;color:var(--tx);font:13px/1.3 'Bahnschrift','Segoe UI','Helvetica Neue',Arial,sans-serif;letter-spacing:.02em;
  background:radial-gradient(ellipse at 50% 42%,#26303a 0,#12171b 48%,#07090b 100%);overflow:hidden}#doll.on{display:block}
  #doll:before{content:'';position:absolute;inset:0;background:repeating-linear-gradient(0deg,#ffffff06 0 1px,transparent 1px 3px);pointer-events:none;z-index:5}
  #doll .vig{position:absolute;inset:0;background:radial-gradient(ellipse at center,transparent 55%,#000a 100%);pointer-events:none;z-index:4}
  #doll canvas{position:absolute;left:0;top:0;width:100%;height:100%;cursor:grab;z-index:1}#doll canvas:active{cursor:grabbing}
  #doll .top{position:absolute;left:0;right:0;top:0;height:64px;display:flex;align-items:center;padding:0 28px;gap:28px;background:linear-gradient(#000c,#0000);z-index:6}
  #doll .top h1{margin:0;font-size:22px;font-weight:700;letter-spacing:.22em;text-transform:uppercase}#doll .top h1 small{display:block;font-size:10px;letter-spacing:.3em;color:var(--a);font-weight:600}
  #doll .tabs{display:flex;gap:4px;margin-left:auto;margin-right:20px}
  #doll .tab,#doll .btn{background:#10151899;color:var(--mut);border:1px solid var(--ln);padding:8px 16px;cursor:pointer;font:inherit;text-transform:uppercase;letter-spacing:.14em;font-size:11px;font-weight:600;clip-path:polygon(0 0,calc(100% - 8px) 0,100% 8px,100% 100%,8px 100%,0 calc(100% - 8px));transition:.12s}
  #doll .tab:hover,#doll .btn:hover{color:var(--tx);border-color:#58666d;background:#1a2126}#doll .tab.on{color:#14100a;background:var(--a);border-color:var(--a)}
  #doll .col{position:absolute;top:84px;bottom:190px;width:290px;display:flex;flex-direction:column;gap:7px;z-index:6}#doll .L{left:26px}#doll .R{right:26px}
  #doll .slot{position:relative;flex:1;max-height:74px;display:flex;align-items:center;gap:12px;padding:0 14px;background:linear-gradient(90deg,#151b1fe6,#0f1417cc);border:1px solid var(--ln);cursor:pointer;
   clip-path:polygon(0 0,calc(100% - 12px) 0,100% 12px,100% 100%,12px 100%,0 calc(100% - 12px));transition:.12s}
  #doll .slot:hover{border-color:#5b6a72;background:linear-gradient(90deg,#1c2429f0,#151b1fd8)}
  #doll .slot i{display:block;width:34px;height:34px;color:var(--mut);flex:none}#doll .slot svg{width:100%;height:100%}
  #doll .slot .t{display:flex;flex-direction:column;min-width:0}#doll .slot .l{font-size:10px;letter-spacing:.22em;text-transform:uppercase;color:var(--mut);font-weight:600}
  #doll .slot .n{font-size:16px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#7d898e}
  #doll .slot.fill .n{color:var(--tx)}#doll .slot.fill i{color:var(--a2)}
  #doll .slot:after{content:'';position:absolute;left:0;top:10%;bottom:10%;width:3px;background:var(--ln)}#doll .slot.fill:after{background:var(--a)}
  #doll .slot.on{border-color:var(--a);background:linear-gradient(90deg,#2a2314f0,#171410dd);box-shadow:0 0 18px #e3b04b30}#doll .slot.on i{color:var(--a)}#doll .slot.on:after{background:var(--a);width:5px}
  #doll .R .slot{flex-direction:row-reverse;text-align:right}#doll .R .slot:after{left:auto;right:0}
  #doll .pick{position:absolute;left:340px;right:340px;bottom:26px;height:150px;z-index:6;background:linear-gradient(#0b0f12d9,#0b0f12f2);border:1px solid var(--ln);padding:12px 16px 14px;
   clip-path:polygon(0 0,calc(100% - 16px) 0,100% 16px,100% 100%,16px 100%,0 calc(100% - 16px))}
  #doll .pick h3{margin:0 0 9px;font-size:11px;letter-spacing:.28em;text-transform:uppercase;color:var(--a);font-weight:700;display:flex;justify-content:space-between}#doll .pick h3 span{color:var(--mut);font-weight:500}
  #doll .cards{display:flex;gap:8px;overflow-x:auto;padding-bottom:6px}#doll .cards::-webkit-scrollbar{height:5px}#doll .cards::-webkit-scrollbar-thumb{background:#3a464c}
  #doll .card{flex:none;width:104px;height:88px;background:#141a1e;border:1px solid var(--ln);cursor:pointer;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;color:var(--mut);position:relative;transition:.1s;
   clip-path:polygon(0 0,calc(100% - 9px) 0,100% 9px,100% 100%,9px 100%,0 calc(100% - 9px))}
  #doll .card:hover{border-color:#6b7a82;color:var(--tx);transform:translateY(-2px)}#doll .card svg{width:30px;height:30px}#doll .card b{font-size:11px;letter-spacing:.12em;text-transform:uppercase;font-weight:600}
  #doll .card.sel{border-color:var(--a);color:var(--a2);background:#241d10}#doll .card.sel:before{content:'';position:absolute;left:0;right:0;top:0;height:3px;background:var(--a)}
  #doll .sw{width:30px;height:30px;border-radius:50%;border:2px solid #ffffff30;box-shadow:inset 0 -6px 10px #0006}
  #doll .bot{position:absolute;right:26px;bottom:26px;display:flex;gap:8px;z-index:7}#doll.set .plate{display:none}
  #doll .hint{position:absolute;left:26px;bottom:30px;display:none;color:var(--mut);font-size:11px;letter-spacing:.14em;text-transform:uppercase;z-index:6;line-height:1.7}#doll .hint kbd{border:1px solid #46535a;padding:1px 6px;margin-right:6px;color:var(--tx);font:inherit;font-size:10px}
  #doll .plate{position:absolute;left:50%;top:44px;transform:translateX(-50%);text-align:center;z-index:6;pointer-events:none}#doll .plate b{display:block;font-size:12px;letter-spacing:.35em;color:var(--a);text-transform:uppercase}
  #doll .seg{display:flex;gap:0}#doll .seg .tab{clip-path:none}
  #doll select{background:#101518;color:var(--tx);border:1px solid var(--ln);padding:8px 10px;font:inherit;font-size:12px;letter-spacing:.1em;text-transform:uppercase;min-width:170px}
  #doll .vrow{position:absolute;left:340px;right:340px;top:78px;display:none;gap:6px;justify-content:center;z-index:6;flex-wrap:wrap}#doll.set .vrow{display:flex}
  #doll .vrow .tab{padding:5px 12px}
  #doll.set .L{bottom:222px}#doll .apply{position:absolute;left:26px;bottom:34px;width:290px;display:none;flex-direction:column;align-items:stretch;gap:10px;background:#0d1114e6;border:1px solid var(--ln);padding:12px 14px}#doll.set .apply{display:flex}#doll .apply label{display:flex;justify-content:space-between;align-items:center}
  #doll .apply label{font-size:10px;letter-spacing:.2em;text-transform:uppercase;color:var(--mut)}#doll .apply input{width:150px;accent-color:var(--a)}
  #doll .btn.pri{background:var(--a);color:#14100a;border-color:var(--a)}#doll .btn.pri:hover{background:var(--a2)}#doll .btn[disabled]{opacity:.35;pointer-events:none}
  #doll .plate span{font-size:11px;color:var(--mut);letter-spacing:.2em;text-transform:uppercase}`;
 function mkUI(){const st=document.createElement('style');st.textContent=CSS;document.head.appendChild(st);const d=document.createElement('div');d.id='doll';
  d.innerHTML='<canvas></canvas><div class="vig"></div><div class="top"><h1><small>Equipment</small>Loadout</h1><div class="seg"><button class="tab" data-m="person">Person</button><button class="tab" data-m="set">Squad set</button></div><div class="sets"></div><div class="tabs"></div></div><div class="vrow"></div><div class="plate"></div><div class="col L"></div><div class="col R"></div><div class="pick"></div>'+
   '<div class="hint"><kbd>Drag</kbd>Rotate<br><kbd>Scroll</kbd>Zoom<br><kbd>O</kbd>Close</div><div class="apply"><label>Variation <input type="range" min="0" max="100" value="35" data-r="1"></label><button class="btn pri" data-a="apply">Apply to squad</button></div><div class="bot"><button class="btn" data-a="strip">Strip all</button><button class="btn" data-a="close">Close</button></div>';
  document.body.appendChild(d);ui={d,cv:d.querySelector('canvas'),tabs:d.querySelector('.tabs'),seg:d.querySelector('.seg'),sets:d.querySelector('.sets'),vrow:d.querySelector('.vrow'),apply:d.querySelector('.apply'),L:d.querySelector('.L'),R:d.querySelector('.R'),pick:d.querySelector('.pick'),plate:d.querySelector('.plate')};
  let drag=false,lx=0;ui.cv.addEventListener('pointerdown',e=>{drag=true;lx=e.clientX;ui.cv.setPointerCapture(e.pointerId)});ui.cv.addEventListener('pointermove',e=>{if(drag){rot+=(e.clientX-lx)*.01;lx=e.clientX}});ui.cv.addEventListener('pointerup',()=>drag=false);
  d.addEventListener('input',e=>{if(e.target.dataset.r){mix=e.target.value/100}});d.addEventListener('change',e=>{if(e.target.dataset.set!==undefined){const n=e.target.value;if(n&&LOADOUT.sets()[n]){work={name:n,variants:JSON.parse(JSON.stringify(LOADOUT.sets()[n].variants))};v=0;ent=proxy();if(mode==='set'){dress()}panel();if(mode==='person'){LOADOUT.applySet([realEnt],work.variants,0);dress();panel()}}}});
  ui.cv.addEventListener('wheel',e=>{e.preventDefault();zoom=Math.max(1.6,Math.min(5.5,zoom+e.deltaY*.003))},{passive:false});
  d.addEventListener('click',e=>{const t=e.target.closest('[data-a],[data-p],[data-s],[data-i]');if(!t)return;
   if(t.dataset.m){setMode(t.dataset.m);return}
   if(t.dataset.v!==undefined){v=+t.dataset.v;ent=proxy();dress();panel();return}
   if(t.dataset.a==='addv'){work.variants.push(Object.assign({},JSON.parse(JSON.stringify(work.variants[v]))));v=work.variants.length-1;ent=proxy();dress();panel();return}
   if(t.dataset.a==='delv'){if(work.variants.length>1){work.variants.splice(v,1);v=Math.max(0,v-1);ent=proxy();dress();panel()}return}
   if(t.dataset.a==='saveset'){const n=prompt('Name this squad set',work.name||'My set');if(n){work.name=n;LOADOUT.saveSet(n,work.variants);panel()}return}
   if(t.dataset.a==='delset'){if(work.name&&LOADOUT.sets()[work.name]){LOADOUT.deleteSet(work.name);work.name='';panel()}return}
   if(t.dataset.a==='capture'){const k=LOADOUT.capture(squad());if(k.length){work={name:'',variants:k};v=0;setMode('set')}else alert('Nobody selected is wearing anything yet.');return}
   if(t.dataset.a==='apply'){const n=LOADOUT.applySet(squad(),work.variants,mix);panel();if(typeof log==='function')log('Outfits applied to '+n+' people.');return}
   if(t.dataset.a==='close')return close();if(t.dataset.a==='strip'){for(const s of LOADOUT.SLOTS)LOADOUT.set(ent,s,null);ent.role=null;dress();panel();return}
   if(t.dataset.p!==undefined){LOADOUT.apply(ent,t.dataset.p);dress();panel();return}
   if(t.dataset.s){cur=t.dataset.s;panel();return}
   if(t.dataset.i!==undefined){LOADOUT.set(ent,cur,t.dataset.i||null);ent.role=null;dress();panel()}})}
 let cur='head',mode='person',work={name:'',variants:[(()=>{const k={};for(const x of LOADOUT.SLOTS)k[x]=null;return k})()]},v=0,mix=.35,realEnt=null;
 const proxy=()=>({id:-1,name:work.name||'Squad set',kit:work.variants[v]});
 const squad=()=>(typeof sel!=='undefined'&&sel.length?sel:[realEnt]);
 function setMode(m){mode=m;ui.d.classList.toggle('set',m==='set');ent=m==='set'?proxy():realEnt;dress();panel()}

 const nm=id=>id?id[0].toUpperCase()+id.slice(1):'Empty';
 function panel(){const kit=LOADOUT.get(ent),filled=LOADOUT.SLOTS.filter(s=>kit[s]).length;
  ui.seg.querySelectorAll('.tab').forEach(b=>b.classList.toggle('on',b.dataset.m===mode));
  const names=Object.keys(LOADOUT.sets()),cnt=squad().length;
  ui.sets.innerHTML=`<select data-set><option value="">Saved sets…</option>${names.map(n=>`<option ${n===work.name?'selected':''}>${n}</option>`).join('')}</select> ${mode==='set'?'<button class="btn" data-a="saveset">Save set</button> <button class="btn" data-a="delset">Delete</button>':''} ${cnt>1?'<button class="btn" data-a="capture">Capture squad</button>':''}`;
  ui.tabs.innerHTML=mode==='set'?'':Object.keys(LOADOUT.PRESETS).map(k=>`<button class="tab ${ent.role===k?'on':''}" data-p="${k}">${LOADOUT.PRESETS[k].n}</button>`).join('');
  ui.vrow.innerHTML=work.variants.map((x,i)=>`<button class="tab ${i===v?'on':''}" data-v="${i}">Outfit ${i+1}</button>`).join('')+'<button class="tab" data-a="addv">+ Copy outfit</button><button class="tab" data-a="delv">Remove</button>';
  ui.apply.querySelector('[data-a=apply]').textContent='Apply to '+cnt+(cnt===1?' person':' people');
  ui.plate.innerHTML=mode==='set'?`<b>${work.name||'New squad set'}</b><span>Outfit ${v+1} of ${work.variants.length} · ${filled}/${LOADOUT.SLOTS.length} slots</span>`:`<b>${ent.name||(ent===P?'You':'Survivor')}</b><span>${ent.role&&LOADOUT.PRESETS[ent.role]?LOADOUT.PRESETS[ent.role].n:ent.role==='set'?'Squad set':'Custom'} · ${filled}/${LOADOUT.SLOTS.length} slots</span>`;
  const slot=s=>`<div class="slot ${kit[s]?'fill':''} ${cur===s?'on':''}" data-s="${s}"><i>${ico(s)}</i><div class="t"><span class="l">${LOADOUT.SLOT_NAMES[s]}</span><span class="n">${nm(kit[s])}</span></div></div>`;
  ui.L.innerHTML=LEFT.map(slot).join('');ui.R.innerHTML=RIGHT.map(slot).join('');
  const isCol=COL[LOADOUT.CATALOG[cur][0]]!==undefined,card=i=>`<div class="card ${kit[cur]===i?'sel':''}" data-i="${i}">${i&&isCol?`<span class="sw" style="background:#${COL[i].toString(16).padStart(6,'0')}"></span>`:i?ico(cur):`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><circle cx="12" cy="12" r="8"/><path d="M6 18L18 6"/></svg>`}<b>${i?nm(i):'None'}</b></div>`;
  ui.pick.innerHTML=`<h3>${LOADOUT.SLOT_NAMES[cur]}<span>${LOADOUT.CATALOG[cur].length} available</span></h3><div class="cards">${card('')}${LOADOUT.CATALOG[cur].map(card).join('')}</div>`}
 function open(e){if(!ui)mkUI();realEnt=e||(sel&&sel.length===1?sel[0]:P);ent=realEnt;mode='person';if(!e&&sel&&sel.length>1){mode='set';ent=proxy()}ui.d.classList.toggle('set',mode==='set');
  if(document.pointerLockElement)document.exitPointerLock();
  const go=()=>{ready=true;dress();panel();ui.d.classList.add('on');S.pausedU=true;S.dollPaused=true;last=performance.now();cancelAnimationFrame(raf);raf=requestAnimationFrame(loop)};
  if(ready)return go();if(loading)return;loading=true;
  R=new THREE.WebGLRenderer({canvas:ui.cv,antialias:true,alpha:true});R.setClearColor(0x000000,0);scene=new THREE.Scene();cam=new THREE.PerspectiveCamera(32,1,.1,50);
  scene.add(new THREE.HemisphereLight(0xbfd0e0,0x3a3a30,.9));const dl=new THREE.DirectionalLight(0xfff0d8,1.1);dl.position.set(2,3,3);scene.add(dl);const rim=new THREE.DirectionalLight(0x88aaff,.5);rim.position.set(-3,2,-2);scene.add(rim);
  const floor=new THREE.Mesh(new THREE.CircleGeometry(.9,40),new THREE.MeshStandardMaterial({color:0x2a3034,roughness:1}));floor.rotation.x=-Math.PI/2;scene.add(floor);
  const L=n=>new Promise((ok,no)=>new THREE.GLTFLoader().load(DIR+n+'/scene.gltf',ok,undefined,no));
  Promise.all([L(BODY),L(IDLE)]).then(([a,b])=>{build(a,b);loading=false;go()}).catch(err=>{failed=String(err);loading=false;console.warn('DOLL load failed',err)})}
 function close(){if(!ui)return;ui.d.classList.remove('on');cancelAnimationFrame(raf);if(S.dollPaused){S.pausedU=false;S.dollPaused=false}}
 const isOpen=()=>!!ui&&ui.d.classList.contains('on');
 addEventListener('keydown',ev=>{if(isOpen()){if(ev.code==='Escape'||ev.code==='KeyO'){close();ev.preventDefault()}ev.stopImmediatePropagation();return}
  if(ev.code==='KeyO'&&!ev.repeat&&$('menu').hidden){open();ev.preventDefault()}},true);
 return {dbg:()=>{let s=null;body.traverse(o=>{if(o.isSkinnedMesh)s=o});const f=m=>Array.from(m.elements).map(v=>+v.toFixed(3));return {mw:f(s.matrixWorld),bind:f(s.bindMatrix),bm:s.bindMode,par:[s.parent.name,s.parent.scale.toArray(),s.parent.quaternion.toArray()]}},open,close,isOpen,get err(){return failed},state:()=>({ready,bones:Object.keys(bones),parts:parts.length}),setRot:v=>{rot=v}};
})();
