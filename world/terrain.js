'use strict';
/* ================= terrain: the natural map ================= */
// A smaller DayZ-style test map: rolling hills, a lake, farm fields, forests, one small town and roads that follow the land.
// Two stages. At load, TER knows the bare shape of the land (TER.raw0) so layout.js can plan the town and pick flat
// spots. Then layout.js calls TER.build(plan): the land is cut and filled around the roads and buildings, and the
// land mesh, road surfaces and lake are made.
// Contract for other threads:
//  - groundY(x,z) is the height of the land at a point. Stand anything outdoors on it.
//  - TER.wet(x,z) says whether a point is under the lake (people cannot walk there).
//  - Buildings stand on ground flattened to y=0; so do your start camp (0,0) and the faction camps.
const TER=(()=>{
 const EXT=HALF+150,RS=2,N=Math.round(EXT*2/RS)+1;
 // seeded value noise, so the land is the same on every load
 const hs=(i,j)=>{let h=(Math.imul(i,374761393)+Math.imul(j,668265263)+1013904223)|0;h=Math.imul(h^(h>>>13),1274126177);return((h^(h>>>16))>>>0)/4294967296};
 const vn=(x,z)=>{const i=Math.floor(x),j=Math.floor(z);let fx=x-i,fz=z-j;fx=fx*fx*(3-2*fx);fz=fz*fz*(3-2*fz);const a=hs(i,j),b=hs(i+1,j),c=hs(i,j+1),d=hs(i+1,j+1);return a+(b-a)*fx+(c-a)*fz+(a-b-c+d)*fx*fz};
 const fbm=(x,z,o=4)=>{let s=0,a=.5,f=1,t=0;for(let k=0;k<o;k++){s+=vn(x*f+k*17.3,z*f-k*9.1)*a;t+=a;a*=.5;f*=2.03}return s/t};
 const sst=(a,b,v)=>{const t=Math.min(1,Math.max(0,(v-a)/(b-a)));return t*t*(3-2*t)};

 const lake={x:-105,z:100,rx:56,rz:40,lvl:-.7};
 const town={x:88,z:0,r:122};      // inside this the land only rolls gently
 // farm fields: crop is 0 wheat, 1 ploughed, 2 green, 3 hay stubble
 const fields=[{x0:-62,z0:-125,x1:-14,z1:-64,crop:0},{x0:150,z0:50,x1:205,z1:104,crop:1},{x0:-38,z0:62,x1:2,z1:116,crop:2},
  {x0:152,z0:-112,x1:200,z1:-62,crop:3},{x0:-205,z0:-8,x1:-152,z1:44,crop:0},{x0:-30,z0:-205,x1:30,z1:-160,crop:1}];
 const lakeQ=(x,z)=>Math.hypot((x-lake.x)/lake.rx,(z-lake.z)/lake.rz)+(vn(x*.045+3,z*.045)-.5)*.32;
 // the bare land: hills, a rim past the map edge, the lake bowl
 function raw0(x,z){const e=Math.max(Math.abs(x),Math.abs(z)),amp=5.5+11*sst(70,225,e);
  let h=(fbm(x/95+11,z/95-4)-.38)*amp*2.2+(fbm(x/28,z/28)-.5)*2.2;
  if(h<0)h=-.3*(1-Math.exp(h));                                   // valleys bottom out above the lake's level
  h+=sst(195,300,e)*26*(.6+.8*fbm(x/40,z/40,2));
  const q=lakeQ(x,z),T=q<1?lake.lvl+.45-3.4*(1-q):lake.lvl+.45+(q-1)*2;h+=(T-h)*(1-sst(1,1.9,q));
  return h}
 const inField=(x,z,m=0)=>fields.find(f=>x>f.x0-m&&x<f.x1+m&&z>f.z0-m&&z<f.z1+m)||null;
 const T={raw0,lakeQ,lake,town,fields,inField,fbm,vn,sst,build};

 function build(plan){
  const H=new Float32Array(N*N),RW=new Float32Array(N*N),RH=new Float32Array(N*N),idx=(i,j)=>i*N+j,X=i=>-EXT+i*RS;
  const roads=plan.roads,flats=plan.flats,pads=plan.pads;
  for(let i=0;i<N;i++)for(let j=0;j<N;j++){const x=X(i),z=X(j);let h=raw0(x,z);
   // the town's land rolls gently; camps are flat
   h*=1-.85*(1-sst(town.r*.7,town.r*1.25,Math.hypot(x-town.x,z-town.z)));
   let w=0;for(const p of pads)w=Math.max(w,1-sst(0,28,Math.hypot(x-p.x,z-p.z)-p.r));H[idx(i,j)]=h*(1-w)}
  function sample(x,z){const fx=Math.min(N-1.001,Math.max(0,(x+EXT)/RS)),fz=Math.min(N-1.001,Math.max(0,(z+EXT)/RS)),i=Math.floor(fx),j=Math.floor(fz),u=fx-i,v=fz-j,k=idx(i,j);
   return H[k]*(1-u)*(1-v)+H[k+N]*u*(1-v)+H[k+1]*(1-u)*v+H[k+N+1]*u*v}
  const each=(x0,z0,x1,z1,fn)=>{for(let i=Math.max(0,Math.floor((x0+EXT)/RS));i<=Math.min(N-1,Math.ceil((x1+EXT)/RS));i++)for(let j=Math.max(0,Math.floor((z0+EXT)/RS));j<=Math.min(N-1,Math.ceil((z1+EXT)/RS));j++)fn(idx(i,j),X(i),X(j))};
  // fields are worked level-ish
  for(const f of fields){let s=0,n=0;for(let x=f.x0;x<=f.x1;x+=RS)for(let z=f.z0;z<=f.z1;z+=RS){s+=sample(x,z);n++}f.y=s/n;
   each(f.x0-20,f.z0-20,f.x1+20,f.z1+20,(k,x,z)=>{const d=Math.max(f.x0-x,x-f.x1,f.z0-z,z-f.z1,0);H[k]+=(f.y-H[k])*(1-sst(0,18,d))*.75})}
  // building plots: dead level at y=0 under and just around every building (done before the roads, and again after)
  const FW=new Float32Array(N*N);
  for(const f of flats)each(f.x0-10,f.z0-10,f.x1+10,f.z1+10,(k,x,z)=>{const d=Math.max(f.x0-x,x-f.x1,f.z0-z,z-f.z1,0);FW[k]=Math.max(FW[k],1-sst(1.6,9,d))});
  for(let k=0;k<N*N;k++)if(FW[k]>0)H[k]*=1-FW[k];
  // roads: a smoothed height along each one, then the land is cut and filled to meet it
  for(const r of roads){let hh=r.pts.map(p=>sample(p[0],p[1]));
   for(let pass=0;pass<5;pass++)hh=hh.map((v,i)=>{let s=0;for(let k=-6;k<=6;k++)s+=hh[Math.min(hh.length-1,Math.max(0,i+k))];return s/13});
   const half=r.edge,m=half+8;
   for(let s=0;s<r.pts.length-1;s++){const[ax,az]=r.pts[s],[bx,bz]=r.pts[s+1],dx=bx-ax,dz=bz-az,L2=dx*dx+dz*dz||1;
    each(Math.min(ax,bx)-m,Math.min(az,bz)-m,Math.max(ax,bx)+m,Math.max(az,bz)+m,(k,x,z)=>{const t=Math.min(1,Math.max(0,((x-ax)*dx+(z-az)*dz)/L2)),d=Math.hypot(x-ax-dx*t,z-az-dz*t),w=1-sst(half+.4,half+7,d);
     if(w>RW[k]){RW[k]=w;RH[k]=hh[s]+(hh[s+1]-hh[s])*t}})}}
  for(let k=0;k<N*N;k++)if(RW[k]>0)H[k]+=(RH[k]-H[k])*RW[k];
  for(let k=0;k<N*N;k++)if(FW[k]>.98)H[k]=0;

  const roadW=(x,z)=>{const i=Math.round((x+EXT)/RS),j=Math.round((z+EXT)/RS);return i<0||j<0||i>=N||j>=N?0:RW[idx(i,j)]};
  const inTown=(x,z,m=0)=>Math.hypot(x-town.x,z-town.z)<town.r*.8+m;
  const onPad=(x,z,m=0)=>pads.some(p=>Math.hypot(x-p.x,z-p.z)<p.r+m);
  const onPlot=(x,z,m=0)=>flats.some(f=>x>f.x0-m&&x<f.x1+m&&z>f.z0-m&&z<f.z1+m);
  const wet=(x,z)=>lakeQ(x,z)<1.3&&sample(x,z)<lake.lvl-.3;
  const slope=(x,z)=>Math.hypot(sample(x+1,z)-sample(x-1,z),sample(x,z+1)-sample(x,z-1))/2;
  // how wooded a spot is, 0..1: woods on the hills and round the edges, few in town, none in fields, water or on roads
  const forest=(x,z)=>{if(inField(x,z,4)||roadW(x,z)>.02||lakeQ(x,z)<1.12||onPad(x,z,8)||onPlot(x,z,6))return 0;
   const e=Math.max(Math.abs(x),Math.abs(z)),tw=sst(town.r*.75,town.r*1.15,Math.hypot(x-town.x,z-town.z));
   return sst(.5,.64,fbm(x/70+40,z/70-13,3)+sst(80,220,e)*.12+sst(2,9,sample(x,z))*.08-(1-tw)*.25)};
  const rough=(x,z,r)=>{let lo=1e9,hi=-1e9;for(const[a,b]of[[0,0],[r,0],[-r,0],[0,r],[0,-r],[r*.7,r*.7],[-r*.7,r*.7],[r*.7,-r*.7],[-r*.7,-r*.7]]){const h=sample(x+a,z+b);lo=Math.min(lo,h);hi=Math.max(hi,h)}return hi-lo};
  Object.assign(T,{h:sample,wet,slope,rough,forest,inTown,onPad,onPlot,roadW,pads,roads});

  // ---- the land mesh: chunks of 2 m cells, painted per vertex (material 25 ground, 26 crop rows)
  const C=new THREE.Color(),CA=new THREE.Color(),hx=h=>CA.setHex(h).convertSRGBToLinear().clone();
  const GL=hx(0x56682e),GD=hx(0x86803e),GF=hx(0x44442a),RK=hx(0x7a7262),MU=hx(0x6e5e44),BED=hx(0x3a3424),LAWN=hx(0x5a7030),SH=hx(0x7c6c4c),DIRT=hx(0x6e5a40);
  const CROP=[[hx(0xb49c48),hx(0xa48a3e)],[hx(0x6a4a2e),hx(0x5a3e26)],[hx(0x5e7230),hx(0x4e6228)],[hx(0xa89858),hx(0x98884c)]];
  function paint(x,z,h){const f=inField(x,z);if(f){const c=CROP[f.crop];C.copy(c[0]).lerp(c[1],vn(x*.05,z*.05));return 26}
   const g=fbm(x/60+7,z/60+2,3);C.copy(GL).lerp(GD,sst(.35,.72,g));
   if(onPlot(x,z,8))C.lerp(LAWN,.55*(.6+.4*vn(x*.08,z*.08)));
   const fo=forest(x,z);if(fo>0)C.lerp(GF,fo*.75);
   const s=slope(x,z);if(s>.45)C.lerp(RK,sst(.45,.9,s));
   const rw=roadW(x,z);if(rw>.3)C.lerp(SH,sst(.3,.85,rw)*.55);
   if(vn(x*.11+5,z*.11)>.78&&!onPlot(x,z,2))C.lerp(DIRT,.35);
   if(h<lake.lvl+.9)C.lerp(MU,sst(lake.lvl+.9,lake.lvl+.2,h));if(h<lake.lvl-.2)C.lerp(BED,sst(lake.lvl-.2,lake.lvl-1.4,h));
   return 25}
  const VMAT=voxMat(),CH=48,meshes=[];TER.mat=VMAT;   // hook: bases/trench.js cuts dug trenches out of the land
  for(let ci=0;ci<N-1;ci+=CH)for(let cj=0;cj<N-1;cj+=CH){const ni=Math.min(CH,N-1-ci)+1,nj=Math.min(CH,N-1-cj)+1,n=ni*nj;
   const pos=new Float32Array(n*3),nor=new Float32Array(n*3),col=new Float32Array(n*3),vox=new Float32Array(n*3),cut=new Float32Array(n).fill(-1),mt=new Float32Array(n);
   for(let a=0;a<ni;a++)for(let b=0;b<nj;b++){const i=ci+a,j=cj+b,o=a*nj+b,x=X(i),z=X(j),h=H[idx(i,j)];
    pos[o*3]=x;pos[o*3+1]=h;pos[o*3+2]=z;vox[o*3]=x*4;vox[o*3+1]=h*4;vox[o*3+2]=z*4;
    const hl=H[idx(Math.max(0,i-1),j)],hr=H[idx(Math.min(N-1,i+1),j)],hd=H[idx(i,Math.max(0,j-1))],hu=H[idx(i,Math.min(N-1,j+1))];
    const nx=hl-hr,nz=hd-hu,ny=2*RS,l=Math.hypot(nx,ny,nz);nor[o*3]=nx/l;nor[o*3+1]=ny/l;nor[o*3+2]=nz/l;
    mt[o]=paint(x,z,h);col[o*3]=C.r;col[o*3+1]=C.g;col[o*3+2]=C.b}
   const ix=[];for(let a=0;a<ni-1;a++)for(let b=0;b<nj-1;b++){const p=a*nj+b,q=p+nj;ix.push(p,p+1,q,q,p+1,q+1)}
   const g=new THREE.BufferGeometry();g.setIndex(ix);g.setAttribute('position',new THREE.BufferAttribute(pos,3));g.setAttribute('normal',new THREE.BufferAttribute(nor,3));
   g.setAttribute('color',new THREE.BufferAttribute(col,3));g.setAttribute('aVox',new THREE.BufferAttribute(vox,3));g.setAttribute('aCut',new THREE.BufferAttribute(cut,1));g.setAttribute('aMat',new THREE.BufferAttribute(mt,1));
   g.computeBoundingSphere();const m=new THREE.Mesh(g,VMAT);m.receiveShadow=true;m.matrixAutoUpdate=false;scene.add(m);meshes.push(m)}

  // ---- road surfaces: ribbons draped on the land. aVox carries (distance along, half width, distance across) so the
  // shader paints lines, ruts and paving joints that follow the road. Sidewalks are raised behind a curb.
  // Material ids: 27 main street, 30 highway, 31 side street, 28 dirt track, 32 gravel, 29 sidewalk.
  const RMAT=voxMat();RMAT.polygonOffset=true;RMAT.polygonOffsetFactor=-2;RMAT.polygonOffsetUnits=-4;
  const MIDS={main:27,highway:30,street:31,dirt:28,gravel:32},LIFT={main:.075,highway:.07,street:.06,gravel:.05,dirt:.045};
  const BP=[],BN=[],BC=[],BV=[],BM=[],BI=[];
  const quad=(a,b,c,d)=>{const o=BP.length/3;for(const p of[a,b,c,d]){BP.push(p.x,p.y,p.z);BN.push(p.nx,p.ny,p.nz);BC.push(p.r,p.g,p.b);BV.push(p.vx,p.vy,p.vz);BM.push(p.m)}// wind each quad so it faces along its own normal (ribbons run every way, so the order flips with direction and side)
   const ux=c.x-a.x,uy=c.y-a.y,uz=c.z-a.z,vx=b.x-a.x,vy=b.y-a.y,vz=b.z-a.z,f=(uy*vz-uz*vy)*a.nx+(uz*vx-ux*vz)*a.ny+(ux*vy-uy*vx)*a.nz;
   if(f>0)BI.push(o,o+2,o+1,o+1,o+2,o+3);else BI.push(o,o+1,o+2,o+1,o+3,o+2)};
  // where another street crosses, a sidewalk stops
  const crossing=(x,z,self)=>roads.some(r=>r!==self&&r.k!=='dirt'&&plan.near(r,x,z)<r.w/2+1.2);
  roads.forEach((r,ri)=>{const pts=r.pts,half=r.w/2,mid=MIDS[r.k],c0=hx(r.k==='dirt'?0x77624a:r.k==='gravel'?0x7a7468:0x4a4844),XS=[-1,-.6,-.2,.2,.6,1],lift=LIFT[r.k]+ri*.002;
   const tan=s=>{const a=pts[Math.max(0,s-1)],b=pts[Math.min(pts.length-1,s+1)];let tx=b[0]-a[0],tz=b[1]-a[1];const l=Math.hypot(tx,tz)||1;return[tx/l,tz/l]};
   const row=[];for(let s=0;s<pts.length;s++){const[tx,tz]=tan(s);row.push(XS.map(u=>{const x=pts[s][0]-tz*u*half,z=pts[s][1]+tx*u*half,y=sample(x,z)+lift;
     return{x,y,z,nx:0,ny:1,nz:0,r:c0.r,g:c0.g,b:c0.b,vx:r.S[s],vy:half,vz:u*half,m:mid}}))}
   for(let s=1;s<pts.length;s++)for(let k=0;k<XS.length-1;k++)quad(row[s-1][k],row[s-1][k+1],row[s][k],row[s][k+1]);
   if(r.walk){const cw=hx(0x9a968c),ck=hx(0xa8a49a);for(const sd of[-1,1]){const o0=half+r.walk.gap,o1=o0+r.walk.w;let prev=null;
     for(let s=0;s<pts.length;s++){const[tx,tz]=tan(s),mk=o=>[pts[s][0]-tz*sd*o,pts[s][1]+tx*sd*o],[ax,az]=mk(o0),[bx,bz]=mk(o1),[mx,mz]=mk((o0+o1)/2);
      if(crossing(mx,mz,r)||crossing(ax,az,r)||crossing(bx,bz,r)){prev=null;continue}
      const g0=sample(ax,az),g1=sample(bx,bz),nx=tz*sd,nz=-tx*sd;
      const cur={a:{x:ax,y:g0+.16,z:az,nx:0,ny:1,nz:0,r:cw.r,g:cw.g,b:cw.b,vx:r.S[s],vy:r.walk.w,vz:0,m:29},b:{x:bx,y:g1+.16,z:bz,nx:0,ny:1,nz:0,r:cw.r,g:cw.g,b:cw.b,vx:r.S[s],vy:r.walk.w,vz:r.walk.w,m:29},
       c:{x:ax,y:g0+lift-.03,z:az,nx,ny:0,nz,r:ck.r,g:ck.g,b:ck.b,vx:r.S[s],vy:.15,vz:0,m:29},d:{x:ax,y:g0+.16,z:az,nx,ny:0,nz,r:ck.r,g:ck.g,b:ck.b,vx:r.S[s],vy:.15,vz:0,m:29}};
      if(prev){quad(prev.a,prev.b,cur.a,cur.b);quad(prev.c,prev.d,cur.c,cur.d)}
      prev=cur}}}});
  {const g=new THREE.BufferGeometry();g.setIndex(BI);g.setAttribute('position',new THREE.Float32BufferAttribute(BP,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(BN,3));
   g.setAttribute('color',new THREE.Float32BufferAttribute(BC,3));g.setAttribute('aVox',new THREE.Float32BufferAttribute(BV,3));g.setAttribute('aCut',new THREE.Float32BufferAttribute(new Array(BP.length/3).fill(-1),1));
   g.setAttribute('aMat',new THREE.Float32BufferAttribute(BM,1));g.computeBoundingSphere();const m=new THREE.Mesh(g,RMAT);m.receiveShadow=true;m.matrixAutoUpdate=false;scene.add(m);meshes.push(m)}

  // ---- the lake surface
  const water=new THREE.Mesh(new THREE.PlaneGeometry(lake.rx*3.2,lake.rz*3.2),new THREE.MeshStandardMaterial({color:hx(0x2c4a4c),roughness:.12,metalness:.15,transparent:true,opacity:.86}));
  water.rotation.x=-Math.PI/2;water.position.set(lake.x,lake.lvl,lake.z);water.receiveShadow=true;scene.add(water);

  // ---- the minimap: shaded land, water, fields and roads
  function paintMap(c,k){const s=3;for(let x=-HALF;x<HALF;x+=s)for(let z=-HALF;z<HALF;z+=s){const h=sample(x+s/2,z+s/2),f=inField(x+s/2,z+s/2),fo=forest(x+s/2,z+s/2);
    const l=Math.round(Math.max(0,Math.min(1,.45+h*.03+(sample(x,z)-sample(x+s,z+s))*.12))*40);
    c.fillStyle=h<lake.lvl&&lakeQ(x,z)<1.3?'#2c4650':f?['#6a6234','#4e3c2a','#455430','#635a3a'][f.crop]:`rgb(${38+l},${44+l+(fo>.3?-8:0)},${26+l*.5})`;c.fillRect((x+HALF)*k,(z+HALF)*k,s*k+.5,s*k+.5)}
   for(const r of roads){c.strokeStyle=r.k==='dirt'?'#7a6a4e':'#8a8478';c.lineWidth=Math.max(1,r.w*k*.8);c.beginPath();r.pts.forEach((p,i)=>i?c.lineTo((p[0]+HALF)*k,(p[1]+HALF)*k):c.moveTo((p[0]+HALF)*k,(p[1]+HALF)*k));c.stroke()}}
  Object.assign(T,{meshes,water,paintMap})}
 return T})();
function groundY(x,z){return TER.h(x,z)}
