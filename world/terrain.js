'use strict';
/* ================= terrain: the natural map ================= */
// A smaller DayZ-style test map: rolling hills, a lake, farm fields, forests, one small town and roads that follow the land.
// The layout is plain data (TER.town, TER.lake, TER.pads, TER.fields, TER.roads); heights live in a 2 m grid.
// Contract for other threads:
//  - groundY(x,z) is the height of the land at a point. Stand anything outdoors on it.
//  - TER.wet(x,z) says whether a point is under the lake (people cannot walk there).
//  - The town, your starting camp and the faction camps are flat at y=0, so buildings and bases there need no offset.
const TER=(()=>{
 const EXT=HALF+150,RS=2,N=Math.round(EXT*2/RS)+1;
 // seeded value noise, so the land is the same on every load
 const hs=(i,j)=>{let h=(Math.imul(i,374761393)+Math.imul(j,668265263)+1013904223)|0;h=Math.imul(h^(h>>>13),1274126177);return((h^(h>>>16))>>>0)/4294967296};
 const vn=(x,z)=>{const i=Math.floor(x),j=Math.floor(z);let fx=x-i,fz=z-j;fx=fx*fx*(3-2*fx);fz=fz*fz*(3-2*fz);const a=hs(i,j),b=hs(i+1,j),c=hs(i,j+1),d=hs(i+1,j+1);return a+(b-a)*fx+(c-a)*fz+(a-b-c+d)*fx*fz};
 const fbm=(x,z,o=4)=>{let s=0,a=.5,f=1,t=0;for(let k=0;k<o;k++){s+=vn(x*f+k*17.3,z*f-k*9.1)*a;t+=a;a*=.5;f*=2.03}return s/t};
 const sst=(a,b,v)=>{const t=Math.min(1,Math.max(0,(v-a)/(b-a)));return t*t*(3-2*t)};

 // ---- layout
 const town={x:75,z:-5,hw:64,hd:72};
 const lake={x:-105,z:100,rx:56,rz:40,lvl:-.7};
 // flat pads: your starting camp, the faction camps, and the outlying homes (k: what is built there, fs: which way it faces)
 const pads=[{x:0,z:0,r:24},...FL.slice(0,3).map(f=>({x:FAC[f].home.x,z:FAC[f].home.z,r:30})),{x:-25,z:-46,r:15,k:'farm',fs:'S'},{x:-58,z:58,r:12,k:'cabin',fs:'W'}];
 // farm fields: crop is 0 wheat, 1 ploughed, 2 green, 3 hay stubble
 const fields=[{x0:-62,z0:-125,x1:-14,z1:-64,crop:0},{x0:150,z0:44,x1:205,z1:100,crop:1},{x0:-38,z0:62,x1:2,z1:116,crop:2},
  {x0:140,z0:-112,x1:192,z1:-62,crop:3},{x0:-205,z0:-8,x1:-152,z1:44,crop:0},{x0:-30,z0:-200,x1:30,z1:-150,crop:1}];
 // roads: width, surface, control points. 'street' roads are straight town streets; the rest are smoothed curves.
 const RDEF=[
  {w:9,k:'paved',p:[[-250,-36],[-180,-50],[-115,-40],[-55,-14],[-12,-8],[13,-5]]},
  {w:10,k:'street',p:[[13,-5],[137,-5]]},
  {w:9,k:'paved',p:[[137,-5],[172,8],[206,28],[250,34]]},
  {w:8,k:'street',p:[[50,-77],[50,67]]},
  {w:8,k:'street',p:[[100,-77],[100,67]]},
  {w:5.5,k:'dirt',p:[[100,-77],[104,-104],[128,-132],[158,-150]]},
  {w:5.5,k:'dirt',p:[[50,67],[48,98],[80,128],[128,156],[154,162]]},
  {w:5,k:'dirt',p:[[-115,-40],[-124,-90],[-148,-130],[-162,-156]]},
  {w:4.5,k:'dirt',p:[[-55,-14],[-60,24],[-74,52]]}];
 // a dense polyline (about 2 m per step) through the control points
 const cr=(a,b,c,d,t)=>{const t2=t*t,t3=t2*t;return .5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t2+(-a+3*b-3*c+d)*t3)};
 const roads=RDEF.map(r=>{const P=r.p,pts=[];for(let i=0;i<P.length-1;i++){const p0=P[Math.max(0,i-1)],p1=P[i],p2=P[i+1],p3=P[Math.min(P.length-1,i+2)],n=Math.max(1,Math.ceil(Math.hypot(p2[0]-p1[0],p2[1]-p1[1])/2));
   for(let s=0;s<n;s++){const t=s/n;pts.push(r.k==='street'?[p1[0]+(p2[0]-p1[0])*t,p1[1]+(p2[1]-p1[1])*t]:[cr(p0[0],p1[0],p2[0],p3[0],t),cr(p0[1],p1[1],p2[1],p3[1],t)])}}
  pts.push(P[P.length-1].slice());return{...r,pts}});

 // ---- heights
 const H=new Float32Array(N*N),RW=new Float32Array(N*N),idx=(i,j)=>i*N+j,X=i=>-EXT+i*RS;
 const lakeQ=(x,z)=>Math.hypot((x-lake.x)/lake.rx,(z-lake.z)/lake.rz)+(vn(x*.045+3,z*.045)-.5)*.32;
 function raw(x,z){const e=Math.max(Math.abs(x),Math.abs(z)),amp=5.5+11*sst(70,225,e);
  let h=(fbm(x/95+11,z/95-4)-.38)*amp*2.2+(fbm(x/28,z/28)-.5)*2.2;
  if(h<0)h=-.3*(1-Math.exp(h));                                   // valleys bottom out above the lake's level
  h+=sst(195,300,e)*26*(.6+.8*fbm(x/40,z/40,2));                  // the land rises into a rim of hills past the map edge
  // the lake: a bowl with a gentle shore
  const q=lakeQ(x,z),T=q<1?lake.lvl+.45-3.4*(1-q):lake.lvl+.45+(q-1)*2;h+=(T-h)*(1-sst(1,1.9,q));
  // flat ground at y=0 for the town, the camps and the outlying homes
  const dt=Math.max(Math.abs(x-town.x)-town.hw,Math.abs(z-town.z)-town.hd,0);let w=1-sst(0,42,dt);
  for(const p of pads)w=Math.max(w,1-sst(0,p.k?22:30,Math.hypot(x-p.x,z-p.z)-p.r));
  return h*(1-w)}
 for(let i=0;i<N;i++)for(let j=0;j<N;j++)H[idx(i,j)]=raw(X(i),X(j));
 // fields: soften the bumps so crops lie in even rows
 for(const f of fields){let s=0,n=0;for(let x=f.x0;x<=f.x1;x+=RS)for(let z=f.z0;z<=f.z1;z+=RS){s+=sample(x,z);n++}f.y=s/n;
  for(let i=Math.floor((f.x0-20+EXT)/RS);i<=Math.ceil((f.x1+20+EXT)/RS);i++)for(let j=Math.floor((f.z0-20+EXT)/RS);j<=Math.ceil((f.z1+20+EXT)/RS);j++){if(i<0||j<0||i>=N||j>=N)continue;
   const d=Math.max(f.x0-X(i),X(i)-f.x1,f.z0-X(j),X(j)-f.z1,0),w=(1-sst(0,18,d))*.75,k=idx(i,j);H[k]+=(f.y-H[k])*w}}
 // roads: each road gets a smoothed height along its length, then the land is cut and filled to meet it
 const RH=new Float32Array(N*N);
 for(const r of roads){let hh=r.pts.map(p=>r.k==='street'?0:sample(p[0],p[1]));
  if(r.k!=='street')for(let pass=0;pass<4;pass++)hh=hh.map((v,i)=>{let s=0,n=0;for(let k=-6;k<=6;k++){const q=hh[Math.min(hh.length-1,Math.max(0,i+k))];s+=q;n++}return s/n});
  // ends that meet the flat town stay at 0
  r.hh=hh;const half=r.w/2;
  for(let s=0;s<r.pts.length-1;s++){const[ax,az]=r.pts[s],[bx,bz]=r.pts[s+1],dx=bx-ax,dz=bz-az,L2=dx*dx+dz*dz||1,m=half+8;
   for(let i=Math.floor((Math.min(ax,bx)-m+EXT)/RS);i<=Math.ceil((Math.max(ax,bx)+m+EXT)/RS);i++)for(let j=Math.floor((Math.min(az,bz)-m+EXT)/RS);j<=Math.ceil((Math.max(az,bz)+m+EXT)/RS);j++){
    if(i<0||j<0||i>=N||j>=N)continue;const x=X(i),z=X(j),t=Math.min(1,Math.max(0,((x-ax)*dx+(z-az)*dz)/L2)),d=Math.hypot(x-ax-dx*t,z-az-dz*t),w=1-sst(half+.6,half+7,d),k=idx(i,j);
    if(w>RW[k]){RW[k]=w;RH[k]=hh[s]+(hh[s+1]-hh[s])*t}}}}
 for(let k=0;k<N*N;k++)if(RW[k]>0)H[k]+=(RH[k]-H[k])*RW[k];
 function sample(x,z){const fx=Math.min(N-1.001,Math.max(0,(x+EXT)/RS)),fz=Math.min(N-1.001,Math.max(0,(z+EXT)/RS)),i=Math.floor(fx),j=Math.floor(fz),u=fx-i,v=fz-j,k=idx(i,j);
  return H[k]*(1-u)*(1-v)+H[k+N]*u*(1-v)+H[k+1]*(1-u)*v+H[k+N+1]*u*v}
 const roadW=(x,z)=>{const i=Math.round((x+EXT)/RS),j=Math.round((z+EXT)/RS);return i<0||j<0||i>=N||j>=N?0:RW[idx(i,j)]};
 const inField=(x,z,m=0)=>fields.find(f=>x>f.x0-m&&x<f.x1+m&&z>f.z0-m&&z<f.z1+m)||null;
 const inTown=(x,z,m=0)=>Math.abs(x-town.x)<town.hw+m&&Math.abs(z-town.z)<town.hd+m;
 const onPad=(x,z,m=0)=>pads.some(p=>Math.hypot(x-p.x,z-p.z)<p.r+m);
 const wet=(x,z)=>lakeQ(x,z)<1.3&&sample(x,z)<lake.lvl-.3;
 const slope=(x,z)=>Math.hypot(sample(x+1,z)-sample(x-1,z),sample(x,z+1)-sample(x,z-1))/2;
 // how wooded a spot is, 0..1: patches of forest on the hills, none in town, fields, water or on roads
 const forest=(x,z)=>{if(inTown(x,z,14)||onPad(x,z,8)||inField(x,z,4)||roadW(x,z)>.02||lakeQ(x,z)<1.12)return 0;
  const e=Math.max(Math.abs(x),Math.abs(z));return sst(.5,.66,fbm(x/70+40,z/70-13,3)+sst(80,220,e)*.12+sst(2,9,sample(x,z))*.08)};
 // can a building or base go here: level ground, dry, off the roads
 const rough=(x,z,r)=>{let lo=1e9,hi=-1e9;for(const[a,b]of[[0,0],[r,0],[-r,0],[0,r],[0,-r],[r*.7,r*.7],[-r*.7,r*.7],[r*.7,-r*.7],[-r*.7,-r*.7]]){const h=sample(x+a,z+b);lo=Math.min(lo,h);hi=Math.max(hi,h)}return hi-lo};

 // ---- the land mesh: chunks of 2 m cells, painted per vertex and shaded by the voxel material (ids 25 grass, 26 crop rows)
 const C=new THREE.Color(),CA=new THREE.Color(),CB=new THREE.Color(),hx=h=>CA.setHex(h).convertSRGBToLinear().clone();
 const GL=hx(0x5c6c30),GD=hx(0x8c8440),GF=hx(0x464626),RK=hx(0x7a7262),MU=hx(0x6e5e44),BED=hx(0x3a3424),LAWN=hx(0x627434),SH=hx(0x7c6c4c);
 const CROP=[[hx(0xb49c48),hx(0xa48a3e)],[hx(0x6a4a2e),hx(0x5a3e26)],[hx(0x5e7230),hx(0x4e6228)],[hx(0xa89858),hx(0x98884c)]];
 function paint(x,z,h){const f=inField(x,z);if(f){const c=CROP[f.crop];C.copy(c[0]).lerp(c[1],vn(x*.05,z*.05));return 26}
  const g=fbm(x/60+7,z/60+2,3);C.copy(GL).lerp(GD,sst(.35,.7,g));
  if(inTown(x,z,-6))C.lerp(LAWN,.6);
  const fo=forest(x,z);if(fo>0)C.lerp(GF,fo*.75);
  const s=slope(x,z);if(s>.45)C.lerp(RK,sst(.45,.9,s));
  const rw=roadW(x,z);if(rw>.35)C.lerp(SH,sst(.35,.9,rw)*.7);
  if(h<lake.lvl+.9)C.lerp(MU,sst(lake.lvl+.9,lake.lvl+.2,h));if(h<lake.lvl-.2)C.lerp(BED,sst(lake.lvl-.2,lake.lvl-1.4,h));
  return 25}
 const VMAT=voxMat(),CH=48,meshes=[];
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

 // ---- road surfaces: ribbons draped on the land (27 asphalt, 28 dirt), drawn just above it
 const RMAT=voxMat();RMAT.polygonOffset=true;RMAT.polygonOffsetFactor=-2;RMAT.polygonOffsetUnits=-4;
 {const P=[],Nn=[],Cc=[],V=[],M=[],I=[];let base=0;
  for(const r of roads){const pts=r.pts,half=r.w/2,mid=r.k==='dirt'?28:27,c0=hx(r.k==='dirt'?0x7a6448:0x4a4844);const XS=[-1,-.5,0,.5,1];
   for(let s=0;s<pts.length;s++){const a=pts[Math.max(0,s-1)],b=pts[Math.min(pts.length-1,s+1)];let tx=b[0]-a[0],tz=b[1]-a[1];const l=Math.hypot(tx,tz)||1;tx/=l;tz/=l;
    for(const u of XS){const x=pts[s][0]-tz*u*half,z=pts[s][1]+tx*u*half,y=sample(x,z)+.05;P.push(x,y,z);Nn.push(0,1,0);
     C.copy(c0).multiplyScalar(r.k==='dirt'?1-.12*(1-Math.abs(Math.abs(u)-.5)*2):1);Cc.push(C.r,C.g,C.b);V.push(x*4,y*4,z*4);M.push(mid)}
    if(s>0)for(let k=0;k<XS.length-1;k++){const p=base+(s-1)*XS.length+k,q=p+XS.length;I.push(p,q,p+1,p+1,q,q+1)}}
   base+=pts.length*XS.length}
  const g=new THREE.BufferGeometry();g.setIndex(I);g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(Nn,3));
  g.setAttribute('color',new THREE.Float32BufferAttribute(Cc,3));g.setAttribute('aVox',new THREE.Float32BufferAttribute(V,3));g.setAttribute('aCut',new THREE.Float32BufferAttribute(new Array(P.length/3).fill(-1),1));
  g.setAttribute('aMat',new THREE.Float32BufferAttribute(M,1));g.computeBoundingSphere();const m=new THREE.Mesh(g,RMAT);m.receiveShadow=true;m.matrixAutoUpdate=false;scene.add(m);meshes.push(m)}

 // ---- the lake surface
 const water=new THREE.Mesh(new THREE.PlaneGeometry(lake.rx*3.2,lake.rz*3.2),new THREE.MeshStandardMaterial({color:hx(0x2c4a4c),roughness:.12,metalness:.15,transparent:true,opacity:.86}));
 water.rotation.x=-Math.PI/2;water.position.set(lake.x,lake.lvl,lake.z);water.receiveShadow=true;scene.add(water);

 // ---- the minimap: shaded land, water, fields and roads
 function paintMap(c,k){const s=3;for(let x=-HALF;x<HALF;x+=s)for(let z=-HALF;z<HALF;z+=s){const h=sample(x+s/2,z+s/2),f=inField(x+s/2,z+s/2),fo=forest(x+s/2,z+s/2);
   const l=Math.round(Math.max(0,Math.min(1,.45+h*.03+(sample(x,z)-sample(x+s,z+s))*.12))*40);
   c.fillStyle=h<lake.lvl&&lakeQ(x,z)<1.3?'#2c4650':f?['#6a6234','#4e3c2a','#455430','#635a3a'][f.crop]:`rgb(${38+l},${44+l+(fo>.3?-8:0)},${26+l*.5})`;c.fillRect((x+HALF)*k,(z+HALF)*k,s*k+.5,s*k+.5)}
  for(const r of roads){c.strokeStyle=r.k==='dirt'?'#7a6a4e':'#8a8478';c.lineWidth=Math.max(1,r.w*k*.8);c.beginPath();r.pts.forEach((p,i)=>i?c.lineTo((p[0]+HALF)*k,(p[1]+HALF)*k):c.moveTo((p[0]+HALF)*k,(p[1]+HALF)*k));c.stroke()}}

 return{h:sample,wet,slope,rough,forest,inField,inTown,onPad,roadW,fbm,vn,town,lake,pads,fields,roads,meshes,water,paintMap}})();
function groundY(x,z){return TER.h(x,z)}
