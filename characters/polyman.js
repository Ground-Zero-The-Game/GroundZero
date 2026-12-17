'use strict';
/* ================= POLY: Polyart people and zombies, GPU-skinned and instanced =================
   A person is one instance of a skinned mesh (about 1.5-1.8k triangles). Animation clips are baked once into a float texture (one 4x4 matrix per bone per frame, already
   combined with the bind pose and scaled to metres); the vertex shader reads two frames from it, blends them by gait and moves the vertices, so hundreds of people cost a
   handful of draw calls. Far away (or from RTS height) a person becomes a small flat-coloured figure.
   - Living people: the Polyart male with idle, walk and run clips. The clip phase follows e.ph (ground distance, from gaitTick) so feet stay planted.
   - Zombies: ten Polyart zombies, each with its own skeleton, all playing the pack's single shamble loop. One instanced mesh per variant, darkened colours.
   Sleeping people and corpses are still HUM (voxel). */
const POLY=(()=>{
 const DIR='assets/polyart/',ZDIR='polyart-zombies-with-animations-free-pac',FILES={mesh:'male-basic-walk-30-frames-loop',idle:'idle-1-male-free-animation-200-frames-lo',walk:'male-basic-walk-30-frames-loop',run:'male-running-20-frames-loop',zomb:ZDIR};
 const UAL='assets/quaternius/animation-library/'+encodeURIComponent('Animation Library[Standard]')+'/Godot/AnimationLibrary_Godot_Standard.glb';
 const MAXN=1500,MAXZ=600,NEAR=70,CLIPS=['idle','walk','run'],SAMPLES={idle:48,walk:30,run:20};
 const P={ready:false,err:null,max:MAXN,near:0,far:0,time:0,nearScale:1,dt:0,zombies:true};let H=null,Z=null,farH=null,farZ=null;
 const load=name=>new Promise((ok,no)=>new THREE.GLTFLoader().load(DIR+name+'/scene.gltf',ok,undefined,no));
 Promise.all(Object.keys(FILES).map(k=>load(FILES[k]).then(g=>[k,g])).concat([new Promise(ok=>new THREE.GLTFLoader().load(UAL,g=>ok(['ual',g]),undefined,e=>{console.warn('POLY: no Quaternius clips',e);ok(['ual',null])}))])).then(rs=>{const G={};for(const[k,g]of rs)G[k]=g;build(G);P.ready=true}).catch(e=>{P.err=String(e);console.warn('POLY load failed',e)});
 // ---- GPU skinning from a baked bone-matrix texture
 const DECL='uniform sampler2D uAnim;attribute vec4 skinIndex;attribute vec4 skinWeight;attribute vec4 iA;attribute vec4 iB;\n'+
  'mat4 kmat(float bone,float row){int x=int(bone)*4,y=int(row);return mat4(texelFetch(uAnim,ivec2(x,y),0),texelFetch(uAnim,ivec2(x+1,y),0),texelFetch(uAnim,ivec2(x+2,y),0),texelFetch(uAnim,ivec2(x+3,y),0));}\n'+
  'mat4 skinAt(float row){return skinWeight.x*kmat(skinIndex.x,row)+skinWeight.y*kmat(skinIndex.y,row)+skinWeight.z*kmat(skinIndex.z,row)+skinWeight.w*kmat(skinIndex.w,row);}\n'+
  'mat4 humanSkin(){float ra=iA.x+min(iA.y-1.,floor(fract(iA.z)*iA.y)),rb=iB.x+min(iB.y-1.,floor(fract(iB.z)*iB.y));return skinAt(ra)*(1.-iA.w)+skinAt(rb)*iA.w;}\n';
// ---- per-person colours on the Polyart male: every vertex has a class (1 skin, 2 shirt, 3 trousers, 4 hair, 5 shoes) found from the palette texture; the fragment shader
 // multiplies that class's palette colour by (wanted colour / palette colour), so shading and detail in the texture survive.
 const REF={skin:[253,196,164],shirt:[155,184,220],pants:[6,30,50]},lin=c=>c.map(v=>Math.pow(v/255,2.2)),ref=k=>lin(REF[k]).map(v=>Math.max(v,.004)).join(',');
 const CDECL='attribute float cls;attribute vec4 iC;attribute vec4 iD;attribute vec4 iE;flat varying float vCls;varying vec3 vShirt;varying vec3 vPants;varying vec3 vSkin;varying float vHair;\n';
 const FDECL='flat varying float vCls;varying vec3 vShirt;varying vec3 vPants;varying vec3 vSkin;varying float vHair;\n';
 const FCODE='{float k=vCls;vec3 c=diffuseColor.rgb;if(k>.5&&k<1.5)c*=vSkin/max(vec3('+ref('skin')+'),vec3(.004));else if(k<2.5)c*=vShirt/vec3('+ref('shirt')+');else if(k<3.5)c*=vPants/vec3('+ref('pants')+');else if(k<4.5)c=vec3(vHair)*(.6+.8*dot(c,vec3(.3,.5,.2))*6.);else if(k>4.5)c*=vec3(.2,.17,.14);diffuseColor.rgb=c;}\n';
 function mats(map,tex,tint,colours){const u={uAnim:{value:tex}},fix=sh=>{sh.uniforms.uAnim=u.uAnim;sh.vertexShader='precision highp sampler2D;\n'+DECL+(colours?CDECL:'')+sh.vertexShader};
  const mat=new THREE.MeshStandardMaterial({map,color:tint,roughness:.9,metalness:0});
  mat.onBeforeCompile=sh=>{fix(sh);sh.vertexShader=sh.vertexShader.replace('#include <beginnormal_vertex>','mat4 hSk=humanSkin();vec3 objectNormal=normalize(mat3(hSk)*normal);').replace('#include <begin_vertex>','vec3 transformed=(hSk*vec4(position,1.)).xyz;'+(colours?'vCls=cls;vShirt=iC.xyz;vPants=iD.xyz;vSkin=iE.xyz;vHair=iE.w;':''));
   if(colours)sh.fragmentShader=FDECL+sh.fragmentShader.replace('#include <map_fragment>','#include <map_fragment>\n'+FCODE)};
  const dep=new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking});dep.onBeforeCompile=sh=>{fix(sh);sh.vertexShader=sh.vertexShader.replace('#include <begin_vertex>','mat4 hSk=humanSkin();vec3 transformed=(hSk*vec4(position,1.)).xyz;')};
  return {mat,dep}}
 const texOf=(data,W,Hh)=>{const t=new THREE.DataTexture(data,W,Hh,THREE.RGBAFormat,THREE.FloatType);t.minFilter=t.magFilter=THREE.NearestFilter;t.generateMipmaps=false;t.needsUpdate=true;return t};
 // one set = geometry + instanced mesh + the two per-instance animation attributes
 function mkSet(geo,mm,cap,shadow,colours){geo.boundingSphere=new THREE.Sphere(new THREE.Vector3(0,.9,0),1.5);
  const IA=new THREE.InstancedBufferAttribute(new Float32Array(cap*4),4),IB=new THREE.InstancedBufferAttribute(new Float32Array(cap*4),4);IA.setUsage(THREE.DynamicDrawUsage);IB.setUsage(THREE.DynamicDrawUsage);geo.setAttribute('iA',IA);geo.setAttribute('iB',IB);let CA=null;if(colours){CA=['iC','iD','iE'].map(n=>{const a=new THREE.InstancedBufferAttribute(new Float32Array(cap*4),4);a.setUsage(THREE.DynamicDrawUsage);geo.setAttribute(n,a);return a})}
  const im=new THREE.InstancedMesh(geo,mm.mat,cap);im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);im.frustumCulled=false;im.castShadow=shadow;im.receiveShadow=true;if(shadow)im.customDepthMaterial=mm.dep;im.count=0;scene.add(im);
  return {im,IA,IB,CA,n:0,cap,tris:geo.index.count/3,A:null}}
 // a mini figure for far away: head, torso, legs as boxes (no animation)
 function figure(cs,cp,ck,cap){const pos=[],col=[],idx=[],box=(x0,y0,z0,x1,y1,z1,c)=>{const b=pos.length/3,V=[[x0,y0,z0],[x1,y0,z0],[x1,y1,z0],[x0,y1,z0],[x0,y0,z1],[x1,y0,z1],[x1,y1,z1],[x0,y1,z1]];for(const p of V){pos.push(...p);col.push(c.r,c.g,c.b)}
   for(const f of[[0,2,1,0,3,2],[4,5,6,4,6,7],[0,1,5,0,5,4],[3,6,2,3,7,6],[0,4,7,0,7,3],[1,2,6,1,6,5]])idx.push(...f.map(i=>b+i))};
  const c=h=>new THREE.Color(h).convertSRGBToLinear();box(-.2,.85,-.11,.2,1.5,.11,c(cs));box(-.17,0,-.1,.17,.88,.1,c(cp));box(-.1,1.5,-.1,.1,1.74,.1,c(ck));
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.setIndex(idx);g.computeVertexNormals();g.boundingSphere=new THREE.Sphere(new THREE.Vector3(0,.9,0),1.2);
  const im=new THREE.InstancedMesh(g,new THREE.MeshStandardMaterial({vertexColors:true,roughness:.95}),cap);im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);im.frustumCulled=false;im.castShadow=false;im.receiveShadow=false;im.count=0;scene.add(im);return {im,n:0,cap}}
 // merge skinned geometries that share one skeleton (a body and its hair)
 function merge(list){let nv=0,ni=0;for(const g of list){nv+=g.getAttribute('position').count;ni+=g.index.count}
  const o={position:new Float32Array(nv*3),normal:new Float32Array(nv*3),uv:new Float32Array(nv*2),skinIndex:new Float32Array(nv*4),skinWeight:new Float32Array(nv*4)},ix=new Uint32Array(ni);let vo=0,io=0;
  for(const g of list){const n=g.getAttribute('position').count;for(const k in o){const a=g.getAttribute(k),sz=a.itemSize;for(let i=0;i<n;i++)for(let c=0;c<sz;c++)o[k][(vo+i)*sz+c]=a.array[i*sz+c]}
   for(let i=0;i<g.index.count;i++)ix[io+i]=g.index.array[i]+vo;vo+=n;io+=g.index.count}
  const g=new THREE.BufferGeometry();for(const k in o)g.setAttribute(k,new THREE.BufferAttribute(o[k],k==='position'||k==='normal'?3:k==='uv'?2:4));g.setIndex(new THREE.BufferAttribute(ix,1));return g}
 const bm=new THREE.Matrix4(),K=new THREE.Matrix4(),TT=new THREE.Matrix4();
 const boneSpan=(root,m)=>{root.updateMatrixWorld(true);let lo=1e9,hi=-1e9,cx=0,cz=0,n=0;const v=new THREE.Vector3();m.traverse(o=>{if(o.isBone){o.getWorldPosition(v);lo=Math.min(lo,v.y);hi=Math.max(hi,v.y);cx+=v.x;cz+=v.z;n++}});return {lo,hi,cx:cx/n,cz:cz/n}};
 // write one frame of bone matrices (mesh space to model space) for a skinned mesh into the texture data; T places it (centred, standing on y=0)
 function bakeFrame(sk,data,row,nb,T){sk.skeleton.update();const bmat=sk.skeleton.boneMatrices,W=nb*4;
  for(let b=0;b<nb;b++){bm.fromArray(bmat,b*16);K.copy(T).multiply(sk.matrixWorld).multiply(sk.bindMatrixInverse).multiply(bm).multiply(sk.bindMatrix);K.toArray(data,(row*W+b*4)*4)}}
