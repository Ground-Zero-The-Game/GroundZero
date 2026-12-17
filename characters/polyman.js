'use strict';
/* ================= POLY: Polyart people and zombies, GPU-skinned and instanced =================
   A person is one instance of a skinned mesh (about 1.5-1.8k triangles). Animation clips are baked once into a float texture (one 4x4 matrix per bone per frame, already
   combined with the bind pose and scaled to metres); the vertex shader reads two frames from it, blends them by gait and moves the vertices, so hundreds of people cost a
   handful of draw calls. Far away (or from RTS height) a person becomes a small flat-coloured figure.
   - Living people: the Polyart male with idle, walk and run clips. The clip phase follows e.ph (ground distance, from gaitTick) so feet stay planted.
   - Zombies: ten Polyart zombies, each with its own skeleton, all playing the pack's single shamble loop. One instanced mesh per variant, darkened colours.
   Sleeping people and corpses are still HUM (voxel). */
const POLY=(()=>{
 const DIR='assets/polyart/',ZDIR='polyart-zombies-with-animations-free-pac',FILES={mesh:'male-basic-walk-30-frames-loop',idle:'idle-1-male-free-animation-200-frames-lo',walk:'male-basic-walk-30-frames-loop',run:'male-running-20-frames-loop',slow:'male-slow-walk-40-frames-loop',jog:'male-jogging-30-frames-loop',zomb:ZDIR};
 const MAXN=1500,MAXZ=600,NEAR=70,CLIPS=['idle','walk','run','slow','jog'],SAMPLES={idle:48,walk:30,run:20,slow:40,jog:30};
 const P={stride:{},off:{},ready:false,err:null,max:MAXN,near:0,far:0,time:0,nearScale:1,dt:0,zombies:true};let H=null,Z=null,farH=null,farZ=null;
 const load=name=>new Promise((ok,no)=>new THREE.GLTFLoader().load(DIR+name+'/scene.gltf',ok,undefined,no));
 Promise.all(Object.keys(FILES).map(k=>load(FILES[k]).then(g=>[k,g]))).then(rs=>{const G={};for(const[k,g]of rs)G[k]=g;build(G);P.ready=true}).catch(e=>{P.err=String(e);console.warn('POLY load failed',e)});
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
 function build(G){
  // ---------- living people: Polyart male
  {const root=new THREE.Group(),m=THREE.SkeletonUtils.clone(G.mesh.scene);root.add(m);const s0=boneSpan(root,m),sc=1.78/Math.max(.01,(s0.hi-s0.lo)*1.07);P.scale=sc;
   root.scale.setScalar(sc);root.position.y=-s0.lo*sc;root.updateMatrixWorld(true);
   let sk=null;m.traverse(o=>{if(o.isSkinnedMesh)sk=o});const nb=sk.skeleton.bones.length,info={};let total=0;for(const k of CLIPS)total+=SAMPLES[k];
   const data=new Float32Array(nb*4*total*4);let row=0;TT.identity();const HB=sk.skeleton.bones.findIndex(b=>/R.?Hand/i.test(b.name)),HM=[];P.handRows=HM; // weapons hook: right-hand bone matrix per baked row
   for(const k of CLIPS){const clip=G[k].animations[0],n=SAMPLES[k];info[k]={start:row,count:n,dur:clip.duration};
    const mx=new THREE.AnimationMixer(m),act=mx.clipAction(clip);act.play();
    const FL=sk.skeleton.bones.filter(b=>/(^|[^a-z])[LR].?Foot/i.test(b.name)),fp=FL.map(()=>[]);
    for(let f=0;f<n;f++){act.time=clip.duration*f/n;mx.update(0);root.updateMatrixWorld(true);bakeFrame(sk,data,row,nb,TT);if(HB>=0)HM.push(sk.skeleton.bones[HB].matrixWorld.clone());FL.forEach((b,i)=>fp[i].push(new THREE.Vector3().setFromMatrixPosition(b.matrixWorld)));row++}mx.stopAllAction();
    // metres of ground covered per cycle, from how far a planted foot slides back while it is on the ground (planted = low and, for the lowest part of its swing, slow)
    {let tot=0;for(const q of fp){const ys=q.map(v=>v.y),lo=Math.min(...ys),hi=Math.max(...ys),thr=lo+(hi-lo)*.22;let d=0,c=0;for(let f=0;f<n;f++){const a=q[f],b=q[(f+1)%n];if(a.y<thr&&b.y<thr){d+=Math.hypot(b.x-a.x,b.z-a.z);c++}}tot+=c?d/Math.max(.2,c/n):0}P.stride[k]=fp.length?tot/fp.length:0}
    {const q=fp[0]||[];let st=0;if(q.length){const ys=q.map(v=>v.y),lo=Math.min(...ys),hi=Math.max(...ys),thr=lo+(hi-lo)*.22;for(let f=0;f<n;f++)if(q[f].y<thr&&q[(f+n-1)%n].y>=thr){st=f;break}}P.off[k]=st/n}}
   const g=new THREE.BufferGeometry();for(const n of['position','normal','uv','skinIndex','skinWeight'])g.setAttribute(n,sk.geometry.getAttribute(n));g.setIndex(sk.geometry.index);
   // class of each vertex from the palette pixel under its uv
   {const img=sk.material.map.image,cv=document.createElement('canvas');cv.width=img.width;cv.height=img.height;const cx=cv.getContext('2d');cx.drawImage(img,0,0);const px=cx.getImageData(0,0,cv.width,cv.height).data,uv=g.getAttribute('uv'),cls=new Float32Array(uv.count);
    const C=[[1,253,196,164],[1,252,188,153],[1,251,180,142],[2,155,184,220],[2,120,160,208],[2,214,222,238],[3,6,30,50],[3,5,45,76],[3,8,14,19],[5,242,245,250],[4,0,0,0],[4,40,40,40]];
    for(let i=0;i<uv.count;i++){const x=Math.min(cv.width-1,Math.floor((uv.getX(i)%1)*cv.width)),y=Math.min(cv.height-1,Math.floor((uv.getY(i)%1)*cv.height)),o=(y*cv.width+x)*4;let best=0,bd=60*60*3;
     for(const c of C){const d=(px[o]-c[1])**2+(px[o+1]-c[2])**2+(px[o+2]-c[3])**2;if(d<bd){bd=d;best=c[0]}}cls[i]=best}
    g.setAttribute('cls',new THREE.BufferAttribute(cls,1))}
   H=mkSet(g,mats(sk.material.map,texOf(data,nb*4,total),new THREE.Color(1,1,1),true),MAXN,true,true);H.A=info;P.tris=H.tris;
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
 P.begin=dt=>{P.fr=(P.fr||0)+1;P.dt=dt||0;P.time+=P.dt;if(!P.ready)return;FM.multiplyMatrices(cam.projectionMatrix,cam.matrixWorldInverse);FR.setFromProjectionMatrix(FM);for(const s of all())s.n=0;for(const f of figs())f.n=0};
 // returns true when this person was drawn here (the caller then skips HUM)
 // ---- walking: pick the clips for this ground speed and play them at the speed the feet really move, so nothing skates.
 // Each clip's natural speed is measured at load (P.stride metres per cycle / clip length). A pair of neighbouring clips blends only in the middle of the gap between them,
 // and every clip is phase-shifted (P.off) so the planted foot lands at the same cycle position in all of them.
 const LADDER=[['slow',.68],['walk',1.45],['jog',2.55],['run',4]],smooth=t=>t*t*(3-2*t);
 function pose(e,seed){const A=H.A,vs=e.vs||0,idleP=P.time/A.idle.dur+seed;
  if(vs<.12){e.pcy=e.pcy??seed;return{a:A.idle,pa:idleP,b:A.idle,pb:idleP,w:0}}
  let lo,hi,w;if(vs<=LADDER[0][1]){lo='idle';hi='slow';w=smooth(Math.max(0,(vs-.12)/(LADDER[0][1]-.12)))}
  else if(vs>=LADDER[3][1]){lo=hi='run';w=0}
  else{let k=0;while(vs>LADDER[k+1][1])k++;lo=LADDER[k][0];hi=LADDER[k+1][0];w=smooth(Math.min(1,Math.max(0,((vs-LADDER[k][1])/(LADDER[k+1][1]-LADDER[k][1])-.3)/.4)))}
  const sl=P.stride[lo]||0,sh=P.stride[hi]||sl,Ls=lo==='idle'?sh:sl+(sh-sl)*w,dl=A[lo===hi?hi:(w>.5?hi:lo)].dur;
  // cycles per second that keeps the feet planted, but never faster than the animation was made for by more than a third
  const rate=Math.min(vs/Math.max(.3,Ls),1.35/dl);if(e.pcy==null)e.pcy=seed;if(e.pcf!==P.fr){e.pcf=P.fr;e.pcy=(e.pcy+P.dt*rate)%1}// once per frame, however many times it is asked
  const pc=k=>(e.pcy-(P.off[k]||0)+1)%1;
  if(lo==='idle')return{a:A.idle,pa:idleP,b:A.slow,pb:pc('slow'),w};
  return{a:A[lo],pa:pc(lo),b:A[hi],pb:pc(hi),w}}
 P.put=(e,x,y,z,ry)=>{if(!P.ready||(e.zed&&!P.zombies))return false;FS.center.set(x,y+.9,z);FS.radius=1.2;if(!FR.intersectsSphere(FS))return true;
  const dx=x-cam.position.x,dy=y-cam.position.y,dz=z-cam.position.z,d2=dx*dx+dy*dy+dz*dz,seed=((e.id||0)*.6180339)%1;Q.setFromAxisAngle(YA,ry);P3.set(x,y,z);MM.compose(P3,Q,ONE);
  if(d2>NEAR*NEAR*P.nearScale*P.nearScale){const f=e.zed?farZ:farH;if(f.n>=f.cap)return false;f.im.setMatrixAt(f.n++,MM);return true}
  if(e.zed){// ten variants, picked by id; one slow shamble loop whose speed follows how fast the zombie moves
   const s=Z[Math.floor(((e.id||0)*.754877666%1)*Z.length)];if(s.n>=s.cap)return false;const i=s.n++;s.im.setMatrixAt(i,MM);
   const vs=e.vs||0,rate=(vs<.15?.25:Math.min(2,.5+vs*.55))/s.A.dur;e.pzp=((e.pzp??seed)+P.dt*rate)%1;const ia=s.IA.array,ib=s.IB.array,o=i*4;
   ia[o]=ib[o]=s.A.start;ia[o+1]=ib[o+1]=s.A.count;ia[o+2]=ib[o+2]=e.pzp;ia[o+3]=0;return true}
  if(H.n>=H.cap)return false;const i=H.n++;H.im.setMatrixAt(i,MM);
  const o=i*4,ia=H.IA.array,ib=H.IB.array,ps=pose(e,seed),a=ps.a,b=ps.b;
  {const lk=HUM.look(e),ca=H.CA[0].array,cb=H.CA[1].array,cc=H.CA[2].array,m=mute;ca[o]=m(lk.shirt.r);ca[o+1]=m(lk.shirt.g);ca[o+2]=m(lk.shirt.b);cb[o]=m(lk.pants.r);cb[o+1]=m(lk.pants.g);cb[o+2]=m(lk.pants.b);cc[o]=m(lk.skin.r);cc[o+1]=m(lk.skin.g);cc[o+2]=m(lk.skin.b);cc[o+3]=lk.hair.r*.8+.01}
  ia[o]=a.start;ia[o+1]=a.count;ia[o+2]=ps.pa;ia[o+3]=ps.w;ib[o]=b.start;ib[o+1]=b.count;ib[o+2]=ps.pb;
  if(typeof WEAP!=='undefined')WEAP.mountPoly(e,x,y,z,ry);
  return true};
 // weapons hook: body-space matrix of the right hand for this person right now (same clip blend as put). Null until baked.
 P.hand=(e,out)=>{if(!P.ready||!P.handRows||!P.handRows.length||!H)return null;const seed=((e.id||0)*.6180339)%1,ps=pose(e,seed);
  const pick=(c,ph)=>c.start+Math.min(c.count-1,Math.floor((ph-Math.floor(ph))*c.count));const ra=pick(ps.a,ps.pa),rb=pick(ps.b,ps.pb),w=ps.w;
  const R=P.handRows,m=out||new THREE.Matrix4();m.copy(R[ra]);if(w>0){const p1=new THREE.Vector3().setFromMatrixPosition(m),p2=new THREE.Vector3().setFromMatrixPosition(R[rb]);m.setPosition(p1.lerp(p2,w))}return m};
 P.end=()=>{if(!P.ready)return;let nn=0,nf=0;
  for(const s of all()){s.im.count=s.n;s.im.visible=s.n>0;s.im.instanceMatrix.needsUpdate=true;s.IA.needsUpdate=s.IB.needsUpdate=true;if(s.CA)for(const a of s.CA){a.needsUpdate=true;a.updateRange.count=Math.max(1,s.n)*4}s.im.instanceMatrix.updateRange.count=Math.max(1,s.n)*16;s.IA.updateRange.count=s.IB.updateRange.count=Math.max(1,s.n)*4;nn+=s.n}
  for(const f of figs()){f.im.count=f.n;f.im.visible=f.n>0;f.im.instanceMatrix.needsUpdate=true;f.im.instanceMatrix.updateRange.count=Math.max(1,f.n)*16;nf+=f.n}
  P.near=nn;P.far=nf};
 P.sets=()=>({H,Z});
 return P})();
