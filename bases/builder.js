'use strict';
/* ================= the base builder (RTS view) =================
 Unlocked once you have an outpost (takeover.js). Press B in the command view (or pick "Base builder"
 on the HQ's right-click menu) for the build bar: tabs of buildings, with what each costs and does.
 Pick one and a ghost follows the mouse, snapped to a 2 m grid that shows inside the build zone, a
 circle round the HQ (zoneR in bases.js). R turns it, left click places it, shift keeps placing,
 right click or Esc stops. Hover an existing house inside the zone with a convertible building and
 it becomes a conversion instead: dearer than building new, but it counts double (a med tent built
 new; a hospital in a house). Walls are dragged out and cut into 4 m pieces; a gate is one piece.
 Builders put everything up and haul the scrap, like any yard building.
 Some buildings are locked until researched at a research bench, where colonists with the
 Researcher job work (like Kenshi's research bench). */
const BUILD=(()=>{
 /* ---- data: new building types, the research job, the tech tree ---- */
 Object.assign(FT,{
  lab:{n:'Research bench',cost:22,work:30,col:0x6a6a5a,slots:2,job:'research',d:'Researchers here unlock new buildings and walls'},
  wall:{n:'Wall',cost:3,work:5,col:0x7a5a3a,d:'A 4 m wall piece. Zombies must break it; your people pass'},
  gate:{n:'Gate',cost:8,work:8,col:0x5a4230,d:'A 4 m gate in a wall'},
  trench:{n:'Trench',cost:1,work:8,col:0x4a3a28,d:'Dug by builders along the line you draw'},
  bags:{n:'Sandbags',cost:2,work:3,col:0xb09a70,d:'Draw a line of sandbags: it follows the ground and breaks round buildings. Low cover; zombies must break it'},
  bridge:{n:'Rooftop bridge',cost:10,work:12,col:0x7a5a3a,d:'Drag from one of your buildings to the one next to it: a plank bridge from roof to roof'},
  wtower:{n:'Wall tower',cost:12,work:14,col:0x6a6a5a,d:'A tower on the wall line'},
  mortar:{n:'Mortar pit',cost:12,work:12,col:0x3a3e3a,d:'A mortar in a sandbag pit'},
  mgpit:{n:'MG pit',cost:10,work:10,col:0x2a2a28,d:'A machine gun in a sandbag pit'},
  bunker:{n:'Bunker',cost:14,work:16,col:0x5a4230,d:'A roofed bunker'},
  radio:{n:'Radio tower',cost:40,work:45,col:0x8a8a84,d:'Broadcasts day and night: survivors who hear it walk in and join. The signal sometimes draws a horde'}});
 FT.infirmary.n='Med tent';
 JOBS.research='Researcher';STATION.research='lab';
 const RS={
  metal:{n:'Metalworking',pts:.5,d:'Blacksmith and scrap-metal walls'},
  medicine:{n:'Field medicine',pts:.5,d:'Turn a house into a hospital'},
  drills:{n:'Military drills',pts:.75,req:'metal',d:'Barracks'},
  masonry:{n:'Masonry',pts:.75,req:'metal',d:'Cinder-block walls'},
  fortif:{n:'Field fortification',pts:1,req:'masonry',d:'HESCO barriers'},
  concrete:{n:'Precast concrete',pts:1.5,req:'fortif',d:'Concrete T-walls'},
  radio:{n:'Radio broadcasting',pts:1,d:'Radio tower: survivors hear it and come'}};
 const R={done:new Set(),cur:null,prog:{}};
 /* sandbag build styles, after real field fortifications. Draw a line; the style decides what is built
    along it: h height, th thickness (m), c scrap per 2 m piece. */
 const BAGS={
  low:{n:'Low sandbag wall',h:.5,th:.45,c:1,d:'Knee-high, one bag thick. Trips zombies, cover for prone shooters'},
  brw:{n:'Breastwork',h:1.3,th:.9,c:3,d:'Chest-high, two bags thick: fire over it standing'},
  rev:{n:'Revetment',h:1.9,th:1.2,c:5,d:'Head-high, three bags thick. Shields a building, gun or path'},
  port:{n:'Breastwork, firing ports',h:1.3,th:.9,c:3,gap:3,d:'A breastwork with a gap every few metres to shoot through'},
  pos:{n:'Fighting position',h:1.3,th:.9,c:3,arms:2.2,d:'Draw the front: it wraps round at both ends into a U, open at the back'},
  nest:{n:'MG nest',h:1.3,th:.9,c:3,ring:true,d:'Draw across it: a horseshoe round that line, open toward your HQ'},
  bays:{n:'Breastwork with fire bays',h:1.3,th:.9,c:3,bay:1.4,d:'Bays stepped forward every few metres, with short walls between: shoot from the bays'},
  pit:{n:'Mortar pit',h:1.0,th:.9,c:3,pit:true,d:'Draw across it: a closed ring round that line with a narrow way in at the back'},
  bunk:{n:'Sandbag bunker',h:1.9,th:1.2,c:5,bunk:3,d:'Your line is the front: a closed box 3 m deep, with a firing slit in front and a door at the back'},
  chic:{n:'Checkpoint chicane',h:1.3,th:.9,c:3,chic:3.2,d:'Draw along the road: short walls alternate left and right, so anything coming through has to weave'},
  dbl:{n:'Covered walkway',h:1.6,th:.9,c:5,dbl:1.4,d:'Two walls either side of your line: a protected path between buildings or positions'}};
 /* trench types (Defilade-style): draw a line and builders dig it, following the ground. w: width of the cut,
    par: parapet (spoil piled in front, away from the HQ), pad: parados (spoil behind), c: scrap per 2 m (timber
    revetting). h/th size the placement ghost. People in a trench are in cover (inTrench, a hook for combat);
    zombies wade through it at under half speed. */
 const TRN={
  fire:{n:'Fire trench',dep:1.8,w:1.0,par:.55,pad:.3,c:1,h:.35,th:2.6,d:'Chest-deep, spoil piled into a parapet in front. Fight from it'},
  bays:{n:'Fire trench with bays',dep:1.8,w:1.0,par:.55,pad:.3,c:1,h:.35,th:2.6,bay:1.8,d:'Bays stepped forward with traverses between, so one burst or shell cannot sweep the line'},
  comm:{n:'Communication trench',dep:1.7,w:.8,par:.25,pad:.25,c:1,h:.25,th:2.0,d:'Narrow, low spoil both sides. Links positions so people move under cover'},
  fox:{n:'Foxhole',dep:1.5,w:1.2,par:.5,pad:.3,c:1,h:.35,th:2.6,fox:true,d:'Click, or drag to aim it: a two-man hole facing away from the HQ'}};
 const sty=it=>it.k==='trench'?TRN[it.sty]:BAGS[it.sty];
 /* trench emplacements: hover near a trench and one snaps out in front of it (away from the HQ), with a short
    communication trench back to the line. off: how far out its centre sits; R: ring radius (pits) or half size
    (bunker); bh/bth: sandbag height and thickness; cov: radius that counts as cover (inTrench). The centre piece
    (mortar, gun, bunker roof) is a placeholder model in buildings.js under the same key. */
 const EMP={
  mortar:{n:'Mortar pit',off:3.0,r:1.4,dep:1.3,lip:1.95,bh:.55,bth:.6,gap:1.2,d:'A round pit dug in front of the trench, lined with boards and ringed with sandbags, with a mortar in it'},
  mgpit:{n:'MG pit',off:2.3,r:1.0,dep:1.1,lip:1.45,bh:.5,bth:.6,front:true,d:'A small pit pushed out in front of the trench; the gun rests on sandbags at the lip'},
  bunker:{n:'Bunker',off:3.0,hw:1.5,hd:1.2,dep:2.0,d:'A dugout: a boarded pit under a log roof buried in earth, with a firing slit, entered from the trench'}};
 const WNEED=[null,null,'metal','masonry','fortif','concrete'];
 const CATS=['Living','Production','Medical','Defense','Tech','Trenches'];
 const ITEMS=[{k:'beds',c:0},{k:'storage',c:0},{k:'barracks',c:0,need:'drills'},
  {k:'garden',c:1},{k:'well',c:1},{k:'workshop',c:1},{k:'blacksmith',c:1,need:'metal'},
  {k:'infirmary',c:2,convNeed:'medicine',convN:'Hospital'},
  {k:'tower',c:3},...[1,2,3,4,5].map(t=>({k:'wall',tier:t,c:3,need:WNEED[t]})),{k:'gate',c:3},{k:'bridge',c:3},...Object.keys(TRN).map(k=>({k:'trench',sty:k,c:5,d:TRN[k].d})),...Object.keys(EMP).map(k=>({k:'emp',e:k,c:5,d:EMP[k].d})),...Object.keys(BAGS).map(k=>({k:'bags',sty:k,c:3,d:BAGS[k].d})),
  {k:'lab',c:4},{k:'radio',c:4,need:'radio'}];
 const label=it=>it.e?EMP[it.e].n:it.k==='wall'?TIER[it.tier]:it.sty?sty(it).n:FT[it.k].n;
 // creative mode (decided Dec 18): everything is unlocked for now; the research tree stays as data for later
 const CREATIVE=true;
 const locked=n=>!CREATIVE&&!!n&&!R.done.has(n);
 const canConv=it=>CONV.TYPES.includes(it.k);
 const bestTier=()=>{let t=1;for(let i=2;i<=5;i++)if(!locked(WNEED[i]))t=i;return t};

 /* ---- state ---- */
 const st={on:false,cat:0,it:null,rot:0,drag:null,g:null,ok:false,why:'',conv:null,b:null,hover:false};
 const G=2,snap=v=>Math.round(v/G)*G;
 const baseFor=(x,z)=>{let best=null,bd=1e9;for(const b of bases){const d=Math.hypot(x-b.x,z-b.z);if(d<zoneR(b)&&d<bd){bd=d;best=b}}return best};
 const nearBase=()=>{let best=null,bd=1e9;for(const b of bases){const d=Math.hypot(RC.x-b.x,RC.z-b.z);if(d<bd){bd=d;best=b}}return best};

 /* ---- scene: zone rings, grid, ghosts ---- */
 const RING=new THREE.LineBasicMaterial({color:0xa8d87a,transparent:true,opacity:.75,depthTest:false});
 const GRID=new THREE.LineBasicMaterial({color:0xe8e0c0,transparent:true,opacity:.22,depthTest:false});
 const GATE=new THREE.MeshBasicMaterial({color:0x6ab0e0,transparent:true,opacity:.4,depthWrite:false}),TOW=new THREE.MeshBasicMaterial({color:0xe8d27a,transparent:true,opacity:.35,depthWrite:false});
 const OK=new THREE.MeshBasicMaterial({color:0x7ad86a,transparent:true,opacity:.35,depthWrite:false}),BAD=new THREE.MeshBasicMaterial({color:0xe0573f,transparent:true,opacity:.35,depthWrite:false});
 const rings=new Map();let grid=null,gridKey='';
 const ghosts=[];const ghost=i=>{while(ghosts.length<=i){const m=new THREE.Mesh(BOX,OK);m.visible=false;m.renderOrder=5;scene.add(m);ghosts.push(m)}return ghosts[i]};
 function ring(b){const R0=zoneR(b);let r=rings.get(b);if(r&&r.R===R0)return r.l;if(r)scene.remove(r.l);
  const pts=[];for(let i=0;i<=160;i++){const a=i/160*Math.PI*2,x=b.x+Math.cos(a)*R0,z=b.z+Math.sin(a)*R0;pts.push(new THREE.Vector3(x,groundY(x,z)+.35,z))}
  const l=new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts),RING);l.renderOrder=4;scene.add(l);rings.set(b,{R:R0,l});return l}
 // grid lines in a square round the cursor, clipped to the zone, following the ground
 function drawGrid(b,cx,cz){const key=b.id+':'+cx+':'+cz;if(key===gridKey){grid.visible=true;return}gridKey=key;if(grid){scene.remove(grid);grid.geometry.dispose()}
  const v=[],R0=zoneR(b),N=14,inZ=(x,z)=>Math.hypot(x-b.x,z-b.z)<R0;
  for(let i=-N;i<=N;i+=G)for(let j=-N;j<N;j+=G){const x=cx+i,z=cz+j;
   if(inZ(x,z)&&inZ(x,z+G))v.push(x-G/2,groundY(x-G/2,z-G/2)+.06,z-G/2,x-G/2,groundY(x-G/2,z+G/2)+.06,z+G/2);
   if(inZ(x,z)&&inZ(x+G,z))v.push(x-G/2,groundY(x-G/2,z-G/2)+.06,z-G/2,x+G/2,groundY(x+G/2,z-G/2)+.06,z-G/2)}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(v,3));grid=new THREE.LineSegments(g,GRID);grid.renderOrder=4;scene.add(grid)}

 /* ---- validity ---- */
 const fp=it=>{if(it.k==='wall'||it.k==='gate')return{hw:2,hd:.4};const m=BLD.model(it.k);return st.rot%2?{hw:m.fd,hd:m.fw}:{hw:m.fw,hd:m.fd}};
 function boxFree(b,x,z,hw,hd,skip){const R0=zoneR(b);
  for(const[sx,sz]of[[-1,-1],[1,-1],[-1,1],[1,1]])if(Math.hypot(x+sx*hw-b.x,z+sz*hd-b.z)>R0)return'Outside the build zone';
  for(const H of houses)if(Math.abs(x-H.x)<H.hw+hw+.6&&Math.abs(z-H.z)<H.hd+hd+.6)return'A building is in the way';
  for(const B2 of bases)for(const f of B2.fac){if(f===skip||f.conv)continue;if(f.seg){const q=segD(f.seg,x,z);if(q.d<Math.min(hw,hd)+.3)return'A wall is in the way';continue}
   if(f.br)continue;
   if(f.wt){if(Math.abs(x-f.x)<hw+1.6&&Math.abs(z-f.z)<hd+1.6)return'A tower is in the way';continue}
   const m=BLD.model(f.t),r=Math.abs(Math.sin(f.ry||0))>.5,fw=r?m.fd:m.fw,fd=r?m.fw:m.fd;if(Math.abs(x-f.x)<fw+hw+.4&&Math.abs(z-f.z)<fd+hd+.4)return'Another building is in the way'}
  if(TER.wet(x,z))return'In the water';if(TER.rough(x,z,Math.max(hw,hd))>.9)return'Too steep';return''}
 // roads and sidewalks (LAYOUT, world thread): no digging in cement
 const paved=(x,z)=>LAYOUT.roads.some(r=>LAYOUT.near(r,x,z)<r.edge+.4);
 function segFree(b,s,dig){const L=Math.hypot(s.x1-s.x0,s.z1-s.z0);
  for(let k=0;k<=4;k++){const x=s.x0+(s.x1-s.x0)*k/4,z=s.z0+(s.z1-s.z0)*k/4;if(Math.hypot(x-b.x,z-b.z)>zoneR(b))return'Outside the build zone';
   if(houses.some(H=>Math.abs(x-H.x)<H.hw+.3&&Math.abs(z-H.z)<H.hd+.3))return'Runs into a building';if(TER.wet(x,z))return'In the water';if(dig&&paved(x,z))return'Paved: cannot dig here';if(solid(x,z,.2))return'Something is in the way'}
  for(const f of b.fac){if(f.seg){const m={x:(s.x0+s.x1)/2,z:(s.z0+s.z1)/2};if(Math.hypot(m.x-f.x,m.z-f.z)<.6)return'A wall is already there';continue}
   if(f.conv||f.wt||f.br)continue;const m=BLD.model(f.t);for(let k=0;k<=4;k++){const x=s.x0+(s.x1-s.x0)*k/4,z=s.z0+(s.z1-s.z0)*k/4;if(Math.abs(x-f.x)<m.fw+.3&&Math.abs(z-f.z)<m.fd+.3)return'Runs into a building'}}
  return L<.5?'Too short':''}
 /* ---- generative walls: a freehand line becomes straight runs with towers, gates and clean ends ----
  1. the ends snap onto walls already there; drawing back to the start closes the loop
  2. the line is straightened (Douglas-Peucker, 1.2 m) into runs; each run is cut into equal pieces of about 4 m
  3. a piece over a road or sidewalk becomes a gate; a piece that runs into a house, water or anything solid is left out
  4. towers go at corners (a turn over 25 degrees), at open ends, every 5 pieces on a long run, either side of a gate,
     and where the wall stops short of an obstacle; none on the road, none within 3 m of another */
 /* ---- rooftop bridges (B6): between two of your buildings, roof edge to roof edge ----
    The anchors are where the line between the two centres leaves one footprint and enters the other, at roof
    height (floors x FH); different heights make a sloped bridge. bridgeList() is a hook for nav.js (roof links). */
 const own=H=>bases.some(o=>o.hq===H||o.fac.some(f=>f.conv===H));
 const exitPt=(H,dx,dz)=>{const t=Math.min(dx?H.hw/Math.abs(dx):1e9,dz?H.hd/Math.abs(dz):1e9);return{x:H.x+dx*t,z:H.z+dz*t}};
 function bridgeLayout(A,B){if(A===B)return null;const dx=B.x-A.x,dz=B.z-A.z,a=exitPt(A,dx,dz),c=exitPt(B,-dx,-dz),L=Math.hypot(c.x-a.x,c.z-a.z);
  let y0=A.nf*FH,y1=B.nf*FH,e0='roof',e1='roof';let why='';
  // roofs a storey or more apart: the high end goes into the taller building's wall at the lower roof's height (a doorway)
  if(Math.abs(y1-y0)>L*.6){if(y0>y1){y0=y1;e0='wall'}else{y1=y0;e1='wall'}}if(!own(B))why='Both ends must be your HQ or converted buildings';else if(L>16)why='Too far: 16 m at most';else if(L<.8)why='Too close';
  else if(Math.abs(y1-y0)>L*.6)why='Too steep between these roofs';else if(bases.some(o=>o.fac.some(f=>f.br&&((f.br.A===A&&f.br.B===B)||(f.br.A===B&&f.br.B===A)))))why='Already bridged';
  else for(let k=1;k<6;k++){const x=a.x+(c.x-a.x)*k/6,z=a.z+(c.z-a.z)*k/6;if(houses.some(H=>H!==A&&H!==B&&Math.abs(x-H.x)<H.hw&&Math.abs(z-H.z)<H.hd&&H.nf*FH>Math.min(y0,y1)-.5)){why='Another building is in the way';break}}
  return{A,B,x0:a.x,z0:a.z,y0,x1:c.x,z1:c.z,y1,e0,e1,lv0:Math.round(y0/FH),lv1:Math.round(y1/FH),cost:Math.ceil(6+L*1.5),why}}
 // does a wall piece cut across a road's driving lanes (not run along it, not just touch a sidewalk)?
 function crossesRoad(s){const mx=(s.x0+s.x1)/2,mz=(s.z0+s.z1)/2,L=Math.hypot(s.x1-s.x0,s.z1-s.z0)||1;
  for(const r of LAYOUT.roads){if(LAYOUT.near(r,mx,mz)>r.w/2+.4)continue;let bi=0,bd=1e9;
   for(let i=0;i<r.pts.length-1;i++){const[ax,az]=r.pts[i],[bx,bz]=r.pts[i+1],d=segD({x0:ax,z0:az,x1:bx,z1:bz},mx,mz).d;if(d<bd){bd=d;bi=i}}
   const[ax,az]=r.pts[bi],[bx,bz]=r.pts[bi+1],rl=Math.hypot(bx-ax,bz-az)||1,cos=Math.abs(((bx-ax)*(s.x1-s.x0)+(bz-az)*(s.z1-s.z0))/(rl*L));if(cos<.7)return true}
  return false}
 function simplify(P,tol){if(P.length<3)return P.slice();let im=0,dm=0;const a=P[0],c=P[P.length-1];
  for(let i=1;i<P.length-1;i++){const d=segD({x0:a.x,z0:a.z,x1:c.x,z1:c.z},P[i].x,P[i].z).d;if(d>dm){dm=d;im=i}}
  if(dm<tol)return[a,c];return simplify(P.slice(0,im+1),tol).slice(0,-1).concat(simplify(P.slice(im),tol))}
 function genWall(b,path,tier){if(path.length<2)return null;const P=path.slice(),endOn=[false,false];
  const s0=snapEnd(P[0]);if(s0!==P[0]){P[0]=s0;endOn[0]=true}const e0=snapEnd(P[P.length-1]);if(e0!==P[P.length-1]){P[P.length-1]=e0;endOn[1]=true}
  let len=0;for(let i=1;i<P.length;i++)len+=Math.hypot(P[i].x-P[i-1].x,P[i].z-P[i-1].z);if(len<1.5)return null;
  const closed=len>14&&Math.hypot(P[0].x-P[P.length-1].x,P[0].z-P[P.length-1].z)<3.5;if(closed)P[P.length-1]={x:P[0].x,z:P[0].z};
  const V=simplify(P,1.2),pieces=[],towers=[],tw=(x,z,ry)=>{if(paved(x,z)||houses.some(H=>Math.abs(x-H.x)<H.hw+1.3&&Math.abs(z-H.z)<H.hd+1.3))return;if(towers.some(t=>Math.hypot(t.x-x,t.z-z)<4.5))return;
   if(b.fac.some(f=>f.wt&&Math.hypot(f.x-x,f.z-z)<3))return;towers.push({x,z,ry})};
  for(let i=0;i<V.length-1;i++){const a=V[i],c=V[i+1],L=Math.hypot(c.x-a.x,c.z-a.z);if(L<.8)continue;const n=Math.max(1,Math.round(L/SEC)),ry=Math.atan2(-(c.z-a.z),c.x-a.x);
   for(let k=0;k<n;k++){const s={x0:a.x+(c.x-a.x)*k/n,z0:a.z+(c.z-a.z)*k/n,x1:a.x+(c.x-a.x)*(k+1)/n,z1:a.z+(c.z-a.z)*(k+1)/n},mx=(s.x0+s.x1)/2,mz=(s.z0+s.z1)/2;
    const gate=crossesRoad(s);pieces.push({s,gate,run:i,k,n,ry,why:segFree(b,s,false)})}}
  pieces.forEach((q,i)=>{const pv=pieces[i-1],nx=pieces[i+1],s=q.s;if(q.why)return;
   const startOpen=!pv||pv.why,endOpen=!nx||nx.why;
   if(startOpen&&!(i===0&&(endOn[0]||closed)))tw(s.x0,s.z0,q.ry);if(endOpen&&!(i===pieces.length-1&&(endOn[1]||closed)))tw(s.x1,s.z1,q.ry);
   if(nx&&!nx.why){if(nx.run!==q.run){const a1=Math.atan2(s.z1-s.z0,s.x1-s.x0),a2=Math.atan2(nx.s.z1-nx.s.z0,nx.s.x1-nx.s.x0),d=Math.abs(Math.atan2(Math.sin(a2-a1),Math.cos(a2-a1)));if(d>.44)tw(s.x1,s.z1,q.ry)}
    // either side of a gate: step the tower off the pavement, back along the wall
    if(q.gate!==nx.gate){const w=q.gate?nx:q,dx=(w.s.x1-w.s.x0)/4,dz=(w.s.z1-w.s.z0)/4,sg=q.gate?1:-1;for(let k=0;k<4;k++){const x=s.x1+sg*dx*k,z=s.z1+sg*dz*k;if(!paved(x,z)){tw(x,z,w.ry);break}}}}
   if(q.gate&&(startOpen||pv&&!pv.gate))tw(s.x0,s.z0,q.ry)});
  if(closed&&pieces.length&&!pieces[0].why)tw(pieces[0].s.x0,pieces[0].s.z0,pieces[0].ry);
  // and no stretch of wall longer than about 16 m without a tower
  let run=0;for(const q of pieces){if(q.why||q.gate){run=0;continue}const s=q.s,near=(x,z)=>towers.some(t=>Math.hypot(t.x-x,t.z-z)<1.6);if(near(s.x0,s.z0))run=0;
   run+=Math.hypot(s.x1-s.x0,s.z1-s.z0);if(near(s.x1,s.z1))run=0;else if(run>=15.5){const n0=towers.length;tw(s.x1,s.z1,q.ry);if(towers.length>n0)run=0}}
  const ok=pieces.filter(q=>!q.why);const cost=ok.reduce((c,q)=>c+(q.gate?FT.gate.cost:FT.wall.cost)*tier,0)+towers.length*(8+4*tier);
  return{pieces,towers,closed,cost}}
 // a dragged wall line cut into pieces of about 4 m
 function pieces(a,c){const L=Math.hypot(c.x-a.x,c.z-a.z),n=Math.max(1,Math.round(L/SEC)),out=[];if(L<.5)return out;
  for(let i=0;i<n;i++)out.push({x0:a.x+(c.x-a.x)*i/n,z0:a.z+(c.z-a.z)*i/n,x1:a.x+(c.x-a.x)*(i+1)/n,z1:a.z+(c.z-a.z)*(i+1)/n});return out}
 // an emplacement snapped to the trench nearest (x,z): its sandbag pieces, the link trench and the centre piece
 function empLayout(b,E,key,x,z){let best=null,bd=7;for(const f of b.fac)if(f.t==='trench'){const q=segD(f.seg,x,z);if(q.d<bd){bd=q.d;best={f,q}}}if(!best)return null;
  const s=best.f.seg,fs=s.fs||1,L=Math.hypot(s.x1-s.x0,s.z1-s.z0)||1,nx=-(s.z1-s.z0)/L*fs,nz=(s.x1-s.x0)/L*fs,rx=nz,rz=-nx;
  const px=best.q.px+nx*s.w/2,pz=best.q.pz+nz*s.w/2,cx=best.q.px+nx*E.off,cz=best.q.pz+nz*E.off,W=(lx,lf)=>({x:cx+rx*lx+nx*lf,z:cz+rz*lx+nz*lf});
  const sg=(a,c)=>({x0:a.x,z0:a.z,x1:c.x,z1:c.z,h:E.bh,th:E.bth}),bags=[];let back;
  const ba=Math.atan2(-nz,-nx);let pit;
  if(E.r){const arc=(f0,f1,n)=>{for(let i=0;i<n;i++){const a0=f0+(f1-f0)*i/n,a1=f0+(f1-f0)*(i+1)/n;bags.push(sg({x:cx+Math.cos(a0)*E.lip,z:cz+Math.sin(a0)*E.lip},{x:cx+Math.cos(a1)*E.lip,z:cz+Math.sin(a1)*E.lip}))}};
   if(E.front)arc(ba+Math.PI/2+.25,ba+Math.PI*1.5-.25,5);else{const g=E.gap/E.lip;arc(ba+g/2,ba+Math.PI*2-g/2,10)}
   pit={c:true,x:cx,z:cz,r:E.r,dep:E.dep,ga:ba};back=W(0,-E.r+.15)}
  else{const bk=W(0,-E.hd),fr=W(0,E.hd);pit={x0:bk.x,z0:bk.z,x1:fr.x,z1:fr.z,w:E.hw*2,dep:E.dep,box:true};back=W(0,-E.hd+.15)}
  const lk={x0:px,z0:pz,x1:back.x,z1:back.z,link:true},Ll=Math.hypot(back.x-px,back.z-pz);
  let why='';for(const q of bags){why=segFree(b,q);if(why)break}if(!why&&Ll>.4)why=segFree(b,lk,true);if(!why&&Math.hypot(cx-b.x,cz-b.z)>zoneR(b)-1)why='Outside the build zone';
  if(!why)for(const H of houses)if(Math.abs(cx-H.x)<H.hw+2.5&&Math.abs(cz-H.z)<H.hd+2.5){why='Too close to a building';break}
  return{bags,link:Ll>.4?lk:null,pit,cx,cz,ry:Math.atan2(nx,nz),why,cost:bags.length*3+1+FT[key].cost}}
 // a freehand path resampled into pieces about 2 m long that follow its bends (sandbag lines)
 function trace(path){const out=[];let a=path[0],acc=0,prev=a;
  for(let i=1;i<path.length;i++){let p=prev,q=path[i],d=Math.hypot(q.x-p.x,q.z-p.z);
   while(acc+d>=2){const t=(2-acc)/d,c={x:p.x+(q.x-p.x)*t,z:p.z+(q.z-p.z)*t};out.push({x0:a.x,z0:a.z,x1:c.x,z1:c.z});a=c;p=c;d=Math.hypot(q.x-p.x,q.z-p.z);acc=0}
   acc+=d;prev=q}
  if(Math.hypot(prev.x-a.x,prev.z-a.z)>.8)out.push({x0:a.x,z0:a.z,x1:prev.x,z1:prev.z});return out}
 // what a sandbag style builds along a drawn path
 function shape(Y,path,b){const a=path[0],z=path[path.length-1],L=Math.hypot(z.x-a.x,z.z-a.z);
  if(Y.ring){const cx=(a.x+z.x)/2,cz=(a.z+z.z)/2,r=clamp(L/2,1.6,5),back=Math.atan2(b.z-cz,b.x-cx),n=Math.max(5,Math.round(r*4.4/2)),out=[];
   for(let i=0;i<n;i++){const t0=back+.9+(i/n)*(Math.PI*2-1.8),t1=back+.9+((i+1)/n)*(Math.PI*2-1.8);out.push({x0:cx+Math.cos(t0)*r,z0:cz+Math.sin(t0)*r,x1:cx+Math.cos(t1)*r,z1:cz+Math.sin(t1)*r})}return out}
 if(Y.pit){const cx=(a.x+z.x)/2,cz=(a.z+z.z)/2,r=clamp(L/2,1.6,4),back=Math.atan2(b.z-cz,b.x-cx),n=Math.max(6,Math.round(r*6.28/2)),out=[];
   for(let i=0;i<n;i++){const t0=back+.35+(i/n)*(Math.PI*2-.7),t1=back+.35+((i+1)/n)*(Math.PI*2-.7);out.push({x0:cx+Math.cos(t0)*r,z0:cz+Math.sin(t0)*r,x1:cx+Math.cos(t1)*r,z1:cz+Math.sin(t1)*r})}return out}
  // side of the line facing away from the HQ (the front)
  let nx=L?-(z.z-a.z)/L:0,nz=L?(z.x-a.x)/L:1;{const mx=(a.x+z.x)/2,mz=(a.z+z.z)/2;if(nx*(b.x-mx)+nz*(b.z-mz)>0){nx=-nx;nz=-nz}}
  if(Y.bunk&&L>1){const d=Y.bunk,ux=(z.x-a.x)/L,uz=(z.z-a.z)/L,A={x:a.x,z:a.z},Bp={x:z.x,z:z.z},C={x:z.x-nx*d,z:z.z-nz*d},D={x:a.x-nx*d,z:a.z-nz*d},out=[];
   const m=(p,q,t)=>({x:p.x+(q.x-p.x)*t,z:p.z+(q.z-p.z)*t}),sg=(p,q)=>out.push({x0:p.x,z0:p.z,x1:q.x,z1:q.z});
   // front with a firing slit in the middle, two sides, back with a door
   sg(A,m(A,Bp,.42));sg(m(A,Bp,.58),Bp);sg(Bp,C);sg(D,A);sg(C,m(C,D,.4));sg(m(C,D,.65),D);return out}
  let out=trace(path);
  // fire bays: every other 4 m stepped forward, joined by short traverses (the WWI trench trace)
  if(Y.bay){const o=[];let pv=null;out.forEach((s,i)=>{const d=Math.floor(i/2)%2?Y.bay:0,q={x0:s.x0+nx*d,z0:s.z0+nz*d,x1:s.x1+nx*d,z1:s.z1+nz*d};
    if(pv&&Math.hypot(pv.x1-q.x0,pv.z1-q.z0)>.05)o.push({x0:pv.x1,z0:pv.z1,x1:q.x0,z1:q.z0});o.push(q);pv=q});out=o}
  if(Y.fox){const ux=L>.5?(z.x-a.x)/L:1,uz=L>.5?(z.z-a.z)/L:0;return[{x0:a.x-ux*.8,z0:a.z-uz*.8,x1:a.x+ux*.8,z1:a.z+uz*.8}]}
  if(Y.chic){const o=[];for(const s of trace(path).filter((s,i)=>i%2===0)){const k=o.length%2?1:-1,mx=s.x0,mz=s.z0;o.push({x0:mx,z0:mz,x1:mx+nx*k*Y.chic,z1:mz+nz*k*Y.chic})}return o}
  if(Y.dbl){const o=[];for(const s of out)for(const k of[-1,1])o.push({x0:s.x0+nx*k*Y.dbl,z0:s.z0+nz*k*Y.dbl,x1:s.x1+nx*k*Y.dbl,z1:s.z1+nz*k*Y.dbl});return o}
  if(Y.gap)out=out.filter((s,i)=>i%Y.gap!==Y.gap-1);
  if(Y.arms&&L>1){let nx=-(z.z-a.z)/L,nz=(z.x-a.x)/L;const mx=(a.x+z.x)/2,mz=(a.z+z.z)/2;if(nx*(b.x-mx)+nz*(b.z-mz)<0){nx=-nx;nz=-nz}
   for(const e of[a,z])out.push({x0:e.x,z0:e.z,x1:e.x+nx*Y.arms,z1:e.z+nz*Y.arms})}
  return out}
 // wall ends snap onto the ends of walls already planned, so runs join up
 function snapEnd(p){let best=null,bd=1.6;for(const b of bases)for(const f of b.fac)if(f.seg&&(f.t==='wall'||f.t==='gate'))for(const q of[{x:f.seg.x0,z:f.seg.z0},{x:f.seg.x1,z:f.seg.z1}]){const d=Math.hypot(q.x-p.x,q.z-p.z);if(d<bd){bd=d;best=q}}return best?{x:best.x,z:best.z}:p}
 const gateSeg=(x,z)=>{const a=st.rot*Math.PI/2,ux=Math.cos(a)*2,uz=-Math.sin(a)*2;return{x0:x-ux,z0:z-uz,x1:x+ux,z1:z+uz}};

 /* ---- the ghost: what would be placed under the cursor ---- */
 function update(){ghosts.forEach(m=>m.visible=false);if(grid)grid.visible=false;st.conv=null;const it=st.it;
  if(!st.on||!it||S.mode!=='rts'||!st.hover){hint('');return}
  const g=groundAt(S.mx,S.my),x=snap(g.x),z=snap(g.z),b=baseFor(g.x,g.z)||nearBase();st.b=b;if(!b)return hint('');drawGrid(b,x,z);
  st.why='';let cost=0;
  if(locked(it.need)){st.why=`Research ${RS[it.need].n} first`}
  // convert the house under the cursor
  const H=canConv(it)?houseAt(g.x,g.z):null;
  if(H&&!bases.some(o=>o.hq===H)){const cb=baseFor(H.x,H.z);st.conv=H;cost=Math.ceil(FT[it.k].cost*1.5);
   if(!cb)st.why=st.why||'That building is outside the build zone';else if(CONV.convOf(H))st.why=st.why||'Already converted';else if(locked(it.convNeed))st.why=`Research ${RS[it.convNeed].n} to convert houses`;
   st.b=cb||b;const m=ghost(0);m.material=st.why?BAD:OK;m.position.set(H.x,H.nf*FH/2,H.z);m.scale.set(H.hw*2+.4,H.nf*FH+.4,H.hd*2+.4);m.rotation.set(0,0,0);m.visible=true;
   st.ok=!st.why;return hint(`${st.why?'⚠ '+st.why:`Convert to ${it.convN||FT[it.k].n}`} · ${cost} scrap`)}
  if(it.k==='bridge'){const A=st.path?st.bA:houseAt(g.x,g.z),Bh=st.path?houseAt(g.x,g.z):null,br=A&&Bh?bridgeLayout(A,Bh):null;st.br=br;
   if(!br){const m=ghost(0);m.material=A&&own(A)?OK:BAD;const H=A||{x:g.x,z:g.z,hw:.5,hd:.5,nf:0};m.position.set(H.x,(H.nf||0)*FH+.1,H.z);m.scale.set(H.hw*2+.3,.2,H.hd*2+.3);m.rotation.set(0,0,0);m.visible=true;
    st.ok=false;st.why=!A?'Start on one of your buildings':!own(A)?'Only your HQ or a converted building':'';return hint(st.why?'⚠ '+st.why:'Drag to the next building')}
   const m=ghost(0),L=Math.hypot(br.x1-br.x0,br.z1-br.z0);m.material=br.why?BAD:OK;m.position.set((br.x0+br.x1)/2,(br.y0+br.y1)/2+.2,(br.z0+br.z1)/2);m.scale.set(L,.3,1.3);m.rotation.set(0,Math.atan2(-(br.z1-br.z0),br.x1-br.x0),Math.atan2(br.y1-br.y0,L));m.visible=true;
   st.ok=!br.why;st.why=br.why;return hint(br.why?'⚠ '+br.why:`Rooftop bridge · ${L.toFixed(1)} m · ${br.cost} scrap`)}
  if(it.k==='emp'){const E=EMP[it.e],L=empLayout(b,E,it.e,g.x,g.z);st.emp=L;let n=0;
   if(!L){const m=ghost(0);m.material=BAD;m.position.set(g.x,groundY(g.x,g.z)+.5,g.z);m.scale.set(1.5,1,1.5);m.rotation.set(0,0,0);m.visible=true;st.ok=false;st.why='Point at a trench: it goes in front of it';return hint('⚠ '+st.why)}
   for(const q of L.bags.concat(L.link?[L.link]:[])){const m=ghost(n++),Ln=Math.hypot(q.x1-q.x0,q.z1-q.z0),mx=(q.x0+q.x1)/2,mz=(q.z0+q.z1)/2,h=q===L.link?.3:E.bh;
    m.material=L.why?BAD:OK;m.position.set(mx,groundY(mx,mz)+h/2,mz);m.scale.set(Ln,h,q===L.link?.9:E.bth);m.rotation.set(0,Math.atan2(-(q.z1-q.z0),q.x1-q.x0),0);m.visible=true}
   {const p=L.pit,m=ghost(n++);m.material=L.why?BAD:OK;if(p.c){m.position.set(p.x,GY0(p.x,p.z)-.1,p.z);m.scale.set(p.r*2,.5,p.r*2);m.rotation.set(0,0,0)}
    else{const mx=(p.x0+p.x1)/2,mz=(p.z0+p.z1)/2;m.position.set(mx,GY0(mx,mz)+.4,mz);m.scale.set(Math.hypot(p.x1-p.x0,p.z1-p.z0),1,p.w);m.rotation.set(0,Math.atan2(-(p.z1-p.z0),p.x1-p.x0),0)}m.visible=true}
   st.ok=!L.why;st.why=L.why;return hint(`${L.why?'⚠ '+L.why:E.n} · ${L.cost} scrap`)}
  if(it.k==='bags'||it.k==='trench'){st.ps=[];let n=0;
   if(st.path){const l=st.path[st.path.length-1];if(Math.hypot(g.x-l.x,g.z-l.z)>=1)st.path.push({x:g.x,z:g.z})}
   const Y=sty(it),ps=st.path?shape(Y,st.path.concat([{x:g.x,z:g.z}]),b):[];
   if(!ps.length){const m=ghost(0);m.material=OK;m.position.set(g.x,groundY(g.x,g.z)+.4,g.z);m.scale.set(.6,.8,.6);m.rotation.set(0,0,0);m.visible=true}
   for(const s2 of ps){const why=segFree(b,s2,it.k==='trench'),m=ghost(n++),L=Math.hypot(s2.x1-s2.x0,s2.z1-s2.z0),mx=(s2.x0+s2.x1)/2,mz=(s2.z0+s2.z1)/2;
    m.material=why?BAD:OK;m.position.set(mx,groundY(mx,mz)+Y.h/2,mz);m.scale.set(L,Y.h,Y.th);m.rotation.set(0,Math.atan2(-(s2.z1-s2.z0),s2.x1-s2.x0),0);m.visible=true;s2.ok=!why;if(!why)st.ps.push(s2)}
   // trench ends: a run cut off by cement, a house or anything solid is closed with sandbags; a run that just ends gets a ramp in
   if(it.k==='trench')ps.forEach((q,i)=>{if(!q.ok)return;const L=ps.length-1;
    q.c0=i===0||!ps[i-1].ok?(Y.fox?'bags':i>0?'bags':'ramp'):null;q.c1=i===L||!ps[i+1].ok?(Y.fox?'bags':i<L?'bags':'ramp'):null;
    if(Y.pit){if(i===0)q.c0='ramp';if(i===L)q.c1='ramp'}});
   cost=st.ps.length*Y.c;st.ok=true;st.why='';
   return hint(st.path?`${Y.n}: ${st.ps.length} piece${st.ps.length===1?'':'s'} · ${cost} scrap${ps.length>st.ps.length?` · ${ps.length-st.ps.length} blocked`:''}`:`${Y.n} · drag a line`)}
  if(it.k==='wall'){let n=0;if(st.path){const l=st.path[st.path.length-1];if(Math.hypot(g.x-l.x,g.z-l.z)>=1)st.path.push({x:g.x,z:g.z})}const W=st.path?genWall(b,st.path.concat([{x:g.x,z:g.z}]),it.tier):null;st.wall=W;
   if(!W){const p=snapEnd({x:g.x,z:g.z}),m=ghost(0);m.material=OK;m.position.set(p.x,GY0(p.x,p.z)+1.2,p.z);m.scale.set(.6,2.4,.6);m.rotation.set(0,0,0);m.visible=true;st.ok=false;st.why='';return hint(`${TIER[it.tier]} · drag to draw a wall`)}
   for(const q of W.pieces){const s2=q.s,m=ghost(n++),L=Math.hypot(s2.x1-s2.x0,s2.z1-s2.z0),mx=(s2.x0+s2.x1)/2,mz=(s2.z0+s2.z1)/2;
    m.material=q.why?BAD:q.gate?GATE:OK;m.position.set(mx,GY0(mx,mz)+1.2,mz);m.scale.set(L,2.4,.4);m.rotation.set(0,Math.atan2(-(s2.z1-s2.z0),s2.x1-s2.x0),0);m.visible=true}
   for(const t of W.towers){const m=ghost(n++);m.material=TOW;m.position.set(t.x,GY0(t.x,t.z)+2.6,t.z);m.scale.set(2.4,5.2,2.4);m.rotation.set(0,t.ry,0);m.visible=true}
   const ok=W.pieces.filter(q=>!q.why),ng=ok.filter(q=>q.gate).length;st.ok=ok.length>0;st.why=st.ok?'':'Nothing can be built there';
   return hint(st.ok?`${TIER[it.tier]}: ${ok.length-ng} wall · ${ng?ng+' gate · ':''}${W.towers.length} tower${W.towers.length===1?'':'s'}${W.closed?' · closed':''} · ${W.cost} scrap`:'⚠ '+st.why)}
  const f=fp(it);let why=st.why;
  if(it.k==='gate'){const s=gateSeg(x,z);why=why||segFree(b,s);cost=FT.gate.cost*bestTier()}
  else{why=why||boxFree(b,x,z,f.hw,f.hd)||(nBuildings(b)>=slotsOf(b)?`${b.name} has no free building slots: upgrade it`:'');cost=FT[it.k].cost}
  const m=ghost(0),h=it.k==='gate'?2.4:Math.min(4,BLD.model(it.k).top||2.5);m.material=why?BAD:OK;m.position.set(x,groundY(x,z)+h/2,z);m.scale.set(f.hw*2,h,f.hd*2);m.rotation.set(0,0,0);m.visible=true;
  // an arrow-ish marker for the front
  if(it.k!=='gate'){const a=st.rot*Math.PI/2,fm=ghost(1);fm.material=m.material;fm.position.set(x+Math.sin(a)*(st.rot%2?f.hw:f.hd),groundY(x,z)+.2,z+Math.cos(a)*(st.rot%2?f.hw:f.hd));fm.scale.set(.6,.4,.6);fm.visible=true}
  st.ok=!why;st.why=why;st.x=x;st.z=z;hint(`${why?'⚠ '+why:label(it)} · ${cost} scrap · R to turn`)}

 /* ---- placing ---- */
 const fac=(b,o)=>{const f=Object.assign({slot:-1,built:false,prog:0,paid:0,wk:0},o);b.fac.push(f);facDirty=wallDirty=true;return f};
 function place(ev){const it=st.it,b=st.b;if(!st.ok||!b){if(st.why)log(st.why);return}
  if(st.conv)CONV.convert(baseFor(st.conv.x,st.conv.z),st.conv,it.k);
  else if(it.k==='bridge'){const br=st.br;if(!br)return;const bb=bases.find(o=>o.hq===br.A||o.fac.some(f=>f.conv===br.A))||b;fac(bb,{t:'bridge',br,cost:br.cost,x:(br.x0+br.x1)/2,z:(br.z0+br.z1)/2});log(`Rooftop bridge planned at ${bb.name}.`)}
  else if(it.k==='emp'){const E=EMP[it.e],L=st.emp;for(const q of L.bags)fac(b,{t:'bags',tier:6,cost:2,seg:q,x:(q.x0+q.x1)/2,z:(q.z0+q.z1)/2});
   if(L.link){const q=L.link,ux=q.x1-q.x0,uz=q.z1-q.z0;fac(b,{t:'trench',cost:1,seg:Object.assign({w:.8,dep:1.7,par:.25,pad:.25,fs:1},q),x:(q.x0+q.x1)/2,z:(q.z0+q.z1)/2})}
   fac(b,{t:it.e,emp:true,pit:L.pit,x:L.cx,z:L.cz,ry:L.ry});log(`${E.n} planned at ${b.name}.`)}
  else if(it.k==='trench'){const Y=TRN[it.sty];for(const s of st.ps){const mx=(s.x0+s.x1)/2,mz=(s.z0+s.z1)/2,ux=s.x1-s.x0,uz=s.z1-s.z0;
    // which side is the front (away from the HQ): +1 = the piece's left normal
    let fs=Math.sign(-uz*(mx-b.x)+ux*(mz-b.z))||1;if(Y.pit){const cx=st.ps.reduce((a,q)=>a+q.x0,0)/st.ps.length,cz=st.ps.reduce((a,q)=>a+q.z0,0)/st.ps.length;fs=Math.sign(-uz*(mx-cx)+ux*(mz-cz))||1}
    fac(b,{t:'trench',cost:Y.c,seg:Object.assign({w:Y.w,dep:Y.dep,par:Y.par,pad:Y.pad,fs},s),x:mx,z:mz})}
   if(st.ps.length)log(`${Y.n} planned at ${b.name}: ${st.ps.length} pieces to dig.`)}
  else if(it.k==='bags'){const Y=BAGS[it.sty];for(const s of st.ps)fac(b,{t:'bags',tier:6,cost:Y.c,seg:Object.assign({h:Y.h,th:Y.th},s),x:(s.x0+s.x1)/2,z:(s.z0+s.z1)/2});if(st.ps.length)log(`${Y.n} planned at ${b.name}: ${st.ps.length} pieces, ${st.ps.length*Y.c} scrap.`)}
  else if(it.k==='wall'){const W=st.wall;if(!W)return;for(const q of W.pieces)if(!q.why)fac(b,{t:q.gate?'gate':'wall',tier:it.tier,seg:q.s,x:(q.s.x0+q.s.x1)/2,z:(q.s.z0+q.s.z1)/2});
   for(const t of W.towers)fac(b,{t:'wtower',wt:true,tier:it.tier,cost:8+4*it.tier,x:t.x,z:t.z,ry:t.ry});log(`${TIER[it.tier]} planned at ${b.name}: ${W.pieces.filter(q=>!q.why).length} pieces and ${W.towers.length} towers, ${W.cost} scrap.`)}
  else if(it.k==='gate'){const s=gateSeg(st.x,st.z),t=bestTier();fac(b,{t:'gate',tier:t,seg:s,x:st.x,z:st.z});log(`Gate planned at ${b.name}.`)}
  else{fac(b,{t:it.k,x:st.x,z:st.z,ry:st.rot*Math.PI/2});log(`${FT[it.k].n} planned at ${b.name}. Builders need ${FT[it.k].cost} scrap there.`)}
  if(!ev.shiftKey&&it.k!=='wall')pick(null);render()}
 function pick(it){st.it=it;st.drag=null;st.path=null;render();update()}

 /* ---- the build bar ---- */
 const EL=document.createElement('div');EL.id='bbar';EL.hidden=true;document.body.appendChild(EL);
 const HINT=document.createElement('div');HINT.id='bhint';HINT.hidden=true;document.body.appendChild(HINT);
 function hint(s){HINT.hidden=!s;if(s){HINT.textContent=s;HINT.style.left=(S.mx+16)+'px';HINT.style.top=(S.my+14)+'px';HINT.className=s.startsWith('⚠')?'bad':''}}
 const labN=()=>bases.reduce((n,b)=>n+nBuilt(b,'lab'),0);
 function render(){if(!st.on)return;const b=nearBase();if(!b){EL.innerHTML='';return}
  let h=`<div class="bh"><b>${b.name}</b> · level ${b.lvl} · ${Math.round(b.stock.scrap)} scrap · ${nBuildings(b)}/${slotsOf(b)} buildings<span class="sp"></span>`+
   CATS.map((c,i)=>`<button class="mini ${st.cat===i?'on':''}" data-k="cat:${i}">${c}</button>`).join('')+`<button class="mini" data-k="close">✕</button></div><div class="bi">`;
  for(const it of ITEMS.filter(i=>i.c===st.cat)){const lk=locked(it.need),i=ITEMS.indexOf(it),cost=it.e?'Place it next to a trench':it.sty?`${sty(it).c} scrap per 2 m${it.k==='trench'?' · dug by builders':''}`:it.k==='wall'?`${FT.wall.cost*it.tier} scrap a piece`:it.k==='gate'?`${FT.gate.cost*bestTier()} scrap`:`${FT[it.k].cost} scrap`;
   const cv=canConv(it)?`<i>Hover a house: ${it.convN||'convert'} · ${Math.ceil(FT[it.k].cost*1.5)}${locked(it.convNeed)?` (needs ${RS[it.convNeed].n})`:''}</i>`:'';
   h+=`<div class="bc ${lk?'lk':''} ${st.it===it?'on':''}" data-k="it:${i}"><b>${label(it)}</b><span>${lk?`🔒 Research ${RS[it.need].n}`:cost}</span><small>${it.d||(it.k==='wall'?FT.wall.d:FT[it.k].d)}</small>${cv}</div>`}
  if(st.cat===4){h+=`</div><div class="bh" style="margin-top:6px"><b>Research</b> · ${labN()?`${researchers().length} researcher${researchers().length===1?'':'s'} at work. Give colonists the Researcher job`:'Build a research bench first'}</div><div class="bi">`;
   for(const k in RS){const r=RS[k],dn=R.done.has(k),rq=locked(r.req),p=Math.min(1,(R.prog[k]||0)/r.pts);
    h+=`<div class="bc ${dn?'dn':rq?'lk':''} ${R.cur===k?'on':''}" data-k="rs:${k}"><b>${r.n}</b><span>${dn?'✓ Done':rq?`🔒 Needs ${RS[r.req].n}`:R.cur===k?`Researching · ${Math.round(p*100)}%`:p?`${Math.round(p*100)}% · click to resume`:'Click to research'}</span><small>${r.d}</small></div>`}}
  EL.innerHTML=h+'</div>'}
 EL.addEventListener('mousedown',ev=>{const t=ev.target.closest('[data-k]');if(!t)return;ev.stopPropagation();const[k,a]=t.dataset.k.split(':');
  if(k==='close')return close();if(k==='cat'){st.cat=+a;return render()}
  if(k==='it'){const it=ITEMS[+a];if(locked(it.need))return log(`Research ${RS[it.need].n} first.`);return pick(st.it===it?null:it)}
  if(k==='rs'){const r=RS[a];if(R.done.has(a)||locked(r.req))return;R.cur=R.cur===a?null:a;if(R.cur)log(`Research: ${r.n}.${labN()?'':' Build a research bench to start.'}`);render()}});
 EL.addEventListener('mouseenter',()=>{st.hover=false;update()});
 function open(b){if(!bases.length)return log('Take a building first: barricade it, then set up an outpost.');if(S.mode!=='rts')toggleMode();
  if(b){RC.x=b.x;RC.z=b.z}st.on=true;EL.hidden=false;render()}
 function close(){st.on=false;EL.hidden=true;pick(null);for(const{l}of rings.values())l.visible=false}

 /* ---- input: captured before the command view's own handlers, only while building ---- */
 const typing=ev=>ev.target&&/INPUT|TEXTAREA|SELECT/.test(ev.target.tagName);
 addEventListener('keydown',ev=>{if(S.mode!=='rts'||typing(ev)||S.menu)return;
  if(ev.code==='KeyB'&&!ev.repeat){ev.stopImmediatePropagation();st.on?close():open();return}
  if(!st.on)return;if(ev.code==='Escape'){ev.stopImmediatePropagation();st.it?pick(null):close()}
  else if(ev.code==='KeyR'&&st.it){ev.stopImmediatePropagation();ev.preventDefault();if(!ev.repeat){st.rot=(st.rot+1)%4;update()}}},true);
 addEventListener('mousemove',ev=>{st.hover=ev.target===cvs;if(st.on&&st.it)update()},true);
 addEventListener('mousedown',ev=>{if(!st.on||!st.it||S.mode!=='rts'||ev.target!==cvs)return;
  if(ev.button===2){ev.stopImmediatePropagation();pick(null);return}if(ev.button!==0)return;ev.stopImmediatePropagation();
  if(st.it.k==='bridge'){const g=groundAt(ev.clientX,ev.clientY);st.bA=houseAt(g.x,g.z);if(st.bA&&own(st.bA)){st.path=[{x:g.x,z:g.z}];update()}return}
  if(st.it.k==='bags'||st.it.k==='trench'||st.it.k==='wall'){const g=groundAt(ev.clientX,ev.clientY);st.path=[{x:g.x,z:g.z}];update();return}
  place(ev)},true);
 addEventListener('mouseup',ev=>{if(!st.on||S.mode!=='rts')return;
  if(ev.button===0&&st.path){ev.stopImmediatePropagation();update();place(ev);st.path=null;update();return}
  if(ev.button===0&&st.drag){ev.stopImmediatePropagation();update();place(ev);st.drag=null;update()}},true);

 /* ---- tick: research, finished wall pieces, the zone rings ---- */
 function researchers(){const out=[];for(const b of bases)for(const e of b.res)if(e.job==='research'&&!e.dead&&e.facRef&&e.facRef.t==='lab'&&e.facRef.built&&dist(e,e.facRef)<3.2)out.push(e);return out}
 /* ---- radio tower: survivors hear the broadcast and walk in; sometimes a horde follows the signal ---- */
 // per tower, about one survivor a day while there are beds (recruitCap); a raid at most every day and a half
 function broadcast(b,dt){const n=Math.min(2,nBuilt(b,'radio')),k=dt/DAYLEN;
  if(Math.random()<k*n*1.0){if(COL.length>=recruitCap()){if(S.clock>(b.radFull||0)){b.radFull=S.clock+DAYLEN;log(`${b.name}: someone answered the radio, but there are no free beds. Build more.`)}}
   else{const p=freePt(b.x,b.z,85,60),e=spawn(false,'you',p.x,p.z);initCol(e);e.home=b;e.job='idle';e.order={t:'goto',b};e.radio=true;
    log(`${e.name||'A survivor'} heard your broadcast and is walking to ${b.name}.`,'#6fd36a')}}
  if(S.clock>(b.radRaid||DAYLEN*.5)&&Math.random()<k*.45){b.radRaid=S.clock+DAYLEN*1.5;const m=Math.min(30,4+Math.round(S.day*1.5));let c=0;
   for(let i=0;i<m;i++){const z=spawnZ(b.x,b.z,70,90);if(z){z.raid={x:b.x,z:b.z};z.horde=1;c++}}
   if(c)log(`The broadcast drew attention: ${c} zombies are following the signal to ${b.name}!`,'#e0573f')}}
 let last=0,rT=0;
 function tick(){const dt=S.clock-last;last=S.clock;
  for(const b of bases)for(const f of b.fac)if(f.seg&&f.built&&f.si==null&&f.t!=='trench')addSection(b,f);
  TRENCH.rebuild();
  for(const e of COL)e.trench=TRL.length?inTrench(e.x,e.z):false;
  if(dt>0&&dt<2)for(const b of bases)if(nBuilt(b,'radio'))broadcast(b,dt);
  if(dt>0&&dt<2){const rs=researchers();if(rs.length){const k=R.cur;
    for(const e of rs){e.status=k?`Researching ${RS[k].n}`:'Waiting for a research topic';if(k)R.prog[k]=(R.prog[k]||0)+dt/DAYLEN*eff(e)*(1+(e.sk.craft||0)*.05)}
    if(k&&R.prog[k]>=RS[k].pts){R.done.add(k);R.cur=null;log(`Research done: ${RS[k].n}. Unlocked: ${RS[k].d}.`,'#6fd36a');render()}
    if(st.on&&S.clock>rT){rT=S.clock+1;render()}}}
  const show=S.mode==='rts';for(const b of bases)ring(b).visible=show
  for(const[b,{l}]of rings)if(!bases.includes(b)){scene.remove(l);rings.delete(b)}
  if(S.mode!=='rts'&&st.on)close()}

 const css=document.createElement('style');css.textContent=`#bbar{position:fixed;z-index:9;left:50%;bottom:64px;transform:translateX(-50%);width:min(860px,96vw);background:rgba(18,19,16,.94);border:1px solid #55564c;border-radius:6px;padding:6px 8px;box-shadow:0 6px 24px #000a}#bbar[hidden],#bhint[hidden]{display:none}
#bbar .bh{display:flex;gap:6px;align-items:center;font-size:13px;color:var(--dim)}#bbar .bh b{color:#e8e0c8;font:600 15px Oswald,sans-serif}#bbar .sp{flex:1}
#bbar .bi{display:flex;gap:6px;overflow-x:auto;margin-top:6px;padding-bottom:2px}#bbar .bc{flex:0 0 148px;padding:6px 8px;border:1px solid #44453c;border-radius:4px;cursor:pointer;background:#24251f}
#bbar .bc:hover{background:#3a3b33}#bbar .bc.on{border-color:var(--you);background:#2e3527}#bbar .bc.lk{opacity:.5}#bbar .bc.dn{opacity:.6;border-color:#4a6a3a}
#bbar .bc b{display:block;font:600 14px Oswald,sans-serif}#bbar .bc span{display:block;font-size:12px;color:#d8b25a}#bbar .bc small{display:block;font-size:11px;color:var(--dim);line-height:1.25;margin-top:2px}#bbar .bc i{display:block;font-size:11px;color:#9ac8d8;margin-top:3px}
#bhint{position:fixed;z-index:21;pointer-events:none;background:rgba(18,19,16,.9);border:1px solid #55564c;border-radius:4px;padding:3px 7px;font-size:12px;color:#e8e0c8}#bhint.bad{color:#f0a090}`;document.head.appendChild(css);
 // the research a building type still needs (conv: as a conversion), or ''
 function lockOf(t,conv){const it=ITEMS.find(i=>i.k===t);if(!it)return'';const n=locked(it.need)?it.need:conv&&locked(it.convNeed)?it.convNeed:'';return n?RS[n].n:''}
 function bridgeList(){const out=[];for(const b of bases)for(const f of b.fac)if(f.br&&f.built)out.push(f.br);return out}
 return{bridgeList,broadcast,lockOf,open,close,tick,RS,R,ITEMS,get st(){return st},pick,place:ev=>place(ev||{}),update,researchers}})();