// ---- Quaternius clips on the Polyart skeleton. Both rigs are T-posed and face +z, so each mapped bone copies the *world-space change* from its rest pose
 // (source world rotation x inverse source rest rotation x target rest rotation); the hips also move, scaled by the hip heights. Spine and fingers are matched approximately.
 const nn=n=>n.toLowerCase().replace(/[^a-z0-9]/g,'');
 const MAP=(()=>{const m=[['pelvis','hips'],['spine0','spine001'],['spine1','spine003'],['neck','neck'],['head','head']];
  for(const[S,s]of[['L','l'],['R','r']]){m.push([S+'clavicle','shoulder'+s],[S+'upperarm','upperarm'+s],[S+'forearm','forearm'+s],[S+'hand','hand'+s],[S+'finger0','thumb01'+s],[S+'finger01','thumb02'+s],[S+'finger1','findex01'+s],[S+'finger11','findex02'+s],[S+'thigh','thigh'+s],[S+'calf','shin'+s],[S+'foot','foot'+s],[S+'toe0','toe'+s])}return m})();
 const EXTRA=[['Crouch_Idle_Loop','crouchIdle',24],['Crouch_Fwd_Loop','crouchWalk',30],['Pistol_Aim_Neutral','aim',2],['Pistol_Shoot','shoot',20],['Death01','die',44],['Hit_Chest','hit',16]];
 const qa=new THREE.Quaternion(),qb=new THREE.Quaternion(),qc=new THREE.Quaternion(),va=new THREE.Vector3(),vb=new THREE.Vector3(),ma=new THREE.Matrix4(),mb=new THREE.Matrix4();
 function bindWorld(skel,i){ma.copy(skel.boneInverses[i]).invert();const q=new THREE.Quaternion(),p=new THREE.Vector3();ma.decompose(p,q,vb);return {q,p}}
 function retarget(ual,root,m,sk,data,row0,nb,T){
  const src=ual.scene,ssk=[];src.traverse(o=>{if(o.isSkinnedMesh)ssk.push(o)});const sskel=ssk[0].skeleton,sb=new Map();sskel.bones.forEach((b,i)=>sb.set(nn(b.name).replace(/^def/,''),{b,rest:bindWorld(sskel,i)}));
  src.updateMatrixWorld(true);const tb=sk.skeleton.bones,pairs=[],tr=new Map();
  tb.forEach((b,i)=>tr.set(b,bindWorld(sk.skeleton,i)));
  for(const[tk,sk2]of MAP){const sbn=sb.get(sk2.replace(/\./g,''));const b=tb.find(x=>nn(x.name).replace(/^bip/,'').startsWith(tk.toLowerCase())&&!(tk==='spine0'&&/spine1/.test(nn(x.name)))&&!(tk==='finger0'&&/finger0[1-9]/.test(nn(x.name)))&&!(tk==='finger1'&&/finger1[1-9]/.test(nn(x.name))));
   if(b&&sbn)pairs.push({t:b,s:sbn})}
  if(pairs.length<20)throw new Error('retarget: only '+pairs.length+' bones matched');
  const pel=pairs.find(p=>/pelvis/.test(nn(p.t.name))),ratio=Math.max(.3,tr.get(pel.t).p.clone().applyMatrix4(root.matrixWorld).y/Math.max(.1,pel.s.rest.p.y));
  const restWorldP=tr.get(pel.t).p.clone().applyMatrix4(root.matrixWorld),restLocalQ=new Map(),by=new Map(pairs.map(p=>[p.t,p]));
  // rest local rotations of every target bone, from the bind pose
  tb.forEach(b=>{const par=tb.indexOf(b.parent);const pq=par>=0?tr.get(b.parent).q:new THREE.Quaternion().setFromRotationMatrix(b.parent?b.parent.matrixWorld:new THREE.Matrix4());restLocalQ.set(b,pq.clone().invert().multiply(tr.get(b).q))});
  const info={};let row=row0;
  for(const[name,key,cap]of EXTRA){const clip=ual.animations.find(a=>a.name===name);if(!clip)continue;const n=Math.max(2,Math.min(cap,Math.round(clip.duration*24)));info[key]={start:row,count:n,dur:clip.duration};
   const mx=new THREE.AnimationMixer(src),act=mx.clipAction(clip);act.play();
   for(let f=0;f<n;f++){act.time=clip.duration*Math.min(f,n-1)/n;mx.update(0);src.updateMatrixWorld(true);
    for(const b of tb){const pr=by.get(b);let q;
     if(pr){src.updateMatrixWorld(false);pr.s.b.matrixWorld.decompose(va,qa,vb);qa.multiply(qb.copy(pr.s.rest.q).invert());q=qa.multiply(tr.get(b).q)}
     else{const pq=b.parent?new THREE.Quaternion().setFromRotationMatrix(b.parent.matrixWorld):new THREE.Quaternion();q=pq.multiply(restLocalQ.get(b))}
     // local = inverse(parent world) * wanted world
     const pw=new THREE.Quaternion();if(b.parent){b.parent.matrixWorld.decompose(va,pw,vb)}b.quaternion.copy(pw.invert().multiply(q));
     if(pr&&b===pel.t){pr.s.b.matrixWorld.decompose(va,qc,vb);const d=va.clone().sub(new THREE.Vector3().copy(pel.s.rest.p)).multiplyScalar(ratio),want=restWorldP.clone().add(d);b.position.copy(b.parent.worldToLocal(want))}
     b.updateMatrixWorld(false)}
    root.updateMatrixWorld(true);bakeFrame(sk,data,row,nb,T);row++}
   mx.stopAllAction()}
  return {info,rows:row-row0}}
 function build(G){
  // ---------- living people: Polyart male
  {const root=new THREE.Group(),m=THREE.SkeletonUtils.clone(G.mesh.scene);root.add(m);const s0=boneSpan(root,m),sc=1.78/Math.max(.01,(s0.hi-s0.lo)*1.07);P.scale=sc;
   root.scale.setScalar(sc);root.position.y=-s0.lo*sc;root.updateMatrixWorld(true);
   let sk=null;m.traverse(o=>{if(o.isSkinnedMesh)sk=o});const nb=sk.skeleton.bones.length,info={};let total=0;for(const k of CLIPS)total+=SAMPLES[k];
   const extraRows=G.ual?EXTRA.reduce((a,e)=>a+Math.max(2,Math.min(e[2],Math.round(((G.ual.animations.find(x=>x.name===e[0])||{duration:0}).duration)*24))),0):0;
   const data=new Float32Array(nb*4*(total+extraRows)*4);let row=0;TT.identity();
   for(const k of CLIPS){const clip=G[k].animations[0],n=SAMPLES[k];info[k]={start:row,count:n,dur:clip.duration};
    const mx=new THREE.AnimationMixer(m),act=mx.clipAction(clip);act.play();
    for(let f=0;f<n;f++){act.time=clip.duration*f/n;mx.update(0);root.updateMatrixWorld(true);bakeFrame(sk,data,row,nb,TT);row++}mx.stopAllAction()}
   if(G.ual){try{const r=retarget(G.ual,root,m,sk,data,row,nb,TT);Object.assign(info,r.info);row+=r.rows;P.extra=Object.keys(r.info)}catch(e){console.warn('POLY retarget failed',e);P.extraErr=String(e)}}
   const g=new THREE.BufferGeometry();for(const n of['position','normal','uv','skinIndex','skinWeight'])g.setAttribute(n,sk.geometry.getAttribute(n));g.setIndex(sk.geometry.index);
   // class of each vertex from the palette pixel under its uv
   {const img=sk.material.map.image,cv=document.createElement('canvas');cv.width=img.width;cv.height=img.height;const cx=cv.getContext('2d');cx.drawImage(img,0,0);const px=cx.getImageData(0,0,cv.width,cv.height).data,uv=g.getAttribute('uv'),cls=new Float32Array(uv.count);
    const C=[[1,253,196,164],[1,252,188,153],[1,251,180,142],[2,155,184,220],[2,120,160,208],[2,214,222,238],[3,6,30,50],[3,5,45,76],[3,8,14,19],[5,242,245,250],[4,0,0,0],[4,40,40,40]];
    for(let i=0;i<uv.count;i++){const x=Math.min(cv.width-1,Math.floor((uv.getX(i)%1)*cv.width)),y=Math.min(cv.height-1,Math.floor((uv.getY(i)%1)*cv.height)),o=(y*cv.width+x)*4;let best=0,bd=60*60*3;
     for(const c of C){const d=(px[o]-c[1])**2+(px[o+1]-c[2])**2+(px[o+2]-c[3])**2;if(d<bd){bd=d;best=c[0]}}cls[i]=best}
    g.setAttribute('cls',new THREE.BufferAttribute(cls,1))}
   H=mkSet(g,mats(sk.material.map,texOf(data,nb*4,total+extraRows),new THREE.Color(1,1,1),true),MAXN,true,true);H.A=info;P.tris=H.tris;
   farH=figure(0x6a7e98,0x242a38,0xc89a7c,MAXN)}
  // ---------- zombies: ten skeletons in one file, one shared clip; each is baked relative to its own centre
  {const root=new THREE.Group(),m=THREE.SkeletonUtils.clone(G.zomb.scene);root.add(m);root.scale.setScalar(P.scale);root.updateMatrixWorld(true);
   const skins=new Map();m.traverse(o=>{if(o.isSkinnedMesh){const k=o.skeleton;let e=skins.get(k);if(!e)skins.set(k,e={meshes:[]});e.meshes.push(o)}});
   const clip=G.zomb.animations[0],mx=new THREE.AnimationMixer(m),act=mx.clipAction(clip);act.play();act.time=0;mx.update(0);root.updateMatrixWorld(true);
   const vars=[];for(const[skel,e]of skins){const body=e.meshes[0],nb=skel.bones.length;let lo=1e9,cx=0,cz=0,n=0;const v=new THREE.Vector3();for(const b of skel.bones){b.getWorldPosition(v);lo=Math.min(lo,v.y);cx+=v.x;cz+=v.z;n++}
    // stand on y=0 and centre over the origin; the rest pose is a hunch, so the lowest bone (a foot or toe) is the ground
    TT.makeTranslation(-cx/n,-lo,-cz/n);vars.push({e,body,nb,T:TT.clone(),data:new Float32Array(nb*4*Math.ceil(clip.duration*30)*4)})}
   const frames=Math.ceil(clip.duration*30);
   for(let f=0;f<frames;f++){act.time=clip.duration*f/frames;mx.update(0);root.updateMatrixWorld(true);for(const V of vars)bakeFrame(V.body,V.data,f,V.nb,V.T)}
   mx.stopAllAction();Z=[];const tint=new THREE.Color(.62,.66,.6);
   for(const V of vars){const g=merge(V.e.meshes.map(o=>o.geometry));const s=mkSet(g,mats(V.body.material.map,texOf(V.data,V.nb*4,frames),tint),MAXZ,true);s.A={start:0,count:frames,dur:clip.duration};Z.push(s)}
   farZ=figure(0x4a4a3c,0x2a2c2a,0x7a8a68,MAXN)}}
 const FR=new THREE.Frustum(),FM=new THREE.Matrix4(),FS=new THREE.Sphere(),Q=new THREE.Quaternion(),YA=new THREE.Vector3(0,1,0),P3=new THREE.Vector3(),ONE=new THREE.Vector3(1,1,1),MM=new THREE.Matrix4();
 const all=()=>[H,...(Z||[])].filter(Boolean),figs=()=>[farH,farZ].filter(Boolean);
 const mute=v=>v*.85;// colours from HUM.look are muted a little so the palette reads as one game
 function colours(i,lk,o){const a=H.CA[0].array,b=H.CA[1].array,c=H.CA[2].array,m=mute;a[o]=m(lk.shirt.r);a[o+1]=m(lk.shirt.g);a[o+2]=m(lk.shirt.b);b[o]=m(lk.pants.r);b[o+1]=m(lk.pants.g);b[o+2]=m(lk.pants.b);c[o]=m(lk.skin.r);c[o+1]=m(lk.skin.g);c[o+2]=m(lk.skin.b);c[o+3]=lk.hair.r*.8+.01}
 P.begin=dt=>{P.dt=dt||0;P.time+=P.dt;if(!P.ready)return;FM.multiplyMatrices(cam.projectionMatrix,cam.matrixWorldInverse);FR.setFromProjectionMatrix(FM);for(const s of all())s.n=0;for(const f of figs())f.n=0};
 // returns true when this person was drawn here (the caller then skips HUM)
 P.put=(e,x,y,z,ry)=>{if(!P.ready||(e.zed&&!P.zombies))return false;FS.center.set(x,y+.9,z);FS.radius=1.2;if(!FR.intersectsSphere(FS))return true;
  const dx=x-cam.position.x,dy=y-cam.position.y,dz=z-cam.position.z,d2=dx*dx+dy*dy+dz*dz,seed=((e.id||0)*.6180339)%1;Q.setFromAxisAngle(YA,ry);P3.set(x,y,z);MM.compose(P3,Q,ONE);
  if(d2>NEAR*NEAR*P.nearScale*P.nearScale){const f=e.zed?farZ:farH;if(f.n>=f.cap)return false;f.im.setMatrixAt(f.n++,MM);return true}
  if(e.zed){// ten variants, picked by id; one slow shamble loop whose speed follows how fast the zombie moves
   const s=Z[Math.floor(((e.id||0)*.754877666%1)*Z.length)];if(s.n>=s.cap)return false;const i=s.n++;s.im.setMatrixAt(i,MM);
   const vs=e.vs||0,rate=(vs<.15?.25:Math.min(2,.5+vs*.55))/s.A.dur;e.pzp=((e.pzp??seed)+P.dt*rate)%1;const ia=s.IA.array,ib=s.IB.array,o=i*4;
   ia[o]=ib[o]=s.A.start;ia[o+1]=ib[o+1]=s.A.count;ia[o+2]=ib[o+2]=e.pzp;ia[o+3]=0;return true}
  if(H.n>=H.cap)return false;const i=H.n++;H.im.setMatrixAt(i,MM);
  const g=e.gait||0,mv=Math.min(1,g),run=Math.min(1,Math.max(0,g-1)),cyc=(e.ph||0)/6.2831853,A=H.A,X=A;
  const ia=H.IA.array,ib=H.IB.array,o=i*4,idle=P.time/A.idle.dur+seed,aimw=e.aimW||0;
  // a shot is spotted when the weapon cooldown jumps up (combat sets e.cd); shotT counts seconds since then
  e.shotT=(e.shotT==null?9:e.shotT)+P.dt;if((e.cd||0)>(e.pcd||0)+.04)e.shotT=0;e.pcd=e.cd||0;
  const set=(a,pa,b,pb,w)=>{ia[o]=a.start;ia[o+1]=a.count;ia[o+2]=pa;ia[o+3]=w;ib[o]=b.start;ib[o+1]=b.count;ib[o+2]=pb};
  if(X.shoot&&e.shotT<X.shoot.dur&&g<.3&&aimw>.2)set(X.aim,0,X.shoot,e.shotT/X.shoot.dur,1);// firing from the aim pose
  else if(X.crouchIdle&&e.crouch)set(X.crouchIdle,idle,X.crouchWalk,cyc,Math.min(1,g*2));
  else if(X.aim&&aimw>.5&&g<.3)set(X.idle,idle,X.aim,0,Math.min(1,(aimw-.5)*2));// gun raised while standing (no upper-body layering yet, so moving keeps the walk)
  else if(g<=1)set(A.idle,idle,A.walk,cyc,mv);
  else set(A.walk,cyc,A.run,cyc,run);
  colours(i,HUM.look(e),o);return true};
 // a dead person: Quaternius death clip played once from the moment of death (c.t seconds) and held on its last frame
 P.corpse=(c,x,y,z,ry)=>{if(!P.ready||c.zed||!H.A.die||H.n>=H.cap)return false;FS.center.set(x,y+.5,z);FS.radius=1.4;if(!FR.intersectsSphere(FS))return true;
  const dx=x-cam.position.x,dy=y-cam.position.y,dz=z-cam.position.z;if(dx*dx+dy*dy+dz*dz>NEAR*NEAR*P.nearScale*P.nearScale*.5)return false;
  Q.setFromAxisAngle(YA,ry);P3.set(x,y,z);MM.compose(P3,Q,ONE);const i=H.n++,o=i*4,A=H.A.die,ia=H.IA.array,ib=H.IB.array,ph=Math.min(.999,(c.t||0)/A.dur);H.im.setMatrixAt(i,MM);
  ia[o]=ib[o]=A.start;ia[o+1]=ib[o+1]=A.count;ia[o+2]=ib[o+2]=ph;ia[o+3]=0;colours(i,HUM.look(c),o);return true};
 P.end=()=>{if(!P.ready)return;let nn=0,nf=0;
  for(const s of all()){s.im.count=s.n;s.im.visible=s.n>0;s.im.instanceMatrix.needsUpdate=true;s.IA.needsUpdate=s.IB.needsUpdate=true;if(s.CA)for(const a of s.CA){a.needsUpdate=true;a.updateRange.count=Math.max(1,s.n)*4}s.im.instanceMatrix.updateRange.count=Math.max(1,s.n)*16;s.IA.updateRange.count=s.IB.updateRange.count=Math.max(1,s.n)*4;nn+=s.n}
  for(const f of figs()){f.im.count=f.n;f.im.visible=f.n>0;f.im.instanceMatrix.needsUpdate=true;f.im.instanceMatrix.updateRange.count=Math.max(1,f.n)*16;nf+=f.n}
  P.near=nn;P.far=nf};
 P.sets=()=>({H,Z});
 return P})();
