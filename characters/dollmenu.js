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
 let ui=null,R=null,scene=null,cam=null,spin=null,body=null,gear=null,mixer=null,bones={},colorAttr=null,baseCol=null,cls=null,ent=null,ready=false,failed=null,rot=.5,zoom=4.2,loading=false,raf=0,last=0;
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
  cam.position.set(0,1.05+(zoom-4.2)*.05,zoom);cam.lookAt(0,.95,0);R.render(scene,cam)}
 // ---- page
 const CSS=`#doll{position:fixed;inset:0;z-index:60;background:#0d1012ee;display:none;color:#dfe3e0;font:14px system-ui,sans-serif}#doll.on{display:flex}
 #doll .stage{flex:1;position:relative}#doll canvas{width:100%;height:100%;display:block;cursor:grab}#doll canvas:active{cursor:grabbing}
 #doll .hint{position:absolute;left:18px;bottom:14px;opacity:.6;font-size:12px}#doll h2{margin:0 0 2px;font-size:20px}
 #doll .side{width:380px;background:#161b1ef2;border-left:1px solid #2b3338;overflow:auto;padding:16px}#doll .row{border:1px solid #2b3338;border-radius:6px;margin:6px 0;background:#1b2125}
 #doll .row>div:first-child{display:flex;justify-content:space-between;padding:9px 12px;cursor:pointer}#doll .row b{font-weight:600}#doll .row span{opacity:.7}
 #doll .opts{display:none;flex-wrap:wrap;gap:6px;padding:4px 10px 10px}#doll .row.open .opts{display:flex}#doll .row.open{border-color:#6fd36a88}
 #doll button{background:#262e33;color:#dfe3e0;border:1px solid #39444a;border-radius:5px;padding:5px 10px;cursor:pointer;font:inherit}#doll button:hover{background:#2f3a40}#doll button.sel{background:#3f6b3d;border-color:#6fd36a}
 #doll .pre{display:flex;flex-wrap:wrap;gap:6px;margin:8px 0 12px}#doll .x{position:absolute;right:400px;top:12px}`;
 function mkUI(){const st=document.createElement('style');st.textContent=CSS;document.head.appendChild(st);const d=document.createElement('div');d.id='doll';
  d.innerHTML='<div class="stage"><canvas></canvas><div class="hint">Drag to rotate · scroll to zoom · O or Esc to close</div><button class="x">Close</button></div><div class="side"></div>';document.body.appendChild(d);
  ui={d,cv:d.querySelector('canvas'),side:d.querySelector('.side')};ui.d.querySelector('.x').onclick=close;
  let drag=false,lx=0;ui.cv.addEventListener('pointerdown',e=>{drag=true;lx=e.clientX;ui.cv.setPointerCapture(e.pointerId)});ui.cv.addEventListener('pointermove',e=>{if(drag){rot+=(e.clientX-lx)*.01;lx=e.clientX}});ui.cv.addEventListener('pointerup',()=>drag=false);
  ui.cv.addEventListener('wheel',e=>{e.preventDefault();zoom=Math.max(1.6,Math.min(5,zoom+e.deltaY*.003))},{passive:false})}
 function nm(slot,id){return id?id[0].toUpperCase()+id.slice(1):'None'}
 const openRows=new Set();
 function panel(){const kit=LOADOUT.get(ent);ui.side.innerHTML=`<h2>${ent.name||(ent===P?'You':'Survivor')}</h2><div style="opacity:.6">Loadout${ent.role?' · '+LOADOUT.PRESETS[ent.role].n:''}</div><div class="pre">${Object.keys(LOADOUT.PRESETS).map(k=>`<button data-p="${k}">${LOADOUT.PRESETS[k].n}</button>`).join('')}<button data-p="">Strip</button></div>`+
  LOADOUT.SLOTS.map(s=>`<div class="row ${openRows.has(s)?'open':''}" data-s="${s}"><div><b>${LOADOUT.SLOT_NAMES[s]}</b><span>${nm(s,kit[s])}</span></div><div class="opts"><button data-i="" class="${kit[s]?'':'sel'}">None</button>${LOADOUT.CATALOG[s].map(i=>`<button data-i="${i}" class="${kit[s]===i?'sel':''}">${nm(s,i)}</button>`).join('')}</div></div>`).join('');
  ui.side.onclick=e=>{const b=e.target.closest('button'),r=e.target.closest('.row');
   if(b&&b.dataset.p!==undefined){if(b.dataset.p)LOADOUT.apply(ent,b.dataset.p);else{for(const s of LOADOUT.SLOTS)LOADOUT.set(ent,s,null);ent.role=null}dress();panel();return}
   if(b&&r&&b.dataset.i!==undefined){LOADOUT.set(ent,r.dataset.s,b.dataset.i||null);ent.role=null;dress();panel();return}
   if(r){const s=r.dataset.s;openRows.has(s)?openRows.delete(s):openRows.add(s);r.classList.toggle('open')}}}
 function open(e){if(!ui)mkUI();ent=e||(sel&&sel.length===1?sel[0]:P);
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
