'use strict';
/* ================= flora: trees, bushes, grass and crops ================= */
// Stylized low poly in the polyart look: faceted, flat-shaded shapes in muted colours. Everything is instanced.
//  - FLORA.tree(x,z,scale,o) / FLORA.bush(x,z,r,o) / FLORA.grass(x,z,n,o) collect plants while layout.js dresses
//    the land; FLORA.finish() turns them into one InstancedMesh per model variant.
//  - Grass and wheat are not stored for the whole map: a ring of 12 m cells around the player is filled as they move,
//    and the blades shrink away at the ring's edge.
//  - Wind is done in the vertex shader (uniform time); trees sway with height, leaves flutter, grass bends at the tip.
const FLORA=(()=>{
 const WU={uTime:{value:0},uWind:{value:new THREE.Vector2(.85,.53)},uC:{value:new THREE.Vector3(0,0,0)},uR:{value:58},uTC:{value:new THREE.Vector3(1e6,0,1e6)},uTR:{value:0}};
 // kind 0: trees and bushes (sway by height); kind 1: grass (bend at the tip, fade out at the ring's edge)
 // the wind (and, for the simple far trees, hiding those inside the near ring where the full models stand)
 function vpatch(s,kind,amp,hide){Object.assign(s.uniforms,WU);
   s.vertexShader='uniform float uTime;uniform vec2 uWind;uniform vec3 uC;uniform float uR;uniform vec3 uTC;uniform float uTR;\n'+s.vertexShader.replace('#include <begin_vertex>',`#include <begin_vertex>
   #ifdef USE_INSTANCING
    vec3 ip=instanceMatrix[3].xyz;mat3 im=mat3(instanceMatrix);
   #else
    vec3 ip=vec3(0.);mat3 im=mat3(1.);
   #endif
   vec3 w3=vec3(uWind.x,0.,uWind.y),wl=normalize(vec3(dot(im[0],w3),dot(im[1],w3),dot(im[2],w3)));
   float ph=uTime*1.3+ip.x*.045+ip.z*.06,gust=.55+.45*sin(uTime*.37+ip.x*.01)*sin(uTime*.23+ip.z*.013);
   float sw=(sin(ph)*.6+sin(ph*2.7+1.3)*.25+.4)*gust,h=max(transformed.y,0.);
   transformed+=wl*sw*${amp}*h*h;
   ${kind?`float fd=1.-smoothstep(uR*.72,uR,distance(ip.xz,uC.xz));transformed*=fd;`
   :`float fl=step(1.6,h)*.035;transformed+=vec3(sin(uTime*5.3+position.x*2.1+ip.z),sin(uTime*4.1+position.z*2.3+ip.x)*.6,cos(uTime*4.7+position.y*1.9))*fl;`}
   ${hide?'if(distance(ip.xz,uTC.xz)<uTR)transformed=vec3(0.);':''}`)}
 const depthMat=(amp,hide,map,at)=>{const m=new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking,map:map||null,alphaTest:at||0});m.onBeforeCompile=s=>vpatch(s,0,amp,hide);return m};
 function windMat(kind,amp,flat,hide){const m=new THREE.MeshStandardMaterial({vertexColors:true,flatShading:flat,roughness:.95,metalness:0,side:kind?THREE.DoubleSide:THREE.FrontSide});
  if(flat)m.extensions={derivatives:true};
  m.onBeforeCompile=s=>{Object.assign(s.uniforms,WU);
   // grass blades are lit like the ground under them from both sides, so the back face is not flipped into the dark
   if(kind)s.fragmentShader=s.fragmentShader.replace('#include <normal_fragment_begin>','vec3 normal=normalize(vNormal);vec3 geometryNormal=normal;');
   vpatch(s,kind,amp,hide)};
  return m}
 const MT=windMat(0,.0045,true,true),MB=windMat(0,.03,true,true),MH=windMat(0,.03,true,false),MG=windMat(1,.55,false);

 /* ---------------- building the models ---------------- */
 const hh=(x,y,z,s)=>{const h=Math.sin(x*127.1+y*311.7+z*74.7+s*19.31)*43758.5453;return h-Math.floor(h)};
 const M4=new THREE.Matrix4(),Q=new THREE.Quaternion(),E=new THREE.Euler(),V=new THREE.Vector3(),SC=new THREE.Vector3(),C=new THREE.Color(),C2=new THREE.Color();
 const lin=h=>new THREE.Color(h).convertSRGBToLinear();
 // one part: a geometry, bumped about (each corner moves the same way in every face it belongs to), placed and coloured
 // per face. col(y,face) gives the face colour for a face whose centre is at height y.
 function part(L,geo,o){const g=(geo.index?geo.toNonIndexed():geo.clone()),p=g.attributes.position,n=p.count,s=o.seed||0;
  if(o.jit)for(let i=0;i<n;i++){V.fromBufferAttribute(p,i);const l=V.length()||1,k=1+(hh(+V.x.toFixed(3),+V.y.toFixed(3),+V.z.toFixed(3),s)-.5)*o.jit;
   if(o.rad)p.setXYZ(i,V.x*k,V.y*(o.ky?1+(k-1)*o.ky:k),V.z*k);else p.setXYZ(i,V.x+(hh(V.x,V.y,V.z,s+1)-.5)*o.jit*.3,V.y,V.z+(hh(V.y,V.z,V.x,s+2)-.5)*o.jit*.3)}
  M4.compose(V.set(o.x||0,o.y||0,o.z||0),Q.setFromEuler(E.set(o.rx||0,o.ry||0,o.rz||0)),SC.set(o.sx||1,o.sy||1,o.sz||1));g.applyMatrix4(M4);
  const c=new Float32Array(n*3);for(let f=0;f<n;f+=3){const y=(p.getY(f)+p.getY(f+1)+p.getY(f+2))/3;o.col(y,f/3,C);for(let k=0;k<3;k++)C.toArray(c,(f+k)*3)}
  g.setAttribute('color',new THREE.BufferAttribute(c,3));for(const k of Object.keys(g.attributes))if(k!=='position'&&k!=='color')g.deleteAttribute(k);L.push(g)}
 function merge(L,up){let n=0;for(const g of L)n+=g.attributes.position.count;const P=new Float32Array(n*3),Cc=new Float32Array(n*3);let o=0;
  for(const g of L){P.set(g.attributes.position.array,o*3);Cc.set(g.attributes.color.array,o*3);o+=g.attributes.position.count}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.BufferAttribute(P,3));g.setAttribute('color',new THREE.BufferAttribute(Cc,3));
  if(up){const N=new Float32Array(n*3);for(let i=0;i<n;i++)N[i*3+1]=1;g.setAttribute('normal',new THREE.BufferAttribute(N,3))}else g.computeVertexNormals();
  g.computeBoundingSphere();return g}
 // a face colour: a base colour, darker low down, a little random per face
 const shade=(base,lo,hi,y0,y1,var_=.12,seed=0)=>(y,f,out)=>{const t=Math.max(0,Math.min(1,(y-y0)/(y1-y0)));out.copy(base).multiplyScalar((lo+(hi-lo)*t)*(1-var_/2+var_*hh(f,seed,y,3)))};
 const bark=(hex,seed)=>shade(lin(hex),.75,1.05,0,6,.18,seed);
 const ICO0=new THREE.IcosahedronGeometry(1,0),ICO1=new THREE.IcosahedronGeometry(1,1);

 const LEAVES={summer:[0x4f6a2c,0x5a7030,0x46602a],olive:[0x5e6a30,0x6a7236,0x55602c],dry:[0x7a7034,0x8a7a3a,0x6e6a30],autumn:[0x8a5e26,0x9a7030,0x7a6a2c]};
 function broadleaf(seed,pal){const L=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,7+L.length),th=r(2.3,3.1),lean=r(-.08,.08);
  part(L,new THREE.CylinderGeometry(.15,.3,th+.6,6,2),{y:(th+.6)/2-.1,rz:lean,jit:.25,seed,col:bark(0x4a3a2c,seed)});
  for(let k=0;k<2;k++){const a=k*3.1+r(0,1),l=r(1.1,1.7);part(L,new THREE.CylinderGeometry(.05,.11,l,4,1),{x:Math.cos(a)*l*.35,y:th*.82+l*.3,z:Math.sin(a)*l*.35,rx:Math.sin(a)*.8,rz:-Math.cos(a)*.8,seed:seed+k,col:bark(0x4a3a2c,seed+k)})}
  const cy=th+1.5,leaf=pal.map(lin),dark=lin(0x34421e);
  const lc=(sd)=>(y,f,out)=>{const t=Math.max(0,Math.min(1,(y-th+.3)/3.6));out.copy(leaf[(f+sd)%leaf.length]).lerp(dark,.45*(1-t)).multiplyScalar(.9+.2*hh(f,sd,y,5))};
  part(L,ICO1,{y:cy,sx:2.0,sy:1.65,sz:2.0,jit:.45,rad:1,ky:.6,seed,col:lc(seed)});
  const nc=4+Math.floor(r(0,3));for(let k=0;k<nc;k++){const a=k/nc*6.283+r(0,1),d=r(1.1,1.7),rr=r(.95,1.35);
   part(L,k===1?ICO1:ICO0,{x:Math.cos(a)*d,y:cy+r(-.7,.8),z:Math.sin(a)*d,sx:rr,sy:rr*.85,sz:rr,ry:r(0,6),jit:.5,rad:1,seed:seed+k*3,col:lc(seed+k)})}
  part(L,ICO0,{y:cy+1.5,sx:1.2,sy:1,sz:1.2,jit:.5,rad:1,seed:seed+40,col:lc(seed+40)});
  return merge(L)}
 function pine(seed){const L=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,11+L.length),H=r(7.2,8.6),nt=5;
  part(L,new THREE.CylinderGeometry(.09,.24,H*.85,6,1),{y:H*.42,jit:.2,seed,col:bark(0x4a3628,seed)});
  const nd=[lin(0x2c4630),lin(0x34502f),lin(0x3a5634)],dk=lin(0x1e3022);
  for(let k=0;k<nt;k++){const t=k/(nt-1),rad=2.1-t*1.45+r(-.1,.1),h=2.2-t*.6,y=1.5+k*(H-2.6)/nt;
   part(L,new THREE.ConeGeometry(1,1,7,1),{y:y+h/2,sx:rad,sy:h,sz:rad,ry:r(0,6),jit:.35,rad:1,ky:.2,seed:seed+k,
    col:(yy,f,out)=>{out.copy(nd[(f+k)%3]).lerp(dk,Math.max(0,Math.min(1,(y+h*.35-yy)/(h*.5)))*.6).multiplyScalar(.9+.2*hh(f,k,seed,1))}})}
  part(L,new THREE.ConeGeometry(.5,1.4,6,1),{y:H-.1,seed:seed+9,col:(y,f,out)=>out.copy(nd[f%3])});
  return merge(L)}
 function birch(seed){const L=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,13+L.length),th=r(4.2,5.2),W=lin(0xcfc8b6),D=lin(0x2e2a26);
  part(L,new THREE.CylinderGeometry(.1,.17,th+1.5,6,6),{y:(th+1.5)/2,rz:r(-.06,.06),jit:.15,seed,col:(y,f,out)=>out.copy(hh(Math.floor(y*3),f>>2,seed,2)<.2?D:W).multiplyScalar(.9+.15*hh(f,y,1,1))});
  const leaf=[lin(0x7a8a3a),lin(0x8a9440),lin(0x6a7c34)];
  for(let k=0;k<5;k++){const a=k*1.3+r(0,1),d=k?r(.6,1.1):0,rr=r(.8,1.15);
   part(L,ICO0,{x:Math.cos(a)*d,y:th+r(-.3,1.6),z:Math.sin(a)*d,sx:rr,sy:rr*1.2,sz:rr,ry:r(0,6),jit:.5,rad:1,seed:seed+k,col:(y,f,out)=>out.copy(leaf[(f+k)%3]).multiplyScalar(.85+.25*hh(f,k,y,4))})}
  return merge(L)}
 function dead(seed){const L=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,17+L.length),th=r(4,6),c=bark(0x4e4640,seed);
  part(L,new THREE.CylinderGeometry(.1,.3,th,6,2),{y:th/2,rz:r(-.1,.1),jit:.3,seed,col:c});
  for(let k=0;k<5;k++){const a=k*1.4+r(0,1),l=r(1,2.2),y=th*r(.45,.95);
   part(L,new THREE.CylinderGeometry(.03,.09,l,4,1),{x:Math.cos(a)*l*.4,y:y+l*.35,z:Math.sin(a)*l*.4,rx:Math.sin(a)*r(.6,1.1),rz:-Math.cos(a)*r(.6,1.1),seed:seed+k,col:c})}
  return merge(L)}
 function shrub(seed,pal,flat){const L=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,19+L.length),leaf=pal.map(lin),dk=lin(0x2e3a1c);
  const n=3+Math.floor(r(0,2));for(let k=0;k<n;k++){const a=k/n*6.283,d=k?r(.35,.6):0,rr=k?r(.5,.75):.85;
   part(L,ICO0,{x:Math.cos(a)*d,y:rr*.55,z:Math.sin(a)*d,sx:rr,sy:rr*(flat?.6:.8),sz:rr,ry:r(0,6),jit:.5,rad:1,seed:seed+k,
    col:(y,f,out)=>out.copy(leaf[(f+k)%leaf.length]).lerp(dk,Math.max(0,.5-y)).multiplyScalar(.88+.24*hh(f,k,seed,6))})}
  return merge(L)}
 // grass: a tuft of bent blades; wheat: a clump of stalks with ears; reeds: tall blades with a cattail
 function tuft(seed,o){const P=[],Cc=[],r=(a,b)=>a+(b-a)*hh(seed,a,b,P.length),n=o.n;
  for(let k=0;k<n;k++){const a=k/n*6.283+r(0,1),d=r(0,o.spread),bx=Math.cos(a)*d,bz=Math.sin(a)*d,h=o.h*r(.7,1.15),wd=o.w*r(.8,1.2),lean=r(.1,o.lean),la=a+r(-.6,.6);
   const tx=bx+Math.cos(la)*lean*h,tz=bz+Math.sin(la)*lean*h,mx=bx+Math.cos(la)*lean*h*.35,mz=bz+Math.sin(la)*lean*h*.35,px=-Math.sin(a)*wd,pz=Math.cos(a)*wd;
   const lo=o.c0,hi=o.c1,mid=lo.clone().lerp(hi,.5);
   const pts=[[bx-px,0,bz-pz,lo],[bx+px,0,bz+pz,lo],[mx-px*.6,h*.5,mz-pz*.6,mid],[mx+px*.6,h*.5,mz+pz*.6,mid],[tx,h,tz,hi]];
   for(const[i,j,k2]of[[0,1,2],[1,3,2],[2,3,4]])for(const q of[i,j,k2]){const v=pts[q];P.push(v[0],v[1],v[2]);Cc.push(v[3].r,v[3].g,v[3].b)}
   if(o.ear){const ex=tx,ez=tz,ey=h,e=o.ear;for(const[dx,dy,dz]of[[px*1.4,0,pz*1.4],[0,0,0]]){}
    const q=[[ex-px*1.6,ey,ez-pz*1.6],[ex+px*1.6,ey,ez+pz*1.6],[ex,ey+e,ez],[ex,ey-e*.15,ez]];
    for(const[i,j,k2]of[[0,1,2],[1,0,3]])for(const qq of[i,j,k2]){P.push(...q[qq]);Cc.push(o.ce.r,o.ce.g,o.ce.b)}}}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('color',new THREE.Float32BufferAttribute(Cc,3));
  const N=new Float32Array(P.length);for(let i=1;i<N.length;i+=3)N[i]=1;g.setAttribute('normal',new THREE.BufferAttribute(N,3));g.computeBoundingSphere();return g}

 const SP={},sp=(name,mat,gens,shadow=true)=>SP[name]={mat,geos:gens,list:gens.map(()=>[]),shadow};
 sp('oak',MT,[0,1,2,3,4,5].map(i=>broadleaf(101+i*17,[LEAVES.summer,LEAVES.summer,LEAVES.olive,LEAVES.olive,LEAVES.dry,LEAVES.autumn][i])));
 sp('pine',MT,[0,1,2,3].map(i=>pine(301+i*23)));
 sp('birch',MT,[0,1].map(i=>birch(501+i*29)));
 sp('dead',MT,[0,1].map(i=>dead(701+i*31)));
 sp('bush',MB,[0,1,2].map(i=>shrub(901+i*13,[LEAVES.summer,LEAVES.olive,LEAVES.dry][i])),false);
 sp('hedge',MH,[0,1].map(i=>shrub(951+i*7,LEAVES.summer,true)),false);
 const G0=lin(0x5a6a30),G1=lin(0xa0a058),W0=lin(0x6a5a2a),W1=lin(0xc0a454),WE=lin(0xb89a4a);
 sp('tall',MG,[0,1].map(i=>tuft(1101+i,{n:9,h:1.05,w:.05,spread:.35,lean:.35,c0:G0,c1:lin(0x9a9050),ear:.14,ce:lin(0x8a7a44)})),false);
 sp('reed',MG,[0,1].map(i=>tuft(1201+i,{n:8,h:1.7,w:.04,spread:.3,lean:.15,c0:lin(0x3a4a24),c1:lin(0x6a7a3a),ear:.32,ce:lin(0x4a3424)})),false);
 const GRASS=[0,1,2].map(i=>tuft(1301+i,{n:7,h:.5,w:.06,spread:.3,lean:.5,c0:G0,c1:G1})),WHEAT=tuft(1401,{n:9,h:1.0,w:.035,spread:.32,lean:.12,c0:W0,c1:W1,ear:.16,ce:WE}),
  LEAFY=tuft(1501,{n:6,h:.4,w:.12,spread:.2,lean:.7,c0:lin(0x2e4420),c1:lin(0x5a7a30)}),STUB=tuft(1601,{n:6,h:.22,w:.04,spread:.3,lean:.3,c0:lin(0x6a5a34),c1:lin(0xa8945a)});

 /* ---------------- planting ---------------- */
 const add=(name,v,x,y,z,s,ry,tilt,col)=>SP[name].list[v].push([x,y,z,s,ry,tilt,col]);
 const pv=n=>Math.floor(Math.random()*SP[n].geos.length);
 // every tree and bush, for the near ring: [x, y, z, scale, ry, model name]
 const ALL=[],QM={oak:['CommonTree_1','CommonTree_2','CommonTree_3','CommonTree_4','CommonTree_5'],birch:['CommonTree_3','CommonTree_5'],
  pine:['Pine_1','Pine_2','Pine_3','Pine_4','Pine_5'],dead:['DeadTree_1','DeadTree_2','DeadTree_3','DeadTree_4','DeadTree_5'],bush:['Bush_Common','Bush_Common','Bush_Common','Bush_Common_Flowers']},
  QS={oak:1,birch:.85,pine:1.05,dead:.6,bush:1};
 function tree(X,Z,sc,o={}){const g=groundY(X,Z),inside=Math.abs(X)<HALF-1&&Math.abs(Z)<HALF-1,q=Math.random();
  let n;if(o.street||o.park)n=q<.08?'birch':'oak';else if(o.yard)n=q<.12?'pine':q<.22?'birch':'oak';
  else n=q<(o.pine??.25)?'pine':q<(o.pine??.25)+.08?'birch':q<(o.pine??.25)+.14?'dead':'oak';
  let v=pv(n);if(n==='oak'&&(o.street||o.yard||o.park)&&v>=4)v=Math.floor(Math.random()*4);
  const s=sc*(n==='pine'?1.05:1)*R(.9,1.1),ry=R(0,6.28);add(n,v,X,g-.15,Z,s,ry,R(-.04,.04),R(.88,1.08));ALL.push([X,g-.1,Z,s*QS[n],ry,pick(QM[n])]);
  if(inside)addCol({x:X,z:Z,hw:.25,hd:.25})}
 function bush(X,Z,r,o={}){const g=groundY(X,Z)-.05,ry=R(0,6.28);add(o.hedge?'hedge':'bush',pv(o.hedge?'hedge':'bush'),X,g,Z,r*1.15,ry,0,R(.85,1.1));if(!o.hedge)ALL.push([X,g,Z,r*1.1,ry,pick(QM.bush)])}
 function grass(X,Z,n,o={}){if(o.reed)add('reed',pv('reed'),X,(o.y??groundY(X,Z))-.05,Z,R(.8,1.2),R(0,6.28),R(-.1,.1),R(.85,1.1));
  else if(o.tall)for(let i=0;i<3;i++){const x=X+R(-1.2,1.2),z=Z+R(-1.2,1.2);add('tall',pv('tall'),x,groundY(x,z)-.03,z,R(.7,1.15),R(0,6.28),R(-.1,.1),R(.85,1.1))}}
 const MESH=[];
 function finish(){const D=new THREE.Object3D();
  for(const k in SP){const s=SP[k];s.geos.forEach((geo,v)=>{const L=s.list[v];if(!L.length)return;const m=new THREE.InstancedMesh(geo,s.mat,L.length);
   L.forEach((t,i)=>{D.position.set(t[0],t[1],t[2]);D.rotation.set(t[5],t[4],t[5]*.7);D.scale.setScalar(t[3]);D.updateMatrix();m.setMatrixAt(i,D.matrix);m.setColorAt(i,C.setRGB(t[6],t[6]*R(.97,1.03),t[6]*R(.93,1)))});
   m.castShadow=s.shadow;m.receiveShadow=true;m.frustumCulled=false;m.matrixAutoUpdate=false;scene.add(m);MESH.push(m)})}
  for(const k of['oak','pine','birch','dead','bush'])for(const m of MESH)if(m.material===SP[k].mat&&!m.customDepthMaterial)m.customDepthMaterial=depthMat(k==='bush'?.03:.0045,true);
  ring.init();near.load()}

 /* ---------------- the grass ring around the player ---------------- */
 const CS=12,RC=5;
 const ring={cells:new Map(),ci:1e9,cj:1e9,meshes:[],
  init(){const lowq=SET.q==='low';this.dens=lowq?.5:1;
   this.mk=[...GRASS.map(g=>({g,cap:lowq?2500:4500})),{g:WHEAT,cap:lowq?4000:8000},{g:LEAFY,cap:2500},{g:STUB,cap:2500}].map(o=>{const m=new THREE.InstancedMesh(o.g,MG,o.cap);
    m.setColorAt(0,C.setRGB(1,1,1));m.instanceColor.setUsage(THREE.DynamicDrawUsage);m.count=0;m.receiveShadow=true;m.frustumCulled=false;m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);scene.add(m);return m})},
  // what grows in one 12 m cell: [type, x, y, z, scale, ry, r,g,b]
  cell(i,j){const k=i+','+j;let c=this.cells.get(k);if(c)return c;c=[];const x0=i*CS,z0=j*CS;
   const F=(x,z)=>{const f=TER.inField(x,z);return f&&f.crop};
   for(let t=0;t<CS*CS*.42*this.dens;t++){const x=x0+Math.random()*CS,z=z0+Math.random()*CS;if(Math.abs(x)>HALF+40||Math.abs(z)>HALF+40)continue;
    const fc=TER.inField(x,z);
    if(fc){const cr=fc.crop;if(cr===1)continue;if(cr===0){for(let u=0;u<2;u++){const xx=x+R(-.5,.5),zz=z+R(-.5,.5);c.push([3,xx,groundY(xx,zz)-.04,zz,R(.85,1.15),R(0,6.28),1,1,1])}continue}
     if(cr===2){if(Math.random()<.6)c.push([4,x,groundY(x,z)-.02,z,R(.8,1.2),R(0,6.28),1,1,1]);continue}
     if(Math.random()<.6)c.push([5,x,groundY(x,z)-.02,z,R(.8,1.3),R(0,6.28),1,1,1]);continue}
    if(TER.roadW(x,z)>.35||TER.wet(x,z)||houseAt(x,z))continue;
    const fo=TER.forest(x,z),pad=TER.onPad(x,z),p=TER.fbm(x/18+3,z/18-5,2);
    if(Math.random()<(pad?.75:fo*.55)+(p<.42?.35:0))continue;
    const dry=Math.max(0,Math.min(1,(p-.45)*2.2+R(-.15,.15))),g=.85+Math.random()*.25;
    c.push([Math.floor(Math.random()*3),x,groundY(x,z)-.04,z,R(.75,1.3)*(TER.onPlot(x,z,4)?.7:1),R(0,6.28),g*(1+dry*.35),g*(1+dry*.12),g*(1-dry*.15)])}
   this.cells.set(k,c);return c},
  fill(cx,cz){const D=new THREE.Object3D(),n=this.mk.map(()=>0);
   for(let i=-RC;i<=RC;i++)for(let j=-RC;j<=RC;j++){const ii=this.ci+i,jj=this.cj+j;if((i*i+j*j)>(RC+.5)*(RC+.5))continue;
    for(const t of this.cell(ii,jj)){const m=this.mk[t[0]],far=Math.hypot(t[1]-cx,t[3]-cz)>32;if(far&&((t[1]*7.31+t[3]*3.17)%1+1)%1<.45)continue;if(n[t[0]]>=m.instanceMatrix.count)continue;
     D.position.set(t[1],t[2],t[3]);D.rotation.set(0,t[5],0);D.scale.setScalar(t[4]);D.updateMatrix();m.setMatrixAt(n[t[0]],D.matrix);m.setColorAt(n[t[0]],C.setRGB(t[6],t[7],t[8]));n[t[0]]++}}
   this.mk.forEach((m,k)=>{m.count=n[k];m.instanceMatrix.needsUpdate=true;if(m.instanceColor)m.instanceColor.needsUpdate=true})},
  frame(){if(!this.mk)return;const rts=S.mode==='rts'&&cam.position.y>70;for(const m of this.mk)m.visible=!rts;if(rts)return;
   const cx=P.x,cz=P.z;WU.uC.value.set(cx,0,cz);WU.uR.value=RC*CS;const i=Math.floor(cx/CS),j=Math.floor(cz/CS);
   if(i!==this.ci||j!==this.cj){this.ci=i;this.cj=j;this.fill(cx,cz)}}};

 /* ---------------- near: the full Quaternius models close to the player ---------------- */
 // stylized-nature trees and bushes stand within R of the player (in RTS, of the point the camera looks at, until the
 // camera climbs high); beyond that, and when the models cannot load (a plain file:// page), the simple trees stay.
 const near={R:48,M:{},ready:0,want:0,c:null,R0:-1,
  load(){if(location.protocol==='file:'||!THREE.GLTFLoader)return;this.R=SET.q==='low'?30:48;const L=new THREE.GLTFLoader(),names=[...new Set(ALL.map(a=>a[5]))],tint=new THREE.Color(.86,.9,.82),bark=new THREE.Color(.62,.6,.6);
   this.want=names.length;const cap={};for(const a of ALL)cap[a[5]]=(cap[a[5]]||0)+1;
   for(const n of names)L.load('assets/quaternius/stylized-nature/glTF/'+n+'.gltf',g=>{const parts=[];g.scene.updateMatrixWorld(true);
     g.scene.traverse(o=>{if(!o.isMesh)return;const geo=o.geometry.clone().applyMatrix4(o.matrixWorld),mat=o.material;mat.color.multiply(/bark/i.test(mat.name)?bark:tint);
      mat.onBeforeCompile=s=>vpatch(s,0,n.startsWith('Bush')?.03:.0045,false);
      const m=new THREE.InstancedMesh(geo,mat,Math.min(cap[n],400));m.count=0;m.castShadow=true;m.receiveShadow=true;m.frustumCulled=false;
      m.customDepthMaterial=depthMat(.0045,false,mat.map,mat.alphaTest||.5);m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);scene.add(m);parts.push(m)});
     this.M[n]=parts;if(++this.ready===this.want)this.c=null},undefined,()=>{this.want=-1})},
  fill(cx,cz,R){const D=new THREE.Object3D(),n={};for(const k in this.M)n[k]=0;
   if(R>0)for(const a of ALL){if(Math.abs(a[0]-cx)>R||Math.abs(a[2]-cz)>R||Math.hypot(a[0]-cx,a[2]-cz)>R)continue;const parts=this.M[a[5]];if(!parts||n[a[5]]>=parts[0].instanceMatrix.count)continue;
    D.position.set(a[0],a[1],a[2]);D.rotation.set(0,a[4],0);D.scale.setScalar(a[3]);D.updateMatrix();for(const m of parts)m.setMatrixAt(n[a[5]],D.matrix);n[a[5]]++}
   for(const k in this.M)for(const m of this.M[k]){m.count=n[k];m.instanceMatrix.needsUpdate=true}
   WU.uTC.value.set(cx,0,cz);WU.uTR.value=R},
  frame(){if(this.ready<this.want||this.want<=0)return;let cx=P.x,cz=P.z,R=this.R;
   if(S.mode==='rts'){if(cam.position.y>110)R=0;else{const d=new THREE.Vector3();cam.getWorldDirection(d);const t=d.y<-.05?-(cam.position.y-groundY(cam.position.x,cam.position.z))/d.y:0;cx=cam.position.x+d.x*t;cz=cam.position.z+d.z*t}}
   if(R!==this.R0||(R>0&&(!this.c||Math.hypot(cx-this.c[0],cz-this.c[1])>6))){this.c=[cx,cz];this.R0=R;this.fill(cx,cz,R)}}};
 function frame(dt){WU.uTime.value+=dt;ring.frame();near.frame()}
 return{tree,bush,grass,finish,frame,SP,ring,near,WU}})();
