'use strict';
/* ================= POLY: Polyart people, GPU-skinned and instanced =================
   Every living, non-zombie person is one instance of a single mesh (the Polyart male, ~1.5k triangles). The idle, walk and run clips are baked once into a float texture
   (one 4x4 matrix per bone per frame, already combined with the bind pose and scaled to metres). The vertex shader reads two clips from it, blends them by the person's gait
   and moves the vertices, so hundreds of people cost two draw calls. Far away (or from RTS height) a person becomes a tiny flat-coloured figure.
   Feet stay planted because the clip phase follows e.ph, the same distance-driven phase gaitTick gives everyone.
   Zombies and the sleeping/dead are still HUM (voxel) until step 3. */
const POLY=(()=>{
 const DIR='assets/polyart/',FILES={mesh:'male-basic-walk-30-frames-loop',idle:'idle-1-male-free-animation-200-frames-lo',walk:'male-basic-walk-30-frames-loop',run:'male-running-20-frames-loop'};
 const MAXN=1500,NEAR=70,CLIPS=['idle','walk','run'],SAMPLES={idle:48,walk:30,run:20};
 const P={ready:false,err:null,max:MAXN,near:0,far:0,time:0,nearScale:1};let near=null,far=null,A=null;
 const U={uAnim:{value:null},uBones:{value:1}};
 const load=name=>new Promise((ok,no)=>new THREE.GLTFLoader().load(DIR+name+'/scene.gltf',ok,undefined,no));
 Promise.all(Object.keys(FILES).map(k=>load(FILES[k]).then(g=>[k,g]))).then(rs=>{const G={};for(const[k,g]of rs)G[k]=g;build(G)}).catch(e=>{P.err=String(e);console.warn('POLY load failed',e)});
 function build(G){
  // a clone to pose while baking; measure height from its bones so the person ends up 1.78 m tall standing on y=0
  const root=new THREE.Group(),m=THREE.SkeletonUtils.clone(G.mesh.scene);root.add(m);root.updateMatrixWorld(true);
  let lo=1e9,hi=-1e9;const v=new THREE.Vector3();m.traverse(o=>{if(o.isBone){o.getWorldPosition(v);lo=Math.min(lo,v.y);hi=Math.max(hi,v.y)}});
  const sc=1.78/Math.max(.01,(hi-lo)*1.07);root.scale.setScalar(sc);root.position.y=-lo*sc;root.updateMatrixWorld(true);
  let sk=null;m.traverse(o=>{if(o.isSkinnedMesh)sk=o});const nb=sk.skeleton.bones.length;
  // bake: rows = frames of all clips, 4 texels (one mat4) per bone
  const rows=[],info={};let total=0;for(const k of CLIPS)total+=SAMPLES[k];
  const HB=sk.skeleton.bones.findIndex(b=>/R.?Hand/i.test(b.name)),HM=[];const W=nb*4,tex=new Float32Array(W*total*4),bm=new THREE.Matrix4(),K=new THREE.Matrix4(),BI=sk.bindMatrixInverse,BM=sk.bindMatrix;let row=0;
  for(const k of CLIPS){const clip=G[k].animations[0],n=SAMPLES[k];info[k]={start:row,count:n,dur:clip.duration};
   const mx=new THREE.AnimationMixer(m),act=mx.clipAction(clip);act.play();
   for(let f=0;f<n;f++){act.time=clip.duration*f/n;mx.update(0);root.updateMatrixWorld(true);sk.skeleton.update();
    const bmat=sk.skeleton.boneMatrices;
    HM.push(sk.skeleton.bones[HB].matrixWorld.clone());
    for(let b=0;b<nb;b++){bm.fromArray(bmat,b*16);K.copy(sk.matrixWorld).multiply(BI).multiply(bm).multiply(BM);K.toArray(tex,(row*W+b*4)*4)}
    row++}
   mx.stopAllAction()}
  const t=new THREE.DataTexture(tex,W,total,THREE.RGBAFormat,THREE.FloatType);t.minFilter=t.magFilter=THREE.NearestFilter;t.generateMipmaps=false;t.needsUpdate=true;
  U.uAnim.value=t;U.uBones.value=nb;A=info;P.handRows=HM; // weapons hook: right-hand bone matrix (body space, metres) per baked row
  // geometry: bind-pose attributes only; the instanced shader does the skinning
  const sg=sk.geometry,g=new THREE.BufferGeometry();for(const n of['position','normal','uv','skinIndex','skinWeight'])g.setAttribute(n,sg.getAttribute(n));g.setIndex(sg.index);g.boundingSphere=new THREE.Sphere(new THREE.Vector3(0,.9,0),1.5);
  const IA=new THREE.InstancedBufferAttribute(new Float32Array(MAXN*4),4),IB=new THREE.InstancedBufferAttribute(new Float32Array(MAXN*4),4);IA.setUsage(THREE.DynamicDrawUsage);IB.setUsage(THREE.DynamicDrawUsage);g.setAttribute('iA',IA);g.setAttribute('iB',IB);
  const src=sk.material,mat=new THREE.MeshStandardMaterial({map:src.map,color:0xffffff,roughness:.9,metalness:0});
  const DECL='uniform sampler2D uAnim;uniform float uBones;attribute vec4 skinIndex;attribute vec4 skinWeight;attribute vec4 iA;attribute vec4 iB;\n'+
   'mat4 kmat(float bone,float row){int x=int(bone)*4,y=int(row);return mat4(texelFetch(uAnim,ivec2(x,y),0),texelFetch(uAnim,ivec2(x+1,y),0),texelFetch(uAnim,ivec2(x+2,y),0),texelFetch(uAnim,ivec2(x+3,y),0));}\n'+
   'mat4 skinAt(float row){return skinWeight.x*kmat(skinIndex.x,row)+skinWeight.y*kmat(skinIndex.y,row)+skinWeight.z*kmat(skinIndex.z,row)+skinWeight.w*kmat(skinIndex.w,row);}\n'+
   'mat4 humanSkin(){float ra=iA.x+min(iA.y-1.,floor(fract(iA.z)*iA.y)),rb=iB.x+min(iB.y-1.,floor(fract(iB.z)*iB.y));return skinAt(ra)*(1.-iA.w)+skinAt(rb)*iA.w;}\n';
  const fix=sh=>{sh.uniforms.uAnim=U.uAnim;sh.uniforms.uBones=U.uBones;sh.vertexShader='precision highp sampler2D;\n'+DECL+sh.vertexShader};
  mat.onBeforeCompile=sh=>{fix(sh);sh.vertexShader=sh.vertexShader.replace('#include <beginnormal_vertex>','mat4 hSk=humanSkin();vec3 objectNormal=normalize(mat3(hSk)*normal);').replace('#include <begin_vertex>','vec3 transformed=(hSk*vec4(position,1.)).xyz;')};
  const dep=new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking});dep.onBeforeCompile=sh=>{fix(sh);sh.vertexShader=sh.vertexShader.replace('#include <begin_vertex>','mat4 hSk=humanSkin();vec3 transformed=(hSk*vec4(position,1.)).xyz;')};
  const im=new THREE.InstancedMesh(g,mat,MAXN);im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);im.frustumCulled=false;im.castShadow=true;im.receiveShadow=true;im.customDepthMaterial=dep;im.count=0;scene.add(im);
  // far figure: head, torso and legs as three boxes in the person's colours (shirt, trousers, skin), no animation
  const pos=[],col=[],idx=[],box=(x0,y0,z0,x1,y1,z1,c)=>{const b=pos.length/3,V=[[x0,y0,z0],[x1,y0,z0],[x1,y1,z0],[x0,y1,z0],[x0,y0,z1],[x1,y0,z1],[x1,y1,z1],[x0,y1,z1]];for(const p of V){pos.push(...p);col.push(c.r,c.g,c.b)}
   for(const f of[[0,2,1,0,3,2],[4,5,6,4,6,7],[0,1,5,0,5,4],[3,6,2,3,7,6],[0,4,7,0,7,3],[1,2,6,1,6,5]])idx.push(...f.map(i=>b+i))};
  const cs=new THREE.Color(0x6a7e98).convertSRGBToLinear(),cp=new THREE.Color(0x242a38).convertSRGBToLinear(),ck=new THREE.Color(0xc89a7c).convertSRGBToLinear();
  box(-.2,.85,-.11,.2,1.5,.11,cs);box(-.17,0,-.1,.17,.88,.1,cp);box(-.1,1.5,-.1,.1,1.74,.1,ck);
  const fg=new THREE.BufferGeometry();fg.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));fg.setAttribute('color',new THREE.Float32BufferAttribute(col,3));fg.setIndex(idx);fg.computeVertexNormals();fg.boundingSphere=new THREE.Sphere(new THREE.Vector3(0,.9,0),1.2);
  const fm=new THREE.InstancedMesh(fg,new THREE.MeshStandardMaterial({vertexColors:true,roughness:.95}),MAXN);fm.instanceMatrix.setUsage(THREE.DynamicDrawUsage);fm.frustumCulled=false;fm.castShadow=false;fm.receiveShadow=false;fm.count=0;scene.add(fm);
  near={im,IA,IB,n:0,tris:sg.index.count/3};far={im:fm,n:0,tris:idx.length/3};P.tris=near.tris;P.ready=true}
 const FR=new THREE.Frustum(),FM=new THREE.Matrix4(),FS=new THREE.Sphere(),Q=new THREE.Quaternion(),YA=new THREE.Vector3(0,1,0),P3=new THREE.Vector3(),ONE=new THREE.Vector3(1,1,1),MM=new THREE.Matrix4();
 P.begin=dt=>{P.time+=dt||0;if(!P.ready)return;FM.multiplyMatrices(cam.projectionMatrix,cam.matrixWorldInverse);FR.setFromProjectionMatrix(FM);near.n=0;far.n=0};
 // returns true when this person was drawn here (the caller then skips HUM)
 P.put=(e,x,y,z,ry)=>{if(!P.ready||e.zed)return false;FS.center.set(x,y+.9,z);FS.radius=1.2;if(!FR.intersectsSphere(FS))return true;
  const dx=x-cam.position.x,dy=y-cam.position.y,dz=z-cam.position.z,d2=dx*dx+dy*dy+dz*dz;Q.setFromAxisAngle(YA,ry);P3.set(x,y,z);MM.compose(P3,Q,ONE);
  if(d2>NEAR*NEAR*P.nearScale*P.nearScale){if(far.n>=MAXN)return false;far.im.setMatrixAt(far.n++,MM);return true}
  if(near.n>=MAXN)return false;const i=near.n++;near.im.setMatrixAt(i,MM);
  const g=e.gait||0,mv=Math.min(1,g),run=Math.min(1,Math.max(0,g-1)),seed=((e.id||0)*.6180339)%1,cyc=(e.ph||0)/6.2831853;
  const ia=near.IA.array,ib=near.IB.array,o=i*4,idle=P.time/A.idle.dur+seed;
  if(g<=1){ia[o]=A.idle.start;ia[o+1]=A.idle.count;ia[o+2]=idle;ia[o+3]=mv;ib[o]=A.walk.start;ib[o+1]=A.walk.count;ib[o+2]=cyc}
  else{ia[o]=A.walk.start;ia[o+1]=A.walk.count;ia[o+2]=cyc;ia[o+3]=run;ib[o]=A.run.start;ib[o+1]=A.run.count;ib[o+2]=cyc}
  if(typeof WEAP!=='undefined')WEAP.mountPoly(e,x,y,z,ry);
  return true};
 // weapons hook: body-space matrix of the right hand for this person right now (same clip blend as put). Null until baked.
 P.hand=(e,out)=>{if(!P.ready||!P.handRows)return null;const g=e.gait||0,mv=Math.min(1,g),run=Math.min(1,Math.max(0,g-1)),seed=((e.id||0)*.6180339)%1,cyc=(e.ph||0)/6.2831853,idle=P.time/A.idle.dur+seed;
  const pick=(c,ph)=>c.start+Math.min(c.count-1,Math.floor((ph-Math.floor(ph))*c.count));let ra,rb,w;
  if(g<=1){ra=pick(A.idle,idle);rb=pick(A.walk,cyc);w=mv}else{ra=pick(A.walk,cyc);rb=pick(A.run,cyc);w=run}
  const H=P.handRows,m=out||new THREE.Matrix4();m.copy(H[ra]);if(w>0){const p1=new THREE.Vector3().setFromMatrixPosition(m),p2=new THREE.Vector3().setFromMatrixPosition(H[rb]);m.setPosition(p1.lerp(p2,w))}return m};
 P.end=()=>{if(!P.ready)return;near.im.count=near.n;far.im.count=far.n;near.im.visible=near.n>0;far.im.visible=far.n>0;near.im.instanceMatrix.needsUpdate=far.im.instanceMatrix.needsUpdate=true;near.IA.needsUpdate=near.IB.needsUpdate=true;
  near.im.instanceMatrix.updateRange.count=Math.max(1,near.n)*16;far.im.instanceMatrix.updateRange.count=Math.max(1,far.n)*16;near.IA.updateRange.count=near.IB.updateRange.count=Math.max(1,near.n)*4;
  P.near=near.n;P.far=far.n};
 return P})();
