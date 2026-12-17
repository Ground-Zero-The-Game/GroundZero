'use strict';
/* ================= layout: the town plan and the countryside ================= */
// Both run while voxels.js loads. LAYOUT.townPlan() places every building (before rooms get furnished);
// LAYOUT.dressLand() adds everything outdoors: sidewalks, yards, street furniture, power lines, forests, fields,
// cars and the lake shore. Outdoor props stand on groundY (terrain.js). Buildings only go on flat ground at y=0.
const LAYOUT=(()=>{
 const lots=[];let GY=null;
 const gy=(x,z)=>GY!==null?GY:groundY(x,z);
 const B3=(x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(STAT,BOX,x,y+gy(x,z),z,w,h,d,col,ry||0)};
 const F3=(x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(FLAT,BOX,x,y+gy(x,z),z,w,h,d,col,ry||0)};
 const wire=(a,b,th,col)=>{const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2],L=Math.hypot(dx,dy,dz);D3.position.set((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2);
  D3.rotation.set(-Math.atan2(dy,Math.hypot(dx,dz)),Math.atan2(dx,dz),0,'YXZ');D3.scale.set(th,th,L);D3.updateMatrix();STAT.push([BOX,D3.matrix.clone(),col,-1,9]);D3.rotation.set(0,0,0,'XYZ')};
 const shuffle=a=>{for(let i=a.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a};

 /* ---- the town: Main Street (east-west) crossed by Elm and Oak; shops and an apartment block downtown, houses around.
    Streets match TER.roads. A frontage is one side of a street: side says where the street lies from the lot. ---- */
 const SW=2.6,MAINZ=-5,ELM=50,OAK=100;
 function townPlan(){
  const shops=shuffle(['grocery','pharmacy','gunshop','hardware','apartment','grocery']);
  const front=(side,fixed,a,b,depth,kindAt)=>{let u=a+R(0,2);
   while(u<b){const kind=kindAt(u),mi=pick(KMODEL[kind]),[W,D]=mdim(mi,side),ns=side==='N'||side==='S',along=ns?W:D,deep=ns?D:W;
    if(u+along>b){if(kind!=='house'&&kind!=='warehouse')shops.unshift(kind);break}
    const set=kind==='house'?R(4,5.5):R(.5,1.2);if(set+deep>depth){u+=2;continue}
    const sg=side==='S'||side==='E'?-1:1,cu=u+along/2,cd=fixed+sg*(set+deep/2);
    const B=ns?placeBuilding(mi,kind,cu,cd,side):placeBuilding(mi,kind,cd,cu,side);
    const gap=kind==='house'?R(2.6,4.6):R(.4,1.6),l0=u-Math.min(gap,3)/2,l1=u+along+gap/2,d0=fixed,d1=fixed+sg*depth;
    lots.push({B,kind,side,ns,sg,fixed,u0:l0,u1:Math.min(b,l1),d0,d1,
     x0:ns?l0:Math.min(d0,d1),x1:ns?Math.min(b,l1):Math.max(d0,d1),z0:ns?Math.min(d0,d1):l0,z1:ns?Math.max(d0,d1):Math.min(b,l1)});
    u+=along+gap}};
  const MR=[[15,ELM-4-SW-1],[ELM+4+SW+1,OAK-4-SW-1],[OAK+4+SW+1,135]],dt=u=>u>ELM&&u<OAK;
  const nF=MAINZ-5-SW,sF=MAINZ+5+SW;
  MR.forEach(([a,b],i)=>{front('S',nF,a,b,24,u=>i===1&&shops.length?shops.shift():'house');
   front('N',sF,a,b,24,u=>i===1&&shops.length?shops.shift():i===2&&u<OAK+12&&!lots.some(l=>l.kind==='warehouse')?'warehouse':'house')});
  for(const c of[ELM,OAK]){for(const[a,b]of[[-76,nF-24-2],[sF+24+2,66]]){front('E',c-4-SW,a,b,22,()=>'house');front('W',c+4+SW,a,b,22,()=>'house')}}
  // outlying homes: a farmhouse by the fields and a cabin on the lake (both on flat pads in terrain.js)
  for(const p of TER.pads)if(p.k){const mi=p.k==='cabin'?0:pick([1,2]),[W,D]=mdim(mi,p.fs);const B=placeBuilding(mi,'house',p.x,p.z,p.fs);
   lots.push({B,kind:'house',side:p.fs,farm:true,x0:p.x-W/2-6,x1:p.x+W/2+6,z0:p.z-D/2-6,z1:p.z+D/2+6})}}

 /* ---- plants ---- */
 const LEAF=[[0x3e5a24,0x4f6a2c,0x5e7430,0x6e8236],[0x46622a,0x56702e,0x66803a,0x7a8a3a],[0x56582a,0x6a6a2a,0x7a7230,0x8a7a34],[0x34502a,0x3e5a2a,0x4a6a30,0x587838],[0x6a4a24,0x7a5a2a,0x8a6a30,0x5a5a28]];
 // lite trees (for forests) use fewer, coarser leaf clumps; pine is the chance of a conifer
 const PINEL=(()=>{const g=new THREE.ConeGeometry(1,1,8,1).toNonIndexed(),p=g.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),r=Math.hypot(x,z);if(r<1e-4)continue;const k=Math.round(Math.atan2(z,x)/(Math.PI*2)*8+8)%2?.8:1;p.setXYZ(i,x*k,p.getY(i),z*k)}return smoothN(g)})();
 const tree=(X,Z,sc,tall,lite,pine)=>{const g=groundY(X,Z),kind=Math.random(),h=tall?R(3.6,4.5):R(2.3,3.4)*sc,tw=R(.34,.46)*sc,isPine=pine!==undefined?Math.random()<pine:kind>=.66&&kind<.88;
  MID=7;sAdd(STAT,CYL,X,g+h/2-.1,Z,tw,h+.2,tw,0x4a3826);sAdd(STAT,CYL,X,g+.25,Z,tw*1.5,.5,tw*1.5,0x46352a);addCol({x:X,z:Z,hw:.25,hd:.25});
  if(!isPine&&(lite||kind<.66)){const pal=Math.random()<.12?LEAF[4]:pick(LEAF.slice(0,4)),r=R(1.7,2.5)*sc,ry=r*R(.7,.88),cy=g+h+ry*.45;
   if(!lite)for(let j=0;j<3;j++){const a=R(0,6.28),l=R(.9,1.4)*sc;slantBox(STAT,[X,g+h-.6,Z],[X+Math.cos(a)*l,g+h+.5+R(0,.5),Z+Math.sin(a)*l],.14*sc,.14*sc,0x4a3826,7);STAT[STAT.length-1][0]=CYLZ}
   MID=10;sAdd(STAT,BLOB[lite?2+Math.floor(R(0,4)):Math.floor(R(0,2))],X,cy,Z,r*.82,ry*.85,r*.82,pal[1],R(0,6));
   const nb=lite?2+Math.floor(R(0,2)):3+Math.floor(R(0,3));for(let k=0;k<nb;k++){const a=k/nb*6.28+R(-.4,.4),d=r*R(.42,.62),s2=r*R(.42,.6);
    sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+Math.cos(a)*d,cy+R(-.35,.45)*ry,Z+Math.sin(a)*d,s2,s2*R(.75,.95),s2,pal[Math.floor(R(0,4))],R(0,6))}
   if(!lite)sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+R(-.3,.3),cy+ry*.55,Z+R(-.3,.3),r*.5,ry*.5,r*.5,pal[3],R(0,6))}
  else if(isPine){const c=pick([[0x24402a,0x2e4a2c,0x34502e],[0x2a4630,0x345234,0x283e2a]]),T=lite?3+Math.floor(R(0,2)):4+Math.floor(R(0,2)),s2=lite?sc*1.15:sc;MID=10;
   const PG=lite?PINEL:PINE;for(let j=0;j<T;j++){const rr=(2.3-j*.5)*s2,y=g+h*.45+j*1.05*s2;sAdd(STAT,PG,X,y+.75*s2,Z,rr,1.5*s2,rr,c[j%3],R(0,6))}
   sAdd(STAT,PG,X,g+h*.45+T*1.05*s2+.5,Z,.5*s2,1.1*s2,.5*s2,c[1])}
  else{for(let j=0;j<4;j++){const a=R(0,6.28),l=R(.8,1.8),y=g+h-R(0,1.2);slantBox(STAT,[X,y-.3,Z],[X+Math.cos(a)*l,y+R(.2,.8),Z+Math.sin(a)*l],.12,.12,0x3e3024,7);STAT[STAT.length-1][0]=CYLZ}}};
 const bush=(X,Z,r,pal)=>{pal=pal||pick(LEAF.slice(0,4));MID=10;const n=2+Math.floor(R(0,3)),g=groundY(X,Z);
  for(let k=0;k<n;k++){const a=R(0,6.28),d=k?r*R(.3,.55):0,s2=r*(k?R(.5,.75):R(.75,.9));sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+Math.cos(a)*d,g+s2*.62,Z+Math.sin(a)*d,s2,s2*R(.7,.85),s2,pal[Math.min(3,k+Math.floor(R(0,2)))],R(0,6))}};
 const weeds=(X,Z,n,pal)=>{GY=groundY(X,Z);for(let i=0;i<n;i++){const h=R(.25,.8);B3(X+R(-.7,.7),.1+h/2,Z+R(-.7,.7),R(.08,.16),h,R(.08,.16),pick(pal||[0x5a6a2a,0x6a6a2e,0x7a7438,0x4a5a26,0x8a7a40]),10)}GY=null};
 const rock=(X,Z,s)=>{const g=groundY(X,Z);MID=13;sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X,g+s*.25,Z,s,s*R(.5,.8),s*R(.7,1),pick([0x7a766c,0x6a665e,0x8a8478,0x5e5a52]),R(0,6));if(s>1.2)addCol({x:X,z:Z,hw:s*.6,hd:s*.6})};

 /* ---- cars ---- */
 const CARC=[0x8a3a2a,0x3a5a7a,0x9a8a5a,0x4a5a3a,0x6a2e2e,0xb8b4a8,0x2a2a2c,0xd8d4cc,0x5a6a7a,0x7a5a3a,0x9aa0a4,0x3a4a6a];
 const car=(x,z,ry,burnt)=>{if(blocked(x,z,3)||solid(x,z,1.15)||houseAt(x,z))return false;const c=Math.cos(ry),s=Math.sin(ry),k=Math.floor(R(0,5)),L=k===1?3.9:k===4?4.9:4.5,W=1.85;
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

 /* ---- walking a road: a point and heading at distance t, offset sideways by o ---- */
 const along=(r,step,fn)=>{const P=r.pts;let acc=0,next=step*.5;for(let i=0;i<P.length-1;i++){const a=P[i],b=P[i+1],l=Math.hypot(b[0]-a[0],b[1]-a[1]);
   while(next<=acc+l){const f=(next-acc)/l,tx=(b[0]-a[0])/l,tz=(b[1]-a[1])/l;fn(a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f,tx,tz,next);next+=step}acc+=l}};

 function dressLand(){
  const streetsR=TER.roads.filter(r=>r.k==='street'),country=TER.roads.filter(r=>r.k!=='street');
  const nearStreet=(x,z,m)=>streetsR.some(r=>{const[a,b]=[r.pts[0],r.pts[r.pts.length-1]],h=a[1]===b[1];return h?Math.abs(z-a[1])<r.w/2+m&&x>a[0]-m&&x<b[0]+m:Math.abs(x-a[0])<r.w/2+m&&z>a[1]-m&&z<b[1]+m});
  // ---- sidewalks and curbs along the town streets, broken at the crossings
  const cross=[ELM,OAK];
  for(const r of streetsR){const[a,b]=[r.pts[0],r.pts[r.pts.length-1]],h=a[1]===b[1],c=h?a[1]:a[0],lo=h?a[0]:a[1],hi=h?b[0]:b[1];
   const cuts=h?cross.map(x=>[x-4-SW,x+4+SW]):[[MAINZ-5-SW,MAINZ+5+SW]];
   for(const sd of[-1,1]){let u=lo;const off=c+sd*(r.w/2+SW/2);const seg=(u0,u1)=>{if(u1-u0<.5)return;const m=(u0+u1)/2,l=u1-u0;
     F3(h?m:off,.07,h?off:m,h?l:SW,.14,h?SW:l,0x8e8a80,4);F3(h?m:c+sd*(r.w/2+.08),.09,h?c+sd*(r.w/2+.08):m,h?l:.16,.18,h?.16:l,0xa8a49a,4)};
    for(const[k0,k1]of cuts){if(k1<lo||k0>hi)continue;seg(u,Math.max(u,k0));u=Math.max(u,k1)}seg(u,hi)}}
  // painted lines: a double yellow down Main Street, dashes on Elm and Oak, crosswalks at the crossings
  MID=12;for(let x=15;x<135;x+=1){if(cross.some(c=>Math.abs(x-c)<8))continue;for(const o of[-.14,.14])sAdd(STAT,BOX,x+.5,.065,MAINZ+o,1,.03,.1,0xc9a23a)}
  for(const c of cross)for(let z=-75;z<65;z+=5){if(Math.abs(z-MAINZ)<9)continue;sAdd(STAT,BOX,c,.065,z+1.2,.12,.03,2.4,0xd8d2c0)}
  for(const c of cross)for(const[dx,dz,hz]of[[0,-8.2,1],[0,8.2,1],[-6.6,0,0],[6.6,0,0]])for(let q=-3.2;q<=3.2;q+=1.6)sAdd(STAT,BOX,c+dx+(hz?q:0),.065,MAINZ+dz+(hz?0:q),hz?.7:2.2,.03,hz?2.2:.7,0xd8d2c0);
  // streetlights, alternating sides
  let side=1;for(const r of streetsR){const[a,b]=[r.pts[0],r.pts[r.pts.length-1]],h=a[1]===b[1];
   for(let t=(h?a[0]:a[1])+8;t<(h?b[0]:b[1])-4;t+=21){side=-side;const c=h?a[1]:a[0],o=c+side*(r.w/2+.5),x=h?t:o,z=h?o:t;if(solid(x,z,.6)||cross.some(k=>h?Math.abs(t-k)<7:false)||(!h&&Math.abs(t-MAINZ)<8))continue;
    MID=9;sAdd(STAT,BOX,x,2.7,z,.16,5.4,.16,0x2e2e2c);const ax=h?0:-side*.7,az=h?-side*.7:0;sAdd(STAT,BOX,x+ax/2,5.35,z+az/2,h?.1:1.4,.1,h?1.4:.1,0x2e2e2c);
    MID=18;sAdd(STAT,BOX,x+ax,5.22,z+az,.5,.12,.32,0xe8dcb0);LAMPS.push([x+ax,z+az]);MID=9;addCol({x,z,hw:.15,hd:.15})}}
  // stop signs and hydrants at the crossings
  for(const c of cross){for(const[sx,sz]of[[1,1],[-1,-1]]){const x=c+sx*(4+.5),z=MAINZ+sz*(5+.5);if(!solid(x,z,.5)){B3(x,1.2,z,.07,2.4,.07,0x7a7a76,9);B3(x,2.35,z,.62,.62,.05,0x9a2a22,12,sx>0?0:Math.PI)}}
   const x=c-(4+.7),z=MAINZ+(5+1.2);if(!solid(x,z,.5)){B3(x,.42,z,.24,.55,.24,pick([0xa82a1e,0xc8a020]),9);B3(x,.74,z,.3,.1,.3,0x6a6a66,9)}}

  // ---- yards: a path to the street, a driveway and car, a front fence or hedge, privacy fences, bushes, bins, trees
  for(const lt of lots){if(lt.kind!=='house')continue;const B=lt.B,{x0,x1,z0,z1}=lt;const res=[];
   const free=(x,z,r)=>!solid(x,z,r)&&!houseAt(x,z)&&!res.some(q=>x>q[0]-r&&x<q[2]+r&&z>q[1]-r&&z<q[3]+r)&&x>x0+r&&x<x1-r&&z>z0+r&&z<z1-r;
   if(lt.farm){for(let i=0;i<6;i++){const a=R(0,6.28),d=R(9,14),x=B.x+Math.cos(a)*d,z=B.z+Math.sin(a)*d;if(!solid(x,z,2.4))tree(x,z,R(.9,1.2))}
    for(let i=0;i<5;i++){const x=B.x+R(-B.hw-4,B.hw+4),z=B.z+R(-B.hd-4,B.hd+4);if(!solid(x,z,.8)&&!houseAt(x,z))bush(x,z,R(.5,.9))}continue}
   const ns=lt.ns,sg=lt.sg,edge=lt.fixed;   // the street edge of the lot is at 'edge' along the depth axis
   const fd=doors.filter(d=>d.B===B&&d.ext&&d.lv===0&&d.w<1.5);
   const W=(u,v)=>ns?[u,v]:[v,u];          // (along, depth) to (x,z)
   // path from each street-facing door to the sidewalk
   for(const d of fd){const du=ns?d.x:d.z,dv=ns?d.z:d.x,bc=ns?B.z:B.x;if((edge-bc)*(dv-bc)<=0)continue;const a=Math.min(dv,edge),b=Math.max(dv,edge);
    const[px,pz]=W(du,(a+b)/2);F3(px,.06,pz,ns?1.1:b-a,.03,ns?b-a:1.1,0x9a968c,4);res.push(ns?[du-.6,a,du+.6,b]:[a,du-.6,b,du+.6])}
   // driveway beside the house, with a car on it
   const hu=ns?B.x:B.z,hh=ns?B.hw:B.hd,bc=ns?B.z:B.x,bd=ns?B.hd:B.hw,dsd=Math.random()<.5?-1:1,du=hu+dsd*(hh+2),u0=ns?x0:z0,u1=ns?x1:z1;
   if(Math.random()<.6&&du>u0+1.8&&du<u1-1.8){const far=bc+(edge>bc?-1:1)*bd*.3,a=Math.min(far,edge),b=Math.max(far,edge);const[px,pz]=W(du,(a+b)/2);
    F3(px,.055,pz,ns?3:b-a,.02,ns?b-a:3,0x8e8a80,4);res.push(ns?[du-1.6,a,du+1.6,b]:[a,du-1.6,b,du+1.6]);
    if(Math.random()<.6){const[cx,cz]=W(du,(a+b)/2+(edge>bc?1:-1)*R(0,1));car(cx,cz,ns?0:Math.PI/2,Math.random()<.08)}}
   // front fence or hedge along the sidewalk, with gaps for the path and the driveway
   const ft=Math.random(),fc=ft<.3?0xe2ded2:pick([0x8a7458,0x7a6650,0x9a8a70]),hp=pick(LEAF.slice(0,4)),fv=edge+(edge>bc?-.3:.3);
   const run=(a,b)=>{if(b-a<.6)return;const m=(a+b)/2,l=b-a,[mx,mz]=W(m,fv);
    if(ft<.5){B3(mx,.62,mz,ns?l:.07,.9,ns?.07:l,fc,7);for(let p=a;p<=b;p+=2.2){const[qx,qz]=W(p,fv);B3(qx,.66,qz,.12,1.0,.12,fc,7)}}
    else if(ft<.8)for(let p=a;p<b-.2;p+=1.1){const w=Math.min(1.15,b-p),h2=R(.85,1.1),[qx,qz]=W(p+w/2,fv);B3(qx,.1+h2/2,qz,ns?w:.8,h2,ns?.8:w,pick(hp),10)}};
   {let u=u0+.3;const gaps=res.map(q=>ns?[q[0]-.3,q[2]+.3]:[q[1]-.3,q[3]+.3]).sort((p,q)=>p[0]-q[0]);for(const g of gaps){run(u,Math.min(u1-.3,g[0]));u=Math.max(u,g[1])}run(u,u1-.3)}
   // privacy fence across the back of the lot and down one side (blocks people)
   const pf=pick([0x8a7458,0x7a6650,0x6a5a48,0x9a8a70]),back=lt.d1+(edge>bc?.2:-.2);
   const fence=(ua,ub,v,alongU)=>{const m=(ua+ub)/2,l=ub-ua;if(l<1)return;const[mx,mz]=alongU?W(m,v):W(v,m),hz=ns===alongU;
    B3(mx,1.05,mz,hz?l:.08,1.8,hz?.08:l,pf,7);for(let p=ua;p<ub;p+=3.4){const[qx,qz]=alongU?W(p,v):W(v,p);B3(qx,1.0,qz,.14,1.9,.14,pf,7)}addCol({x:mx,z:mz,hw:hz?l/2:.1,hd:hz?.1:l/2,h:1.8})};
   if(Math.random()<.8)fence(u0+.2,u1-.2,back,true);
   if(Math.random()<.7){const a=Math.min(edge,back)+(edge<back?3:0),b=Math.max(edge,back)-(edge>back?3:0);fence(a,b,u0+.1,false)}
   // bushes along the house, a mailbox, bins and yard trees
   for(let i=0;i<5;i++){const sd=Math.random()<.5,x=sd?B.x+R(-B.hw,B.hw):B.x+(Math.random()<.5?-1:1)*(B.hw+.9),z=sd?B.z+(Math.random()<.5?-1:1)*(B.hd+.9):B.z+R(-B.hd,B.hd);if(free(x,z,.7))bush(x,z,R(.5,.9))}
   if(fd.length){const d=fd[0],[mx,mz]=W((ns?d.x:d.z)+1.4,edge+(edge>bc?-.8:.8));if(free(mx,mz,.3)){B3(mx,.7,mz,.08,1.1,.08,0x3a3a36,9);B3(mx,1.3,mz,.24,.26,.48,pick([0x2a2a2a,0x3a4a6a,0x6a2a24,0xb8b4aa]),9,ns?0:Math.PI/2)}}
   for(let i=0;i<2;i++){const[x,z]=W(hu-dsd*(hh+R(.6,1.4)),bc+R(-bd,bd));if(free(x,z,.5)){if(Math.random()<.75)B3(x,.6,z,.62,1.05,.7,pick([0x2e4a32,0x3a3c3e,0x2a3a5a,0x1e1e20]),9);else{B3(x,.4,z,.62,.7,1.05,pick([0x2e4a32,0x3a3c3e]),9);for(let j=0;j<4;j++)B3(x+R(-.8,.8),.2,z+R(-.8,.8),R(.25,.45),R(.2,.35),R(.25,.45),pick([0x1e2024,0x3a3a34,0xd8d0c0,0x6a5a40]),9,R(0,3))}}}
   let nt=Math.floor(R(1,4));for(let i=0;i<16&&nt>0;i++){const x=R(x0+2,x1-2),z=R(z0+2,z1-2);if(free(x,z,2.4)){tree(x,z,R(.85,1.15));res.push([x-2,z-2,x+2,z+2]);nt--}}}
  // downtown: litter, a burnt-out barricade and parked cars along the curbs
  for(let x=17;x<133;x+=R(9,16)){if(cross.some(c=>Math.abs(x-c)<9))continue;const sd=Math.random()<.5?-1:1;if(Math.random()<.5)car(x,MAINZ+sd*3.4,Math.PI/2+(sd>0?0:Math.PI),Math.random()<.15)}
  for(const c of cross)for(let z=-72;z<64;z+=R(10,18)){if(Math.abs(z-MAINZ)<10)continue;const sd=Math.random()<.5?-1:1;if(Math.random()<.4)car(c+sd*2.6,z,sd>0?0:Math.PI,Math.random()<.15)}
  {const x=OAK+R(-2,2),z=MAINZ+R(-3,3);for(let j=0;j<3;j++){const bx=x+R(-4,4),bz=z+R(-3,3);B3(bx,.55,bz,1.7,.22,.08,0xd86a2a,12,R(0,3));B3(bx,.3,bz,1.4,.6,.5,0x3a3a36,9,R(0,3))}
   for(let r=0;r<3;r++)for(let j=0;j<6;j++)B3(x-1.6+j*.55+(r%2)*.27,.25+r*.22,z+5,.52,.22,.32,0x9a8a6a,13)}
  for(let i=0;i<120;i++){const x=R(13,137),z=R(-77,67);if(!nearStreet(x,z,3)||houseAt(x,z)||solid(x,z,.8))continue;const t=Math.random();
   if(t<.35){const c=pick([0x7a746a,0x8a4a36,0x6a665e,0x9a968c]);for(let j=0;j<4+Math.floor(R(0,6));j++){const q=R(.15,.5);B3(x+R(-.9,.9),q/2,z+R(-.9,.9),q,q*R(.5,1),q*R(.7,1.2),c,13,R(0,3))}}
   else if(t<.7){for(let j=0;j<1+Math.floor(R(0,4));j++)B3(x+R(-.6,.6),.25,z+R(-.6,.6),.55,.5,.5,pick([0x1e2024,0x26282c,0x2e3a2e,0x3a3428]),9,R(0,3))}
   else if(t<.85){for(let j=0;j<5;j++)B3(x+R(-1.5,1.5),.02,z+R(-1.5,1.5),R(.15,.35),.02,R(.2,.35),pick([0xc8c0b0,0xa8a090,0x9a3a2a,0x5a6a8a]),12,R(0,3))}
   else weeds(x,z,8)}
  for(let i=0;i<10;i++){const x=R(15,135),z=MAINZ+(Math.random()<.5?-1:1)*R(6.5,7.4);if(houseAt(x,z)||solid(x,z,.8))continue;B3(x,.45,z,.6,.9,.6,0x4a3a2a,9);B3(x,.9,z,.66,.06,.66,0x3a2a20,9);flames(x,.92,z,.75);addCol({x,z,hw:.35,hd:.35})}

  // ---- country roads: centre dashes on the paved ones, power lines beside the highway, abandoned cars
  for(const r of country){if(r.k==='paved')along(r,6,(x,z,tx,tz)=>{if(TER.inTown(x,z,2))return;MID=12;sAdd(STAT,BOX,x,groundY(x,z)+.065,z,.12,.03,2.6,0xc9a23a,Math.atan2(tx,tz))});
   if(r.k==='paved'){let prev=null;along(r,32,(x,z,tx,tz)=>{const px=x-tz*(r.w/2+2.2),pz=z+tx*(r.w/2+2.2);if(TER.inTown(px,pz,4)||Math.abs(px)>HALF+30||Math.abs(pz)>HALF+30||solid(px,pz,.5)&&Math.abs(px)<HALF-2&&Math.abs(pz)<HALF-2){prev=null;return}
     const g=groundY(px,pz);GY=g;B3(px,4.5,pz,.26,9,.26,0x5a4632,7);const ry=Math.atan2(tx,tz);B3(px,8.4,pz,2.2,.14,.14,0x4a3a2a,7,ry);GY=null;addCol({x:px,z:pz,hw:.15,hd:.15});
     const tips=[-.9,0,.9].map(o=>[px+Math.cos(ry)*o,g+8.62,pz-Math.sin(ry)*o]);
     if(prev)for(let k=0;k<3;k++){let pa=prev[k];for(let i=1;i<=4;i++){const f=i/4,b=tips[k],pt=[pa===prev[k]?prev[k][0]+(b[0]-prev[k][0])*f:prev[k][0]+(b[0]-prev[k][0])*f,prev[k][1]+(b[1]-prev[k][1])*f-.9*4*f*(1-f),prev[k][2]+(b[2]-prev[k][2])*f];wire(pa,pt,.035,0x1a1a1a);pa=pt}}
     prev=tips})}
   along(r,26,(x,z,tx,tz)=>{if(TER.inTown(x,z,8)||Math.random()<.55)return;const sd=Math.random()<.5?-1:1,o=Math.random()<.4?R(0,1.5):r.w/2+R(.8,2.2),px=x-tz*o*sd,pz=z+tx*o*sd;
    car(px,pz,Math.atan2(tx,tz)+R(-.5,.5)+(Math.random()<.5?Math.PI:0),Math.random()<.3)})}

  // ---- fields: rail fences, hay bales on the stubble, a scarecrow
  for(const f of TER.fields){const posts=[];const gate=Math.floor(R(0,4));
   const sides=[[f.x0,f.z0,f.x1,f.z0],[f.x1,f.z0,f.x1,f.z1],[f.x1,f.z1,f.x0,f.z1],[f.x0,f.z1,f.x0,f.z0]];
   sides.forEach(([ax,az,bx,bz],si)=>{const L=Math.hypot(bx-ax,bz-az),n=Math.round(L/3.2);let pp=null;
    for(let i=0;i<=n;i++){const t=i/n,x=ax+(bx-ax)*t,z=az+(bz-az)*t;if(si===gate&&Math.abs(t-.5)<.06||TER.roadW(x,z)>.3||Math.abs(x)>HALF-3||Math.abs(z)>HALF-3){pp=null;continue}
     const g=groundY(x,z);MID=7;sAdd(STAT,BOX,x,g+.6,z,.14,1.2,.14,0x5a4632);
     if(pp)for(const y of[.55,1.0])slantBox(STAT,[pp[0],pp[1]+y,pp[2]],[x,g+y,z],.08,.1,0x6a5a40,7);pp=[x,g,z]}});
   if(f.crop===3)for(let i=0;i<14;i++){const x=R(f.x0+3,f.x1-3),z=R(f.z0+3,f.z1-3),g=groundY(x,z);MID=13;
    if(Math.random()<.6)sAdd(STAT,CYLZ,x,g+.7,z,1.4,1.4,1.3,0xb8a058,R(0,6));else sAdd(STAT,BOX,x,g+.4,z,1.2,.8,.8,0xb0a060,R(0,3));addCol({x,z,hw:.7,hd:.7})}
   if(Math.random()<.7){const x=R(f.x0+6,f.x1-6),z=R(f.z0+6,f.z1-6);GY=groundY(x,z);B3(x,1.1,z,.1,2.2,.1,0x5a4632,7);B3(x,1.7,z,1.6,.1,.1,0x5a4632,7);B3(x,1.65,z,.5,.6,.3,pick([0x6a4a3a,0x3a4a6a]),21);B3(x,2.2,z,.36,.36,.36,0xb8a060,13);GY=null}}

  // ---- the lake: a jetty at the end of the lane, reeds round the shore, a rowboat
  {const L=TER.lake,end=TER.roads[TER.roads.length-1].pts.slice(-1)[0];let dx=L.x-end[0],dz=L.z-end[1];const dl=Math.hypot(dx,dz);dx/=dl;dz/=dl;
   let s=0;while(s<60&&!TER.wet(end[0]+dx*s,end[1]+dz*s))s+=.5;const sx=end[0]+dx*(s-3),sz=end[1]+dz*(s-3),ry=Math.atan2(dx,dz),y=L.lvl+.55;
   for(let k=0;k<12;k++){const x=sx+dx*k*1.1,z=sz+dz*k*1.1;MID=7;sAdd(STAT,BOX,x,y,z,2.2,.1,1,pick([0x7a5e40,0x6a5038,0x8a6a48]),ry);
    if(k%3===0)for(const o of[-1,1])sAdd(STAT,BOX,x+dz*o,y-.9,z-dx*o,.16,2,.16,0x4a3a2a)}
   const bx=sx+dx*8+dz*3,bz=sz+dz*8-dx*3;MID=7;sAdd(STAT,BOX,bx,L.lvl+.15,bz,1.2,.35,3.2,0x5a6a4a,ry+.6);sAdd(STAT,BOX,bx,L.lvl+.3,bz,.9,.06,2.9,0x7a5e40,ry+.6);
   for(let i=0;i<500;i++){const a=R(0,6.28),q=R(.7,1.3),x=L.x+Math.cos(a)*L.rx*q,z=L.z+Math.sin(a)*L.rz*q,h=groundY(x,z);if(h<L.lvl-.45||h>L.lvl+.35||Math.hypot(x-sx,z-sz)<5)continue;
    MID=10;const g=Math.max(h,L.lvl-.2);for(let j=0;j<5;j++){const rh=R(.8,1.7);sAdd(STAT,BOX,x+R(-.5,.5),g+rh/2,z+R(-.5,.5),.05,rh,.05,pick([0x6a7a3a,0x7a7a44,0x5a6a30,0x8a7a4a]),R(0,3))}}}

  // ---- the countryside: forests, lone trees, bushes, rocks and long grass
  let nt=0;for(let x=-HALF-50;x<HALF+50;x+=8)for(let z=-HALF-50;z<HALF+50;z+=8){const px=x+R(-3.5,3.5),pz=z+R(-3.5,3.5),d=TER.forest(px,pz),inside=Math.abs(px)<HALF-2&&Math.abs(pz)<HALF-2;
   if(d<=0||Math.random()>d*(inside?.62:.35))continue;if(inside&&solid(px,pz,1.6))continue;
   tree(px,pz,R(.95,1.4),0,true,.25+.5*TER.fbm(px/50,pz/50,2)+Math.min(.3,groundY(px,pz)*.02));nt++;
   if(Math.random()<.35)bush(px+R(-3,3),pz+R(-3,3),R(.5,1),LEAF[3])}
  for(let i=0;i<70;i++){const x=R(-HALF+5,HALF-5),z=R(-HALF+5,HALF-5);if(TER.inTown(x,z,4)||TER.roadW(x,z)>.05||TER.inField(x,z,3)||TER.onPad(x,z)||solid(x,z,2.4)||houseAt(x,z))continue;tree(x,z,R(1,1.4));nt++}
  for(let i=0;i<260;i++){const x=R(-HALF+5,HALF-5),z=R(-HALF+5,HALF-5);if(TER.inTown(x,z,-2)||TER.roadW(x,z)>.05||TER.inField(x,z)||solid(x,z,.8)||houseAt(x,z))continue;
   const t=Math.random();if(t<.4)bush(x,z,R(.5,1.1));else if(t<.55)rock(x,z,R(.5,1.8));else weeds(x,z,10,TER.forest(x,z)>0?null:[0x8a8a44,0x9a8a4a,0x7a7a3a,0xa89a58])}
  // edges of the fields and forests get a border of shrubs
  for(const f of TER.fields)for(let i=0;i<10;i++){const t=Math.random(),sd=Math.floor(R(0,4)),x=sd===0?f.x0-1.5:sd===1?f.x1+1.5:f.x0+(f.x1-f.x0)*t,z=sd===2?f.z0-1.5:sd===3?f.z1+1.5:f.z0+(f.z1-f.z0)*t;if(!solid(x,z,.8)&&TER.roadW(x,z)<.1)bush(x,z,R(.6,1.1))}
  MID=0;LAYOUT.trees=nt}
 return{townPlan,dressLand,lots,trees:0}})();
