'use strict';
/* ================= layout: the town plan and the countryside ================= */
// The plan is made as this file loads, before the land: roads, building plots, yards and landmarks. TER.build(plan)
// then shapes the land around it. While voxels.js loads, LAYOUT.townPlan() raises the buildings and
// LAYOUT.dressLand() adds everything outdoors. Outdoor props stand on groundY.
//
// The town is laid out the way small American towns grew: Route 9 becomes Main Street, with a dense downtown of
// shopfronts shoulder to shoulder, a back alley, a church and a town green. Side streets bend with the land; lots
// differ in width and depth, some are empty, and homesteads string out along the country roads. Buildings must sit
// square to the compass (the destruction grid is axis-aligned), so they only go where a street runs close to square.
const LAYOUT=(()=>{
 const dims=(mi,fs)=>{const M=MODELS[mi];return fs==='E'||fs==='W'?[M.D,M.W]:[M.W,M.D]};
 const shuffle=a=>{for(let i=a.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a};
 const CARD={S:[0,1],N:[0,-1],E:[1,0],W:[-1,0]};
 /* ---------------- roads ---------------- */
 const cr=(a,b,c,d,t)=>{const t2=t*t,t3=t2*t;return .5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t2+(-a+3*b-3*c+d)*t3)};
 function dense(P,straight){const pts=[];for(let i=0;i<P.length-1;i++){const p0=P[Math.max(0,i-1)],p1=P[i],p2=P[i+1],p3=P[Math.min(P.length-1,i+2)],n=Math.max(1,Math.ceil(Math.hypot(p2[0]-p1[0],p2[1]-p1[1])/2));
   for(let s=0;s<n;s++){const t=s/n;pts.push(straight?[p1[0]+(p2[0]-p1[0])*t,p1[1]+(p2[1]-p1[1])*t]:[cr(p0[0],p1[0],p2[0],p3[0],t),cr(p0[1],p1[1],p2[1],p3[1],t)])}}
  pts.push(P[P.length-1].slice());return pts}
 const roads=[];
 function road(name,k,w,p,o={}){const r={name,k,w,walk:o.walk||null};r.pts=dense(p,!!o.straight);r.S=[0];
  for(let i=1;i<r.pts.length;i++)r.S.push(r.S[i-1]+Math.hypot(r.pts[i][0]-r.pts[i-1][0],r.pts[i][1]-r.pts[i-1][1]));r.len=r.S[r.S.length-1];
  r.edge=w/2+(r.walk?r.walk.gap+r.walk.w:0);let a=1e9,b=1e9,c=-1e9,d=-1e9;for(const q of r.pts){a=Math.min(a,q[0]);b=Math.min(b,q[1]);c=Math.max(c,q[0]);d=Math.max(d,q[1])}r.bb=[a,b,c,d];roads.push(r);return r}
 function at(r,s){s=Math.max(0,Math.min(r.len-1e-3,s));let i=0;while(i<r.S.length-2&&r.S[i+1]<s)i++;
  const a=r.pts[i],b=r.pts[i+1],l=r.S[i+1]-r.S[i]||1,f=(s-r.S[i])/l;return{x:a[0]+(b[0]-a[0])*f,z:a[1]+(b[1]-a[1])*f,tx:(b[0]-a[0])/l,tz:(b[1]-a[1])/l}}
 function near(r,x,z){if(x<r.bb[0]-40||x>r.bb[2]+40||z<r.bb[1]-40||z>r.bb[3]+40)return 1e9;let best=1e9;
  for(let i=0;i<r.pts.length-1;i++){const[ax,az]=r.pts[i],[bx,bz]=r.pts[i+1],dx=bx-ax,dz=bz-az,L2=dx*dx+dz*dz||1,t=Math.max(0,Math.min(1,((x-ax)*dx+(z-az)*dz)/L2)),d=Math.hypot(x-ax-dx*t,z-az-dz*t);if(d<best)best=d}return best}
 const clearOf=(x,z)=>{let m=1e9;for(const r of roads)m=Math.min(m,near(r,x,z)-r.edge);return m};
 const rectClear=(q,only,skip)=>{let m=1e9;const nx=Math.ceil((q.x1-q.x0)/4)+1,nz=Math.ceil((q.z1-q.z0)/4)+1;
  for(let i=0;i<nx;i++)for(let j=0;j<nz;j++){const x=q.x0+(q.x1-q.x0)*i/(nx-1),z=q.z0+(q.z1-q.z0)*j/(nz-1);
   if(only)m=Math.min(m,near(only,x,z)-only.edge);else for(const r of roads)if(r!==skip)m=Math.min(m,near(r,x,z)-r.edge)}return m};

 // Route 9 runs east-west through the map and becomes Main Street in town. Blocks are about 60 x 90 m, as in a
 // real small town; the cross streets meet Main in staggered T junctions rather than one grid.
 const R9W=road('Route 9','highway',9,[[-250,-36],[-180,-50],[-115,-40],[-55,-14],[-12,-5],[14,-2]]);
 const MAIN=road('Main Street','main',11,[[14,-2],[40,-2],[96,-1.5],[130,-1],[146,2]],{walk:{w:3,gap:0}});
 const R9E=road('Route 9','highway',9,[[146,2],[170,10],[200,20],[230,30],[250,34]]);
 const SW={w:1.6,gap:2};
 const CHURCH=road('Church Street','street',8,[[60,-2],[60,-40],[59,-80],[56,-112]],{walk:SW});
 const MILL=road('Mill Road','street',8,[[104,-1.4],[104,28],[103,56],[100,84],[96,100]],{walk:SW});
 const ELM=road('Elm Street','street',7,[[14,-58],[34,-64],[60,-66],[84,-68],[108,-65],[128,-64],[146,-60]],{walk:{w:1.5,gap:1.8}});
 const OAK=road('Oak Street','street',7,[[24,66],[50,60],[78,56],[103,55],[138,54],[150,47],[154,30],[157,12]],{walk:{w:1.5,gap:1.8}});
 const PINECT=road('Pine Court','street',6.5,[[50,60],[49,86]]),BC=[48.8,91.2];
 const BULB=road('Pine Court','street',7,[...Array(17)].map((_,i)=>[BC[0]+Math.sin(i/16*6.283)*5.2,BC[1]-Math.cos(i/16*6.283)*5.2]),{straight:true});
 const ALLEY=road('Back alley','gravel',4,[[36,-30],[126,-30]],{straight:true});
 const DEPOT=road('Depot Road','street',8,[[128,-1],[130,-24],[133,-44],[144,-61]]);
 road('Hill Road','dirt',5,[[56,-112],[46,-130],[30,-148],[18,-166]]);
 road('Scrappers track','dirt',5.5,[[144,-61],[141,-90],[137,-115],[158,-150]]);
 const MILLT=road('Mill track','dirt',5.5,[[96,100],[86,126],[128,156],[154,162]]);
 const WARDT=road('Wardens track','dirt',5,[[-115,-40],[-124,-90],[-148,-130],[-162,-156]]);
 const LANE=road('Lake lane','dirt',4.5,[[-55,-14],[-60,24],[-74,52]]);

 /* ---------------- plots ---------------- */
 const foots=[],lotR=[],bldgs=[],props=[],lots=[];
 const ov=(a,b,m)=>a.x0-m<b.x1&&a.x1+m>b.x0&&a.z0-m<b.z1&&a.z1+m>b.z0;
 const rectAt=(x,z,w,d)=>({x0:x-w/2,z0:z-d/2,x1:x+w/2,z1:z+d/2});
 const avoid0=[{x:0,z:0,r:30},...FL.slice(0,3).map(f=>({x:FAC[f].home.x,z:FAC[f].home.z,r:36}))];
 const okSpot=(q,m,skip)=>!foots.some(f=>ov(q,f,m))&&!lotR.some(l=>l!==skip&&ov(q,l,0))&&q.x0>-HALF+8&&q.x1<HALF-8&&q.z0>-HALF+8&&q.z1<HALF-8&&
  !avoid0.some(a=>Math.max(q.x0-a.x,a.x-q.x1,0)**2+Math.max(q.z0-a.z,a.z-q.z1,0)**2<a.r*a.r)&&TER.lakeQ((q.x0+q.x1)/2,(q.z0+q.z1)/2)>1.3&&!TER.inField((q.x0+q.x1)/2,(q.z0+q.z1)/2,3);
 const extend=(q,dir,a,e)=>{e=e||{...q};if(dir[0]>0)e.x1+=a;if(dir[0]<0)e.x0-=a;if(dir[1]>0)e.z1+=a;if(dir[1]<0)e.z0-=a;return e};
 // a landmark or outbuilding: try the spot, then spiral out a little
 function prop(t,x,z,w,d,ex={},m=1,tries=24){for(let i=0;i<tries;i++){const a=i*2.4,rr=i?1.2+i*.9:0,px=x+Math.cos(a)*rr,pz=z+Math.sin(a)*rr,q=rectAt(px,pz,w,d);
   if(rectClear(q)<(ex.clr??1)||!okSpot(q,m,ex.lot))continue;const p={t,x:px,z:pz,w,d,q,...ex};props.push(p);foots.push({...q,p});return p}return null}
 function building(mi,kind,x,z,fs,ex={}){const[W,D]=dims(mi,fs),q=rectAt(x,z,W,D);const b={mi,kind,x,z,fs,W,D,f:CARD[fs],q,...ex};bldgs.push(b);foots.push({...q,b});return b}
 // Walk one side of a road and put up buildings facing it. side +1 is the left of the direction of travel.
 function frontage(r,side,s0,s1,o){let s=s0+R(0,o.jit??3),gPrev=3,placed=0;s1=Math.min(s1,r.len);
  while(s<s1&&(!o.max||placed<o.max)){const p=at(r,s);
   if(Math.min(Math.abs(p.tx),Math.abs(p.tz))>.27){s+=3;continue}                 // the street bends too far off square here
   if(o.vacant&&Math.random()<o.vacant){s+=R(12,22);continue}
   const kind=o.kind();if(!kind){s+=3;continue}
   const nx=-p.tz*side,nz=p.tx*side,fs=Math.abs(nx)>Math.abs(nz)?(nx>0?'W':'E'):(nz>0?'N':'S'),[fx,fz]=CARD[fs];
   const block=kind==='block',mi=block?-1:pick(KMODEL[kind]);
   let W,D;if(block){const a=R(7,12),d=R(12,16);[W,D]=fs==='N'||fs==='S'?[a,d]:[d,a]}else[W,D]=dims(mi,fs);
   const along=fs==='N'||fs==='S'?W:D,deep=fs==='N'||fs==='S'?D:W,set=o.setback(kind),gNext=o.gap(kind);
   if(s+along>s1){if(o.fail)o.fail();break}
   const q0=at(r,s+along/2);let cx=q0.x-fx*(r.edge+set+deep/2),cz=q0.z-fz*(r.edge+set+deep/2);
   for(let it=0;it<3;it++){const dd=set-rectClear(rectAt(cx,cz,W,D),r);cx-=fx*dd;cz-=fz*dd}        // square up to the curb
   const q=rectAt(cx,cz,W,D);
   if(rectClear(q,r)<set-.5||rectClear(q,null,r)<(o.side??3)||!okSpot(q,o.margin??2)||(o.check&&!o.check(q))){if(o.fail)o.fail();s+=2.5;continue}
   if(o.took)o.took();placed++;
   if(block){const pp={t:'block',x:cx,z:cz,w:W,d:D,q,f:[fx,fz],h:R(6.4,9.6)};props.push(pp);foots.push({...q,p:pp})}
   else{const b=building(mi,kind,cx,cz,fs,{road:r,set});
    if(o.lot){const ts=Math.abs(p.tx)>Math.abs(p.tz)?[Math.sign(p.tx),0]:[0,Math.sign(p.tz)];let by=o.back?o.back():R(7,12),L=null;
     for(;by>=3;by-=1){L=extend(extend(extend(extend(q,[fx,fz],Math.max(0,set-.4)),[-fx,-fz],by),ts,gNext/2),[-ts[0],-ts[1]],gPrev/2);if(!foots.some(f=>f.b!==b&&ov(L,f,.3))&&!lotR.some(l=>ov(L,l,0)))break}
     if(by>=3){const lot={b,rect:L,f:[fx,fz],ts,by,set,rural:!!o.rural};lots.push(lot);lotR.push(L);b.lot=lot}}}
   gPrev=gNext;s+=along+gNext}
  return placed}

 // outlying homes on fixed pads: a farm by the wheat and a cabin on the lake
 const pads=[{x:0,z:0,r:24},...FL.slice(0,3).map(f=>({x:FAC[f].home.x,z:FAC[f].home.z,r:30}))];
 {const fb=building(pick([1,2]),'house',-25,-44,'S',{rural:true});const L=extend(extend(extend(extend(fb.q,[0,1],7),[0,-1],12),[1,0],22),[-1,0],10);
  const lot={b:fb,rect:L,f:[0,1],ts:[1,0],by:12,set:7,rural:true,farm:true};lots.push(lot);lotR.push(L);fb.lot=lot;
  prop('barn',-4,-50,11,15,{lot:L,clr:2},1);prop('silo',-4,-62,4.6,4.6,{lot:L},.5);
  const cb=building(0,'house',-58,58,'W',{rural:true});const L2=extend(cb.q,[0,0],0);L2.x0-=8;L2.x1+=6;L2.z0-=6;L2.z1+=6;const lot2={b:cb,rect:L2,f:[-1,0],ts:[0,1],by:6,set:6,rural:true,cabin:true};lots.push(lot2);lotR.push(L2);cb.lot=lot2}

 // landmarks first, so the streets fill in around them
 const green=prop('green',70,21,18,16,{clr:.4},0);
 const church=prop('church',84,-87,13,24,{f:[0,1],clr:1.5});
 {building(6,'grocery',176,37,'N',{gas:true});prop('canopy',176,24,13,8,{f:[0,-1],clr:.6},0)}
 prop('tower',160,-48,7,7,{},1);prop('elevator',157,-18,15,11,{},1);

 // downtown: shopfronts shoulder to shoulder, with a few plain brick blocks between
 const queue=(arr)=>({q:arr,kind(){return this.q[0]||(Math.random()<.85?'block':null)},took(){this.q.shift()},fail(){if(this.q.length>1)this.q.push(this.q.shift())}});
 const DT={side:.5,setback:()=>R(0,.2),gap:()=>Math.random()<.7?R(0,.25):R(1.5,3.5),margin:.1,jit:1};
 {const qn=queue(shuffle(['grocery','pharmacy','gunshop','hardware','apartment']));frontage(MAIN,-1,20,112,{...DT,kind:()=>qn.kind(),took:()=>qn.took(),fail:()=>qn.fail()});
  const qs=queue(shuffle(['apartment','grocery','hardware','pharmacy']));frontage(MAIN,1,18,122,{...DT,kind:()=>qs.kind(),took:()=>qs.took(),fail:()=>qs.fail()})}
 for(const sd of[-1,1])frontage(DEPOT,sd,6,62,{kind:()=>'warehouse',setback:()=>R(3,6),gap:()=>R(6,12),max:2,side:2});

 // the residential streets: older town lots with shallow front yards
 const RES={side:2,kind:()=>'house',setback:()=>R(3,6.5),gap:()=>R(3,9),vacant:.08,lot:true,margin:1.5};
 for(const sd of[-1,1]){frontage(ELM,sd,2,ELM.len-4,RES);frontage(OAK,sd,2,OAK.len-6,RES)}
 for(const sd of[-1,1]){frontage(CHURCH,sd,30,CHURCH.len-4,RES);frontage(MILL,sd,12,MILL.len-4,RES);frontage(PINECT,sd,3,PINECT.len,{...RES,vacant:0});frontage(R9E,sd,40,100,{...RES,gap:()=>R(10,24),vacant:.25})}
 for(let i=0;i<6;i++){const a=i/6*6.283+.5,fs=Math.abs(Math.sin(a))>Math.abs(Math.cos(a))?(Math.sin(a)>0?'W':'E'):(Math.cos(a)>0?'S':'N');
  const mi=pick(KMODEL.house),[W,D]=dims(mi,fs),[fx,fz]=CARD[fs],o=10+(fs==='N'||fs==='S'?D:W)/2,cx=BC[0]+Math.sin(a)*o,cz=BC[1]-Math.cos(a)*o,q=rectAt(cx,cz,W,D);
  if(rectClear(q)>2&&okSpot(q,2)){const b=building(mi,'house',cx,cz,fs,{road:BULB,set:4});const L=extend(extend(q,[fx,fz],3),[-fx,-fz],8);if(!lotR.some(l=>ov(L,l,0))&&!foots.some(f=>f.b!==b&&ov(L,f,.3))){const lot={b,rect:L,f:[fx,fz],ts:[fz?1:0,fx?1:0],by:8,set:3};lots.push(lot);lotR.push(L);b.lot=lot}}}
 // homesteads along the country roads, only where the land is already near level (houses stand at y=0)
 const level=q=>{let lo=1e9,hi=-1e9;for(const[a,b]of[[0,0],[1,0],[0,1],[1,1],[.5,.5]]){const h=TER.raw0(q.x0-6+(q.x1-q.x0+12)*a,q.z0-6+(q.z1-q.z0+12)*b);lo=Math.min(lo,h);hi=Math.max(hi,h)}return hi-lo<2.6&&Math.abs((lo+hi)/2)<2};
 const RURAL={kind:()=>'house',setback:()=>R(9,16),gap:()=>R(60,120),vacant:.2,lot:true,rural:true,margin:4,check:level,back:()=>R(14,22),max:2};
 for(const sd of[-1,1]){frontage(R9W,sd,30,R9W.len-50,RURAL);frontage(R9E,sd,95,R9E.len-20,RURAL);frontage(MILLT,sd,20,MILLT.len-20,RURAL);frontage(WARDT,sd,20,WARDT.len-30,RURAL)}

 // outbuildings: detached garages and sheds in the yards
 for(const L of lots){if(L.farm||L.cabin)continue;const b=L.b,[fx,fz]=L.f,sd=Math.random()<.5?-1:1,[tx,tz]=[L.ts[0]*sd,L.ts[1]*sd];
  const along=Math.abs(tx)?b.W:b.D,deep=Math.abs(fx)?b.W:b.D;L.dside=sd;
  if(Math.random()<.4){const gw=R(6,7),gd=R(6.5,7.5),[W,D]=Math.abs(fx)?[gd,gw]:[gw,gd];
   const off=along/2+gw/2+R(1,2.5),back=R(-deep/2+gd/2,deep/2+gd/2);L.garage=prop('garage',b.x+tx*off-fx*back,b.z+tz*off-fz*back,W,D,{f:[fx,fz],lot:L.rect,inside:L.rect,clr:2},.6,6)}
  if(Math.random()<.4){const w=R(2.4,3.4),d=R(2,2.8);L.shed=prop('shed',b.x-fx*(deep/2+L.by*.65)-tx*R(0,along/2),b.z-fz*(deep/2+L.by*.65)-tz*R(0,along/2),w,d,{f:[fx,fz],lot:L.rect,clr:2},.5,6)}}
 for(const p of props)if(p.inside&&(p.q.x0<p.inside.x0||p.q.x1>p.inside.x1||p.q.z0<p.inside.z0||p.q.z1>p.inside.z1)){p.dead=true}
 for(let i=props.length-1;i>=0;i--)if(props[i].dead){const p=props[i];props.splice(i,1);foots.splice(foots.findIndex(f=>f.p===p),1);for(const L of lots){if(L.garage===p)L.garage=null;if(L.shed===p)L.shed=null}}

 const flats=foots.map(f=>({x0:f.x0,z0:f.z0,x1:f.x1,z1:f.z1}));
 TER.build({roads,flats,pads,near});

 /* ================= raising the buildings (called from voxels.js) ================= */
 function townPlan(){for(const b of bldgs){b.B=placeBuilding(b.mi,b.kind,b.x,b.z,b.fs);if(b.B)b.B.known=Math.hypot(b.x,b.z)<60}}

 /* ================= outdoors ================= */
 let GY=null;
 const gy=(x,z)=>GY!==null?GY:groundY(x,z);
 const B3=(x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(STAT,BOX,x,y+gy(x,z),z,w,h,d,col,ry||0)};
 const F3=(x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(FLAT,BOX,x,y+gy(x,z),z,w,h,d,col,ry||0)};
 const G3=(geo,x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(STAT,geo,x,y+gy(x,z),z,w,h,d,col,ry||0)};
 const wire=(a,b,th,col)=>{const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2],L=Math.hypot(dx,dy,dz);D3.position.set((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2);
  D3.rotation.set(-Math.atan2(dy,Math.hypot(dx,dz)),Math.atan2(dx,dz),0,'YXZ');D3.scale.set(th,th,L);D3.updateMatrix();STAT.push([BOX,D3.matrix.clone(),col,-1,9]);D3.rotation.set(0,0,0,'XYZ')};
 const sag=(a,b,drop)=>{let pa=a;for(let i=1;i<=5;i++){const f=i/5,pt=[a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f-drop*4*f*(1-f),a[2]+(b[2]-a[2])*f];wire(pa,pt,.03,0x1a1a1a);pa=pt}};
 // a gable roof over a box: ridge along x when ry=0
 const roof=(x,y,z,w,d,h,col,ry,m=8)=>{MID=m;sAdd(STAT,PRISM,x,y,z,w,h,d,col,ry||0)};
 const ryOf=f=>Math.atan2(f[0],f[1]);
 // walking a road: a point and heading every 'step' metres
 const along=(r,step,fn,s0=0,s1=r.len)=>{for(let s=s0+step*.5;s<s1;s+=step){const p=at(r,s);fn(p.x,p.z,p.tx,p.tz,s)}};

 /* ---- plants come from flora.js ---- */
 const tree=(X,Z,sc,o={})=>FLORA.tree(X,Z,sc,o),bush=(X,Z,r,o={})=>FLORA.bush(X,Z,r,o),grass=(X,Z,n,o={})=>FLORA.grass(X,Z,n,o);
 const rock=(X,Z,s)=>{const g=groundY(X,Z);MID=13;sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X,g+s*.2,Z,s,s*R(.45,.7),s*R(.7,1),pick([0x7a766c,0x6a665e,0x8a8478,0x5e5a52]),R(0,6));if(s>1.2)addCol({x:X,z:Z,hw:s*.6,hd:s*.6})};

 /* ---- cars ---- */
 const CARC=[0x8a3a2a,0x3a5a7a,0x9a8a5a,0x4a5a3a,0x6a2e2e,0xb8b4a8,0x2a2a2c,0xd8d4cc,0x5a6a7a,0x7a5a3a,0x9aa0a4,0x3a4a6a];
 // a vehicle: a Quaternius model when the models can load (big ones, buses, only where o.big), else a built one
 const VEH=[['sedan',.56],['pickup',.28],['taxi',.05],['ambulance',.04],['schoolbus',.035],['bus',.035]];
 const car=(x,z,ry,burnt,force,big)=>{if(!force&&(solid(x,z,1.15)||houseAt(x,z)))return false;
  if(PROPS.ok){let k='sedan',u=Math.random();for(const[n,w]of VEH)if((u-=w)<0){k=n;break}if(!big&&/bus/.test(k))k='sedan';
   const[W,L]=PROPS.SIZE[k],c=Math.cos(ry),s=Math.sin(ry),g=groundY(x,z);PROPS.add(k,x,g,z,ry,{paint:pick(CARC),burnt});
   if(burnt){GY=g;F3(x,.06,z,W+1.4,.01,L+1.4,0x141210,5);GY=null;if(Math.random()<.35)flames(x,g+.75,z,1.3);if(Math.random()<.3)for(let i=0;i<3;i++)PROPS.add('cone',x+R(-4,4),groundY(x,z),z+R(-4,4),R(0,6))}
   addCol({x,z,hw:Math.abs(c)*W/2+Math.abs(s)*L/2,hd:Math.abs(s)*W/2+Math.abs(c)*L/2,h:/bus/.test(k)?3.2:2});return true}const c=Math.cos(ry),s=Math.sin(ry),k=Math.floor(R(0,5)),L=k===1?3.9:k===4?4.9:4.5,W=1.85;
  const body=burnt?pick([0x2a2622,0x3a2e26,0x24201c,0x4a3424]):pick(CARC),gl=burnt?0x0c0b0a:0x1a222a,y0=burnt?0:.16;GY=groundY(x,z);
  const P=(u,y,v,w,h,l,col,m)=>B3(x+c*u+s*v,y,z-s*u+c*v,w,h,l,col,m||9,ry);
  P(0,y0+.42,0,W,.5,L,body);P(0,y0+.28,L/2+.05,W-.08,.2,.12,0x262626);P(0,y0+.28,-L/2-.05,W-.08,.2,.12,0x262626);
  if(k===2){P(0,y0+.95,L*.14,W-.12,.56,L*.3,gl);P(0,y0+1.26,L*.14,W-.08,.07,L*.32,body);P(W/2-.05,y0+.78,-L*.24,.08,.24,L*.46,body);P(-W/2+.05,y0+.78,-L*.24,.08,.24,L*.46,body);P(0,y0+.78,-L/2+.05,W,.24,.08,body)}
  else if(k===4){P(0,y0+1.15,-L*.06,W-.04,.98,L*.84,body);P(0,y0+1.28,L*.36,W-.1,.42,.05,gl);P(W/2-.01,y0+1.32,L*.18,.04,.34,L*.3,gl);P(-W/2+.01,y0+1.32,L*.18,.04,.34,L*.3,gl)}
  else{const lc=k===1?L*.5:k===3?L*.6:L*.46,oz=k===1?-L*.1:k===3?-L*.08:-L*.05,hh=k===3?.62:.5;P(0,y0+.67+hh/2,oz,W-.14,hh,lc,gl);P(0,y0+.69+hh,oz,W-.1,.07,lc+.05,body);P(0,y0+.69+hh*.5,oz,W-.08,.08,.1,body)}
  if(!burnt){for(const a of[-.6,.6]){P(a,y0+.5,L/2+.01,.32,.12,.04,0xd8d4c0,12);P(a,y0+.52,-L/2-.01,.28,.12,.04,0x8a1a12,12)}
   for(const a of[-1,1])for(const b of[-1,1]){P(a*(W/2-.08),.33,b*L*.31,.26,.64,.64,0x161616);P(a*(W/2+.0),.33,b*L*.31,.04,.3,.3,0x8a8a86)}}
  else{F3(x,.06,z,W+1.4,.01,L+1.4,0x141210,5);for(const a of[-1,1])for(const b of[-1,1])P(a*(W/2-.1),.12,b*L*.31,.2,.24,.3,0x2a2420);if(Math.random()<.35)flames(x,GY+y0+.75,z,1.3)}
  GY=null;addCol({x,z,hw:Math.abs(c)*W/2+Math.abs(s)*L/2,hd:Math.abs(s)*W/2+Math.abs(c)*L/2,h:2});return true};

 /* ---- landmarks and outbuildings ---- */
 const SID=[0xd8d2c2,0xc8c0ac,0x9aa4a0,0xb8a888,0x8c9a8a,0xa89880,0xe2ddd0],ROOF=[0x4a4440,0x3c3c3e,0x5a4a3e,0x4a4a46,0x6a4436,0x3a4440];
 function drawProp(p){const{x,z,w,d}=p,f=p.f||[0,1],ry=ryOf(f),ns=!f[0],g=0;
  const front=(o)=>[x+f[0]*o,z+f[1]*o];
  switch(p.t){
  case'block':{const h=p.h,c=pick([0x8a4a36,0x7a3e30,0x96583e,0x9a8e7c,0x7a6e62,0x8a6a58]),tc=pick([0xc8c0ac,0xb4ae9e,0x8a8680]);
   GY=0;B3(x,2.2,z,w,4.4,d,pick([0x3a3a3c,0x4a3a2e,0x5a4a3a]),20);B3(x,4.4+(h-4.4)/2,z,w,h-4.4,d,c,11);B3(x,4.45,z,w+.2,.22,d+.2,tc,4);
   for(const[a,b,ww,dd]of[[0,-d/2,w+.3,.4],[0,d/2,w+.3,.4],[-w/2,0,.4,d+.3],[w/2,0,.4,d+.3]])B3(x+a,h+.35,z+b,ww,.7,dd,tc,4);
   B3(x,h+.03,z,w-.3,.06,d-.3,0x3a3836,13);if(Math.random()<.5){const[ax,az]=front(ns?d/2+.7:w/2+.7);B3(ax,3.6,az,ns?w-.6:1.4,.08,ns?1.4:w-.6,pick([0x8a2a24,0x2a4a6a,0x3a5a3a,0xb8a050]),21)}
   GY=null;addCol({x,z,hw:w/2,hd:d/2,h});break}
  case'church':{GY=0;const c=0xe6e2d6;B3(x,3.6,z,w,7.2,d,c,2);roof(x,7.2,z,d+.6,w+.8,4.6,0x3a3a3c,ry+Math.PI/2);
   const[tx,tz]=front(d/2-2.5);B3(tx,7,tz,4.4,14,4.4,c,2);B3(tx,14.3,tz,4.8,.5,4.8,0xd0ccc0,4);MID=8;sAdd(STAT,CONE,tx,14.5+4.5,tz,3.4,9,3.4,0x3a3a3c,Math.PI/4);
   const[dx,dz]=front(d/2+.05);B3(dx,1.5,dz,ns?1.8:.12,3,ns?.12:1.8,0x5a3a26,7);
   for(let k=-2;k<=2;k++){if(!k)continue;const o=k*d/6;const wx=ns?x+w/2+.03:x+o,wz=ns?z+o:z+w/2+.03,vx=ns?x-w/2-.03:x+o,vz=ns?z+o:z-w/2-.03;
    for(const[a,b]of[[wx,wz],[vx,vz]])B3(a,3.8,b,ns?.08:1,2.8,ns?1:.08,0x2a3240,22)}
   GY=null;addCol({x,z,hw:w/2,hd:d/2,h:12});const[sx,sz]=front(d/2+3);B3(sx,.8,sz,ns?1.6:.12,1.1,ns?.12:1.6,0x2a2a28,9);break}
  case'canopy':{GY=0;B3(x,4.8,z,w,.6,d,0xe0dcd2,9);B3(x,4.5,z,w+.1,.14,d+.1,0xb8302a,12);
   for(const a of[-1,1])for(const b of[-1,1]){B3(x+a*(w/2-1),2.3,z+b*(d/2-1),.3,4.6,.3,0xd8d4cc,9);addCol({x:x+a*(w/2-1),z:z+b*(d/2-1),hw:.2,hd:.2})}
   for(const a of[-1,1]){B3(x+a*w/4,.1,z,2.2,.2,1.2,0x8a8680,4);B3(x+a*w/4,.85,z,.6,1.5,.9,0xc8c4b8,9);B3(x+a*w/4,1.3,z+.46,.4,.3,.02,0x2a2a2a,22);addCol({x:x+a*w/4,z,hw:.4,hd:.5})}
   const sx=x+w/2+2,sz=z-d/2;B3(sx,4,sz,.3,8,.3,0x6a6a66,9);B3(sx,7.6,sz,3,1.6,.3,0xb8302a,12);B3(sx,6.3,sz,2.6,1,.25,0xe0dcd2,9);GY=null;addCol({x:sx,z:sz,hw:.2,hd:.2});break}
  case'tower':{const top=17;GY=0;for(const a of[-1,1])for(const b of[-1,1])slantBox(STAT,[x+a*3,.2,z+b*3],[x+a*1.8,top,z+b*1.8],.3,.3,0x6a6a66,9);
   MID=9;sAdd(STAT,CYL,x,top+2.5,z,8,5,8,0xb8b4aa);sAdd(STAT,CONE,x,top+5+1,z,5.8,2,5.8,0x8a8680,Math.PI/4);sAdd(STAT,CYL,x,top/2,z,.8,top,.8,0x7a7a76);
   for(const a of[-1,1])for(const b of[-1,1])addCol({x:x+a*3,z:z+b*3,hw:.3,hd:.3});GY=null;break}
  case'elevator':{GY=0;MID=9;for(let i=0;i<3;i++){const sx=x-w/2+2.6+i*4.6;sAdd(STAT,CYL,sx,7.5,z+2,4.4,15,4.4,pick([0xb8b4aa,0xa8a49a,0xc2beb4]));sAdd(STAT,CONE,sx,15.6,z+2,3.2,1.2,3.2,0x8a8680,Math.PI/4)}
   B3(x+w/2-2,10,z-2.5,4,20,4,0x9a948a,4);B3(x+w/2-2,20.8,z-2.5,4.6,1.6,4.6,0x8a8680,9);slantBox(STAT,[x+w/2-2,18,z-1],[x-w/2+2.6,15.6,z+2],.4,.4,0x6a6a66,9);
   GY=null;addCol({x,z,hw:w/2,hd:d/2,h:20});break}
  case'barn':{GY=0;const c=pick([0x8a2a20,0x7a3024,0x6a4a38]);B3(x,3,z,w,6,d,c,2);roof(x,6,z,d+.6,w+.8,3.6,0x4a4440,ry+Math.PI/2);
   const[dx,dz]=front(d/2+.05);B3(dx,2.2,dz,ns?4.4:.14,4.4,ns?.14:4.4,0xe0dcd0,7);B3(dx,2.2,dz,ns?4:.16,4,ns?.16:4,c,7);GY=null;addCol({x,z,hw:w/2,hd:d/2,h:6});break}
  case'silo':{GY=0;MID=9;sAdd(STAT,CYL,x,6,z,w,12,w,0xa8a49a);MID=8;sAdd(STAT,BLOB[0],x,12,z,w/2,w/3,w/2,0x8a8680);GY=null;addCol({x,z,hw:w/2,hd:w/2});break}
  case'garage':{GY=0;const c=pick(SID),dw=ns?w:d,dd=ns?d:w;B3(x,1.4,z,w,2.8,d,c,2);roof(x,2.8,z,ns?d+.5:w+.5,ns?w+.5:d+.5,1.3,pick(ROOF),ns?Math.PI/2:0);
   const[gx,gz]=front(dd/2+.04);B3(gx,1.1,gz,ns?dw-1.2:.08,2.2,ns?.08:dw-1.2,pick([0xd8d4cc,0xc8c0b0,0x8a7a6a]),9);GY=null;addCol({x,z,hw:w/2,hd:d/2,h:3});break}
  case'shed':{GY=0;B3(x,1.1,z,w,2.2,d,pick([0x7a5e40,0x8a7458,0x6a7a6a,0xb8b0a0]),7);roof(x,2.2,z,w+.3,d+.3,.8,pick(ROOF),0);const[dx,dz]=front((ns?d:w)/2+.03);B3(dx,.95,dz,ns?.9:.06,1.9,ns?.06:.9,0x4a3a2a,7);GY=null;addCol({x,z,hw:w/2,hd:d/2,h:2.2});break}
  case'green':{GY=null;const cx=x,cz=z;MID=4;for(const[a,b,l,hz]of[[0,0,w-2,1],[0,0,d-2,0]])F3(cx+(hz?0:a),.08,cz+(hz?b:0),hz?l:1.6,.06,hz?1.6:l,0xa8a090,4);
   GY=0;MID=7;sAdd(STAT,CYL,cx,.25,cz,6,.5,6,0xb8ac98);for(let i=0;i<8;i++){const a=i/8*6.283;B3(cx+Math.cos(a)*2.7,1.7,cz+Math.sin(a)*2.7,.16,2.6,.16,0xe0dcd0,7);addCol({x:cx+Math.cos(a)*2.7,z:cz+Math.sin(a)*2.7,hw:.12,hd:.12})}
   MID=8;sAdd(STAT,CONE,cx,3.9,cz,4.4,1.8,4.4,0x5a4a3e,Math.PI/8);
   B3(cx+w/2-3,.6,cz-d/2+3,1.2,1.2,1.2,0x8a8478,13);B3(cx+w/2-3,1.6,cz-d/2+3,.5,.9,.5,0x5a6a5a,9);
   for(const[a,b]of[[-w/2+4,0],[w/2-4,0],[0,-d/2+3.5],[0,d/2-3.5]]){B3(cx+a,.45,cz+b,b?1.6:.5,.08,b?.5:1.6,0x6a4a30,7);B3(cx+a,.22,cz+b,b?1.4:.4,.4,b?.4:1.4,0x2a2a2a,9)}
   GY=null;for(let i=0;i<7;i++){const a=R(0,6.28),r=R(7,10);tree(cx+Math.cos(a)*r*w/24,cz+Math.sin(a)*r*d/22,R(1.1,1.4),{park:true})}break}}}

 /* ---- a yard: walk, driveway and car, fences, bushes, a mailbox, bins, trees, junk ---- */
 function yard(L){const b=L.b,B=b.B,{rect}=L,[fx,fz]=L.f,res=[];if(!B)return;
  const inLot=(x,z,m)=>x>rect.x0+m&&x<rect.x1-m&&z>rect.z0+m&&z<rect.z1-m,free=(x,z,r)=>inLot(x,z,r)&&!solid(x,z,r)&&!houseAt(x,z)&&!res.some(q=>x>q[0]-r&&x<q[2]+r&&z>q[1]-r&&z<q[3]+r);
  const strip=(x0,z0,x1,z1,col,w)=>{const l=Math.hypot(x1-x0,z1-z0);if(l<.5)return;F3((x0+x1)/2,.05,(z0+z1)/2,Math.abs(x1-x0)>.01?l:w,.03,Math.abs(x1-x0)>.01?w:l,col,4);res.push([Math.min(x0,x1)-w/2,Math.min(z0,z1)-w/2,Math.max(x0,x1)+w/2,Math.max(z0,z1)+w/2])};
  const toRoad=(x,z)=>{for(let k=0;k<40;k++){if(clearOf(x+fx*k*.5,z+fz*k*.5)<.4)return[x+fx*k*.5,z+fz*k*.5]}return[x+fx*L.set,z+fz*L.set]};
  if(L.farm||L.cabin){for(let i=0;i<6;i++){const a=R(0,6.28),d=R(9,15),x=b.x+Math.cos(a)*d,z=b.z+Math.sin(a)*d;if(!solid(x,z,2.4)&&!houseAt(x,z))tree(x,z,R(1,1.3))}
   for(let i=0;i<6;i++){const x=b.x+R(-b.W/2-5,b.W/2+5),z=b.z+R(-b.D/2-5,b.D/2+5);if(!solid(x,z,.8)&&!houseAt(x,z))bush(x,z,R(.5,.9))}
   if(L.farm){const fz2=rect.z0-1;for(let x=rect.x0;x<rect.x1;x+=3.2){B3(x,.6,fz2,.14,1.2,.14,0x5a4632,7);B3(x+1.6,.55,fz2,3.2,.08,.08,0x6a5a40,7);B3(x+1.6,1,fz2,3.2,.08,.08,0x6a5a40,7)}car(rect.x1-5,b.z+2,0,true)}
   return}
  // the front walk, from each street-side door to the sidewalk
  const fd=doors.filter(d=>d.B===B&&d.ext&&d.lv===0&&d.w<1.5&&((d.x-B.x)*fx+(d.z-B.z)*fz)>0);
  for(const d of fd.slice(0,1)){const[ex,ez]=toRoad(d.x+fx*.3,d.z+fz*.3);strip(d.x+fx*.3,d.z+fz*.3,ex,ez,0x9a968c,1.1)}
  // driveway down one side to the garage, or to a parking spot beside the house
  const[tx,tz]=[L.ts[0]*L.dside,L.ts[1]*L.dside],alongH=Math.abs(tx)?b.W:b.D,deepH=Math.abs(fx)?b.W:b.D;
  if(L.garage||Math.random()<.55){const g=L.garage,ox=g?g.x:b.x+tx*(alongH/2+2),oz=g?g.z:b.z+tz*(alongH/2+2),ux=g?ox+fx*((Math.abs(fx)?g.w:g.d)/2):ox,uz=g?oz+fz*((Math.abs(fx)?g.w:g.d)/2):oz;
   if(g||inLot(ox,oz,1.6)){const[ex,ez]=toRoad(ux,uz);strip(ux,uz,ex,ez,pick([0x8e8a80,0x7a766e,0x6a5e4e]),3);
    if(Math.random()<.5){const t=R(.25,.6);car(ux+(ex-ux)*t,uz+(ez-uz)*t,ryOf(L.f)+(Math.random()<.5?0:Math.PI),Math.random()<.12,true)}
    const[mx,mz]=[ex-tx*2,ez-tz*2];if(!solid(mx,mz,.3)){B3(mx,.6,mz,.08,1.2,.08,0x3a3a36,9);B3(mx,1.25,mz,.48,.24,.24,pick([0x2a2a2a,0x3a4a6a,0x6a2a24,0xb8b4aa]),9,ryOf(L.f)+Math.PI/2)}}}
  // fences: a picket fence at the front sometimes; around the back yard a wooden privacy fence or chain-link
  const ft=Math.random(),pf=pick([0x8a7458,0x7a6650,0x6a5a48,0x9a8a70]),side=(a,b2,fixedAxisX,fixed,h,col,post,m)=>{const l=b2-a;if(l<1)return;const m2=(a+b2)/2;
   const[cx,cz]=fixedAxisX?[fixed,m2]:[m2,fixed];B3(cx,h/2+.05,cz,fixedAxisX?.06:l,h,fixedAxisX?l:.06,col,m);for(let p=a;p<=b2;p+=post){const[px,pz]=fixedAxisX?[fixed,p]:[p,fixed];B3(px,h/2+.08,pz,.1,h+.1,.1,col,m)}
   if(h>1.2)addCol({x:cx,z:cz,hw:fixedAxisX?.08:l/2,hd:fixedAxisX?l/2:.08,h})};
  const backX=Math.abs(fx)>0,bk=backX?(fx>0?rect.x0+.2:rect.x1-.2):(fz>0?rect.z0+.2:rect.z1-.2),mid=backX?b.x:b.z,fr=mid-(backX?fx:fz)*(deepH/2-1);
  if(ft<.65){const h=ft<.4?1.8:1.2,col=ft<.4?pf:0x8a8c88,m=ft<.4?7:9,post=ft<.4?2.4:3;const a0=backX?rect.z0+.2:rect.x0+.2,a1=backX?rect.z1-.2:rect.x1-.2;
   side(a0,a1,backX,bk,h,col,post,m);for(const e of[a0,a1]){const lo=Math.min(bk,fr),hi=Math.max(bk,fr);if(L.garage&&Math.abs(e-(backX?L.garage.z:L.garage.x))<5)continue;side(lo,hi,!backX,e,h,col,post,m)}}
  if(Math.random()<.25){const fe=backX?(fx>0?rect.x1-.4:rect.x0+.4):(fz>0?rect.z1-.4:rect.z0+.4),a0=backX?rect.z0+.3:rect.x0+.3,a1=backX?rect.z1-.3:rect.x1-.3;
   let u=a0;const gaps=res.map(q=>backX?[q[1]-.2,q[3]+.2]:[q[0]-.2,q[2]+.2]).sort((p,q)=>p[0]-q[0]);for(const g of gaps){side(u,Math.min(a1,g[0]),backX,fe,.85,0xe2ded2,1.2,7);u=Math.max(u,g[1])}side(u,a1,backX,fe,.85,0xe2ded2,1.2,7)}
  // planting along the front of the house, lawn trees, the bins, the back yard
  for(let i=0;i<6;i++){const o=R(-alongH/2,alongH/2),x=b.x+fx*(deepH/2+.8)+Math.abs(fz)*o,z=b.z+fz*(deepH/2+.8)+Math.abs(fx)*o;if(free(x,z,.5))bush(x,z,R(.45,.8),{hedge:true})}
  let nt=Math.random()<.7?1:0;for(let i=0;i<12&&nt>0;i++){const x=b.x+fx*(deepH/2+L.set*R(.4,.8))+Math.abs(fz)*R(-alongH/2,alongH/2),z=b.z+fz*(deepH/2+L.set*R(.4,.8))+Math.abs(fx)*R(-alongH/2,alongH/2);if(free(x,z,2)){tree(x,z,R(.9,1.25),{yard:true});nt--}}
  nt=Math.floor(R(0,3));for(let i=0;i<14&&nt>0;i++){const x=R(rect.x0+2,rect.x1-2),z=R(rect.z0+2,rect.z1-2);if(((x-b.x)*fx+(z-b.z)*fz)<-deepH/2-2&&free(x,z,2.2)){tree(x,z,R(.9,1.3),{yard:true});res.push([x-2,z-2,x+2,z+2]);nt--}}
  {const x=b.x-tx*(alongH/2+.9),z=b.z-tz*(alongH/2+.9);if(free(x,z,.5))for(let j=0;j<2;j++)B3(x+fx*j*.8,.55,z+fz*j*.8,.6,1.05,.7,pick([0x2e4a32,0x3a3c3e,0x2a3a5a,0x1e1e20]),9)}
  const by=b.x-fx*(deepH/2+L.by*.45),bz=b.z-fz*(deepH/2+L.by*.45),t=Math.random();
  if(t<.2&&free(by,bz,2)){for(const o of[-1.6,1.6]){B3(by+Math.abs(fz)*o,1,bz+Math.abs(fx)*o,.08,2,.08,0x6a6a66,9)}B3(by,1.95,bz,Math.abs(fz)*3.2+.06,.03,Math.abs(fx)*3.2+.06,0x3a3a3a,9)}
  else if(t<.35&&free(by,bz,2)){for(let k=0;k<4;k++)F3(by+Math.abs(fz)*(k-1.5)*1.1,.06,bz+Math.abs(fx)*(k-1.5)*1.1,Math.abs(fz)?.7:3,.12,Math.abs(fx)?.7:3,0x5a4030,13)}
  else if(t<.45&&free(by,bz,2.5)){car(by,bz,ryOf(L.f)+R(-.4,.4),true,false)}
  else if(t<.6&&free(by,bz,1.5)){for(let j=0;j<6;j++)B3(by+R(-.6,.6),.15+j*.06,bz+R(-.4,.4),R(.5,.8),.12,.14,0x6a4a30,7,R(0,3))}
  if(Math.random()<.35)for(let i=0;i<4;i++){const x=R(rect.x0+1,rect.x1-1),z=R(rect.z0+1,rect.z1-1);if(free(x,z,.8))grass(x,z,1,{tall:true})}}

 function dressLand(){
  // landmarks and outbuildings
  for(const p of props)drawProp(p);
  // street furniture: lamps and benches downtown, utility poles and wires on the side streets, street trees, stop signs
  along(MAIN,24,(x,z,tx,tz,s)=>{for(const sd of[-1,1]){const o=MAIN.w/2+.6,px=x-tz*sd*o,pz=z+tx*sd*o;if(solid(px,pz,.4)||roads.some(r=>r!==MAIN&&near(r,px,pz)<r.w/2+1.5))continue;
   if(PROPS.ok){PROPS.add('lamp',px,groundY(px,pz)+.16,pz,R(0,6.28));LAMPS.push([px,pz]);addCol({x:px,z:pz,hw:.12,hd:.12})}else{
   GY=groundY(px,pz)+.16;B3(px,2.6,pz,.14,5.2,.14,0x2e2e2c,9);B3(px+tz*sd*.6,5.2,pz-tx*sd*.6,.6,.08,.6,0x2e2e2c,9);MID=18;B3(px+tz*sd*.8,5.1,pz-tx*sd*.8,.45,.14,.3,0xe8dcb0,18);LAMPS.push([px+tz*sd*.8,pz-tx*sd*.8]);GY=null;addCol({x:px,z:pz,hw:.12,hd:.12})}
   if(Math.random()<.4){const bx=x-tz*sd*(MAIN.w/2+2.2),bz=z+tx*sd*(MAIN.w/2+2.2);if(!solid(bx,bz,.6)){GY=groundY(bx,bz)+.16;const ry=Math.atan2(tx,tz)+Math.PI/2;B3(bx,.45,bz,1.6,.08,.45,0x4a3a2a,7,ry);B3(bx,.22,bz,1.4,.44,.4,0x2a2a2a,9,ry);GY=null}}
   if(Math.random()<.3){const bx=x+tx*3-tz*sd*(MAIN.w/2+.7),bz=z+tz*3+tx*sd*(MAIN.w/2+.7);if(!solid(bx,bz,.4)){if(PROPS.ok)PROPS.add('bin',bx,groundY(bx,bz)+.16,bz,R(0,6));else{GY=groundY(bx,bz)+.16;MID=9;sAdd(STAT,CYL,bx,GY+.45,bz,.55,.9,.55,0x3a4a3a);GY=null}addCol({x:bx,z:bz,hw:.3,hd:.3})}}}});
  for(const r of[CHURCH,MILL,ELM,OAK,PINECT]){let prev=null;along(r,36,(x,z,tx,tz)=>{const o=r.walk?r.w/2+r.walk.gap*.5:r.w/2+1,px=x+tz*o,pz=z-tx*o,ry=Math.atan2(tx,tz);
    if(solid(px,pz,.4)||roads.some(q=>q!==r&&near(q,px,pz)<q.edge+1)){prev=null;return}const g=groundY(px,pz);GY=g;B3(px,4.6,pz,.24,9.2,.24,0x5a4632,7);B3(px,8.5,pz,1.8,.12,.12,0x4a3a2a,7,ry);GY=null;addCol({x:px,z:pz,hw:.15,hd:.15});
    const tips=[-.8,.8].map(u=>[px+Math.cos(ry)*u,g+8.62,pz-Math.sin(ry)*u]);if(prev)for(let k=0;k<2;k++)sag(prev[k],tips[k],.5);prev=tips});
   if(r.walk)along(r,R(11,15),(x,z,tx,tz)=>{for(const sd of[-1,1]){if(Math.random()<.45)continue;const o=r.w/2+r.walk.gap*.5,px=x-tz*sd*o,pz=z+tx*sd*o;if(solid(px,pz,1.4)||roads.some(q=>q!==r&&near(q,px,pz)<q.edge+2))continue;tree(px,pz,R(1,1.3),{street:true})}})}
  for(const r of roads){if(r.k==='dirt'||r===MAIN||r===BULB)continue;for(const end of[0,r.len]){const p=at(r,end);if(!roads.some(q=>q!==r&&near(q,p.x,p.z)<q.w/2+1))continue;
    const vx=p.tx*(end?1:-1),vz=p.tz*(end?1:-1),bx=p.x-vx*(r.edge+.6)-vz*(r.w/2+.7),bz=p.z-vz*(r.edge+.6)+vx*(r.w/2+.7);
    if(!solid(bx,bz,.3)&&PROPS.add('stop',bx,groundY(bx,bz)+.1,bz,Math.atan2(-vx,-vz))){}else if(!solid(bx,bz,.3)){GY=groundY(bx,bz)+.1;B3(bx,1.2,bz,.07,2.4,.07,0x7a7a76,9);B3(bx,2.35,bz,.62,.62,.04,0x9a2a22,12,Math.atan2(p.tx,p.tz));GY=null}}}
  // traffic lights at the two junctions on Main
  if(PROPS.ok)for(const r of[CHURCH,MILL]){const p=at(r,0),sd=r===CHURCH?-1:1;for(const u of[-1,1]){const x=p.x+u*(r.w/2+1.2),z=p.z+sd*(MAIN.w/2+.9);if(!solid(x,z,.3)){PROPS.add('tlight',x,groundY(x,z)+.16,z,sd>0?Math.PI:0);addCol({x,z,hw:.15,hd:.15})}}}
  // parked cars along the curbs, some burnt out
  along(MAIN,7,(x,z,tx,tz)=>{for(const sd of[-1,1])if(Math.random()<.28){const o=MAIN.w/2-1.3,px=x-tz*sd*o,pz=z+tx*sd*o;if(!roads.some(q=>q!==MAIN&&near(q,px,pz)<q.w/2+3))car(px,pz,Math.atan2(tx,tz)+(sd>0?0:Math.PI),Math.random()<.15)}});
  for(const r of[CHURCH,MILL,ELM,OAK])along(r,9,(x,z,tx,tz)=>{for(const sd of[-1,1])if(Math.random()<.12){const o=r.w/2-1.1,px=x-tz*sd*o,pz=z+tx*sd*o;if(!roads.some(q=>q!==r&&near(q,px,pz)<q.w/2+4))car(px,pz,Math.atan2(tx,tz)+(sd>0?0:Math.PI),Math.random()<.1)}});
  // the back alley: dumpsters, pallets and trash
  along(ALLEY,8,(x,z)=>{if(Math.random()<.4)return;const sd=Math.random()<.5?-1:1,pz=z+sd*2.9;if(solid(x,pz,.8))return;if(Math.random()<.5){B3(x,.65,pz,1.9,1.3,1.1,pick([0x2e4a32,0x3a4a6a,0x4a3a2a]),9);addCol({x,z:pz,hw:1,hd:.6})}
   else for(let j=0;j<3;j++)B3(x+R(-.5,.5),.12+j*.15,pz+R(-.3,.3),1.2,.14,1,0x8a7458,7,R(-.2,.2))});
  // yards
  for(const L of lots)yard(L);
  // vacant lots in town gone to seed
  for(let i=0;i<400;i++){const x=R(10,180),z=R(-100,100);if(!TER.inTown(x,z)||clearOf(x,z)<1||TER.onPlot(x,z,1)||lotR.some(l=>x>l.x0&&x<l.x1&&z>l.z0&&z<l.z1)||solid(x,z,1))continue;
   const t=Math.random();if(t<.5)grass(x,z,1,{tall:true});else if(t<.62)bush(x,z,R(.6,1.2));else if(t<.66)tree(x,z,R(.9,1.3));else if(t<.7)rock(x,z,R(.4,.9))}

  // ---- country roads: power lines beside the highway, abandoned cars
  for(const r of[R9W,R9E]){let prev=null;along(r,34,(x,z,tx,tz)=>{const px=x-tz*(r.w/2+2.4),pz=z+tx*(r.w/2+2.4);if(TER.inTown(px,pz,-30)||Math.abs(px)>HALF+30||Math.abs(pz)>HALF+30||solid(px,pz,.5)&&Math.abs(px)<HALF-2&&Math.abs(pz)<HALF-2){prev=null;return}
    const g=groundY(px,pz),ry=Math.atan2(tx,tz);GY=g;B3(px,4.5,pz,.26,9,.26,0x5a4632,7);B3(px,8.4,pz,2.2,.14,.14,0x4a3a2a,7,ry);GY=null;addCol({x:px,z:pz,hw:.15,hd:.15});
    const tips=[-.9,0,.9].map(o=>[px+Math.cos(ry)*o,g+8.62,pz-Math.sin(ry)*o]);if(prev)for(let k=0;k<3;k++)sag(prev[k],tips[k],.9);prev=tips})}
  for(const r of roads){if(r.k!=='highway'&&r.k!=='dirt')continue;along(r,28,(x,z,tx,tz)=>{if(TER.inTown(x,z,8)||Math.random()<.6)return;const sd=Math.random()<.5?-1:1,o=Math.random()<.4?R(0,1.5):r.w/2+R(.8,2.2),px=x-tz*o*sd,pz=z+tx*o*sd;
    car(px,pz,Math.atan2(tx,tz)+R(-.5,.5)+(Math.random()<.5?Math.PI:0),Math.random()<.3,false,r.k==='highway')})}

  // ---- fields: rail fences, hay bales on the stubble, a scarecrow
  for(const f of TER.fields){const gate=Math.floor(R(0,4));
   [[f.x0,f.z0,f.x1,f.z0],[f.x1,f.z0,f.x1,f.z1],[f.x1,f.z1,f.x0,f.z1],[f.x0,f.z1,f.x0,f.z0]].forEach(([ax,az,bx,bz],si)=>{const L=Math.hypot(bx-ax,bz-az),n=Math.round(L/3.2);let pp=null;
    for(let i=0;i<=n;i++){const t=i/n,x=ax+(bx-ax)*t,z=az+(bz-az)*t;if(si===gate&&Math.abs(t-.5)<.06||TER.roadW(x,z)>.3||Math.abs(x)>HALF-3||Math.abs(z)>HALF-3){pp=null;continue}
     const g=groundY(x,z);MID=7;sAdd(STAT,BOX,x,g+.6,z,.14,1.2,.14,0x5a4632);if(pp)for(const y of[.55,1.0])slantBox(STAT,[pp[0],pp[1]+y,pp[2]],[x,g+y,z],.08,.1,0x6a5a40,7);pp=[x,g,z]}});
   if(f.crop===3)for(let i=0;i<14;i++){const x=R(f.x0+3,f.x1-3),z=R(f.z0+3,f.z1-3),g=groundY(x,z);MID=13;
    if(Math.random()<.6)sAdd(STAT,CYLZ,x,g+.7,z,1.4,1.4,1.3,0xb8a058,R(0,6));else sAdd(STAT,BOX,x,g+.4,z,1.2,.8,.8,0xb0a060,R(0,3));addCol({x,z,hw:.7,hd:.7})}
   if(Math.random()<.7){const x=R(f.x0+6,f.x1-6),z=R(f.z0+6,f.z1-6);GY=groundY(x,z);B3(x,1.1,z,.1,2.2,.1,0x5a4632,7);B3(x,1.7,z,1.6,.1,.1,0x5a4632,7);B3(x,1.65,z,.5,.6,.3,pick([0x6a4a3a,0x3a4a6a]),21);B3(x,2.2,z,.36,.36,.36,0xb8a060,13);GY=null}}

  // ---- the lake: a jetty at the end of the lane, reeds round the shore, a rowboat
  {const Lk=TER.lake,end=LANE.pts[LANE.pts.length-1];let dx=Lk.x-end[0],dz=Lk.z-end[1];const dl=Math.hypot(dx,dz);dx/=dl;dz/=dl;
   let s=0;while(s<60&&!TER.wet(end[0]+dx*s,end[1]+dz*s))s+=.5;const sx=end[0]+dx*(s-3),sz=end[1]+dz*(s-3),ry=Math.atan2(dx,dz),y=Lk.lvl+.55;
   for(let k=0;k<12;k++){const x=sx+dx*k*1.1,z=sz+dz*k*1.1;MID=7;sAdd(STAT,BOX,x,y,z,2.2,.1,1,pick([0x7a5e40,0x6a5038,0x8a6a48]),ry);if(k%3===0)for(const o of[-1,1])sAdd(STAT,BOX,x+dz*o,y-.9,z-dx*o,.16,2,.16,0x4a3a2a)}
   const bx=sx+dx*8+dz*3,bz=sz+dz*8-dx*3;MID=7;sAdd(STAT,BOX,bx,Lk.lvl+.15,bz,1.2,.35,3.2,0x5a6a4a,ry+.6);sAdd(STAT,BOX,bx,Lk.lvl+.3,bz,.9,.06,2.9,0x7a5e40,ry+.6);
   for(let i=0;i<500;i++){const a=R(0,6.28),q=R(.7,1.3),x=Lk.x+Math.cos(a)*Lk.rx*q,z=Lk.z+Math.sin(a)*Lk.rz*q,h=groundY(x,z);if(h<Lk.lvl-.45||h>Lk.lvl+.35||Math.hypot(x-sx,z-sz)<5)continue;grass(x,z,1,{reed:true,y:Math.max(h,Lk.lvl-.2)})}}

  // ---- the countryside: forests, lone trees, bushes, rocks and long grass
  let nt=0;for(let x=-HALF-50;x<HALF+50;x+=8)for(let z=-HALF-50;z<HALF+50;z+=8){const px=x+R(-3.5,3.5),pz=z+R(-3.5,3.5),d=TER.forest(px,pz),inside=Math.abs(px)<HALF-2&&Math.abs(pz)<HALF-2;
   if(d<=0||Math.random()>d*(inside?.62:.35))continue;if(inside&&solid(px,pz,1.6))continue;
   tree(px,pz,R(.95,1.4),{forest:true,far:!inside,pine:.25+.5*TER.fbm(px/50,pz/50,2)+Math.min(.3,groundY(px,pz)*.02)});nt++;
   if(Math.random()<.35)bush(px+R(-3,3),pz+R(-3,3),R(.5,1),{forest:true})}
  for(let i=0;i<70;i++){const x=R(-HALF+5,HALF-5),z=R(-HALF+5,HALF-5);if(TER.inTown(x,z,4)||TER.roadW(x,z)>.05||TER.inField(x,z,3)||TER.onPad(x,z)||solid(x,z,2.4)||houseAt(x,z))continue;tree(x,z,R(1,1.4));nt++}
  for(let i=0;i<260;i++){const x=R(-HALF+5,HALF-5),z=R(-HALF+5,HALF-5);if(TER.inTown(x,z,-2)||TER.roadW(x,z)>.05||TER.inField(x,z)||solid(x,z,.8)||houseAt(x,z))continue;
   const t=Math.random();if(t<.4)bush(x,z,R(.5,1.1));else if(t<.55)rock(x,z,R(.5,1.8));else grass(x,z,1,{tall:true})}
  for(const f of TER.fields)for(let i=0;i<10;i++){const t=Math.random(),sd=Math.floor(R(0,4)),x=sd===0?f.x0-1.5:sd===1?f.x1+1.5:f.x0+(f.x1-f.x0)*t,z=sd===2?f.z0-1.5:sd===3?f.z1+1.5:f.z0+(f.z1-f.z0)*t;if(!solid(x,z,.8)&&TER.roadW(x,z)<.1)bush(x,z,R(.6,1.1))}
  FLORA.finish();PROPS.finish();MID=0;LAYOUT.trees=nt}
 return{townPlan,dressLand,lots,bldgs,props,roads,near,at,trees:0}})();
