'use strict';
/* ================= city ================= */
// Phase-1 note: everything about a building lives in MODELS (pure data) and planModel (pure layout).
// Rendering below is placeholder boxes; a later graphics pass can rebuild visuals from the same plans.
const blds=[],bmap=new Map(),EMPTY=[],sites=[],FH=3.2,NL=3,WT=.3;
const bk=(i,j)=>i*10007+j;
function bucketAdd(map,o,x0,z0,x1,z1){for(let i=Math.floor(x0/BG);i<=Math.floor(x1/BG);i++)for(let j=Math.floor(z0/BG);j<=Math.floor(z1/BG);j++){const k=bk(i,j);let l=map.get(k);if(!l)map.set(k,l=[]);l.push(o)}}
const bucket=(map,x,z)=>map.get(bk(Math.floor(x/BG),Math.floor(z/BG)))||EMPTY;
function addCol(b){b.lv=b.lv||0;bucketAdd(bmap,b,b.x-b.hw-1,b.z-b.hd-1,b.x+b.hw+1,b.z+b.hd+1);blds.push(b)}
const near=(x,z)=>bucket(bmap,x,z);
const houses=[],hmap=new Map(),smap=new Map(),dmap=new Map(),doors=[],wins=[],stairs=[];
const inR=(r,x,z)=>x>=r.x0&&x<=r.x1&&z>=r.z0&&z<=r.z1;
const houseAt=(x,z)=>{for(const B of bucket(hmap,x,z))if(Math.abs(x-B.x)<B.hw&&Math.abs(z-B.z)<B.hd)return B;return null};
function roomAt(x,z,lv=0){const B=houseAt(x,z);if(B)for(const s of B.rooms)if(s.lv===lv)for(const r of s.rects)if(inR(r,x,z))return s;return null}
const stT=(st,x,z)=>st.up==='N'?(st.z1-z)/(st.z1-st.z0):st.up==='S'?(z-st.z0)/(st.z1-st.z0):st.up==='E'?(x-st.x0)/(st.x1-st.x0):(st.x1-x)/(st.x1-st.x0);
function stairFor(x,z,lv){for(const st of bucket(smap,x,z))if((st.lv===lv||st.lv+1===lv)&&inR(st,x,z))return st;return null}
// mode 0: people walking (they open doors) · 1: line of sight (glass is see-through, shut doors are not) · 2: zombies walking
function solid(x,z,p=0,lv=0,mode=0){if(Math.abs(x)>HALF-2||Math.abs(z)>HALF-2)return true;if(lv===0&&mode!==1&&TER.wet(x,z))return true;
 if(lv>0){const rm=roomAt(x,z,lv);if(!rm||lv>rm.B.top)return true;if(mode!==1&&!floorOK(x,z,lv))return true;if(mode!==1)for(const st of bucket(smap,x,z))if(st.lv===lv-1&&inR(st,x,z)&&stT(st,x,z)<.7)return true}
 for(const b of near(x,z)){if(b.lv!==lv)continue;if(b.wallP&&(mode===1?b.ns:b.nw))continue;if(b.door){if(mode===0||b.door.open||b.door.broken)continue}else if(b.win){if(mode===1||(b.win.broken&&lv===0))continue}
  if(Math.abs(x-b.x)<b.hw+p&&Math.abs(z-b.z)<b.hd+p)return true}return false}
function los(a,b){const lv=a.lv||0;if(lv!==(b.lv||0))return false;const d=dist(a,b),n=Math.ceil(d/.5);for(let i=1;i<n;i++){const t=i/n;if(solid(a.x+(b.x-a.x)*t,a.z+(b.z-a.z)*t,0,lv,1))return false}return true}
const avoid=[{x:0,z:0,r:30}];FL.slice(0,3).forEach(f=>avoid.push({...FAC[f].home,r:32}));
// blocked: keep clear for camps, and too steep or wet to build on
const blocked=(x,z,r)=>avoid.some(a=>Math.hypot(a.x-x,a.z-z)<a.r+r)||TER.rough(x,z,r)>1.6||TER.wet(x,z);
const BC=[0x8a8478,0x7a6e62,0x9a8e7c,0x6e7474,0x8a6a58,0x7a746a];
function addB(x,z,w,d,h){const c=pick(BC),cc=pick([0x8a8680,0x9a948a,0x7a766e,0xa8a294]);
 if(h<9){MID=11;sAdd(STAT,BOX,x,h/2,z,w,h,d,c);MID=4;sAdd(STAT,BOX,x,h+.25,z,w+.3,.5,d+.3,cc);MID=13;sAdd(STAT,BOX,x,h+.52,z,w-.3,.04,d-.3,0x4a4844);MID=0;addCol({x,z,hw:w/2,hd:d/2,h});return}
 MID=20;sAdd(STAT,BOX,x,2.2,z,w+.1,4.4,d+.1,pick([0x5a4a3a,0x3a3a3c,0x6a5a48,0x4a3a2e]));MID=11;sAdd(STAT,BOX,x,4.4+(h-4.4)/2,z,w,h-4.4,d,c);
 MID=4;sAdd(STAT,BOX,x,4.5,z,w+.45,.25,d+.45,cc);for(const[a,b,ww,dd]of[[0,-d/2,w+.5,.45],[0,d/2,w+.5,.45],[-w/2,0,.45,d+.5],[w/2,0,.45,d+.5]])sAdd(STAT,BOX,x+a,h+.35,z+b,ww,.7,dd,cc);
 MID=13;sAdd(STAT,BOX,x,h+.03,z,w-.2,.06,d-.2,0x4a4844);
 for(const[sx,sz]of[[0,1],[0,-1],[1,0],[-1,0]].sort(()=>Math.random()-.5).slice(0,1+Math.floor(R(0,2)))){const L=(sx?d:w)-1;for(let u=-L/2+1.6;u<L/2-1;u+=3.2){if(Math.random()<.35)continue;const col=pick([0x8a2a24,0x2a4a6a,0x3a5a3a,0xb8a050,0x6a2a4a,0xc86a2a]);
   const ax=x+(sx?sx*(w/2+.65):u),az=z+(sz?sz*(d/2+.65):u);MID=21;sAdd(STAT,BOX,ax,3.78,az,sx?1.3:2.8,.1,sx?2.8:1.3,col);sAdd(STAT,BOX,ax+sx*.62,3.5,az+sz*.62,sx?.06:2.8,.5,sx?2.8:.06,col)}}
 MID=9;if(Math.random()<.7){const rx=x+R(-w/4,w/4),rz=z+R(-d/4,d/4);for(const a of[-.8,.8])for(const b of[-.8,.8])sAdd(STAT,BOX,rx+a,h+1,rz+b,.14,2,.14,0x3a3a36);MID=7;sAdd(STAT,BOX,rx,h+2.9,rz,2.2,1.8,2.2,0x6a5038);sAdd(STAT,BOX,rx,h+3.95,rz,1.7,.3,1.7,0x5a4430);MID=9}
 for(let i=0;i<2+Math.floor(R(0,3));i++)sAdd(STAT,BOX,x+R(-w/2+1.5,w/2-1.5),h+.45,z+R(-d/2+1.5,d/2-1.5),1.2,.8,.9,pick([0xa8a8a0,0x9a9a92]));
 MID=4;sAdd(STAT,BOX,x+R(-w/4,w/4),h+1.3,z+R(-d/4,d/4),2.6,2.6,2.4,cc);MID=9;if(Math.random()<.5)sAdd(STAT,BOX,x+R(-w/3,w/3),h+3.5,z+R(-d/3,d/3),.08,5,.08,0x2a2a2a);
 if(h>12&&Math.random()<.65){const sx=Math.random()<.5?(Math.random()<.5?1:-1):0,sz=sx?0:(Math.random()<.5?1:-1),q=(v,o)=>(Math.round((v+o)/2.5-.5)+.5)*2.5,
   px=sx?x+sx*(w/2+.62):q(x,R(-w/4,w/4)),pz=sz?z+sz*(d/2+.62):q(z,R(-d/4,d/4)),ax=sx?0:1,az=sx?1:0;let k=0;
  for(let y=4.15;y<h-1.5;y+=3.2,k++){sAdd(STAT,BOX,px,y,pz,sx?1.2:3.8,.06,sx?3.8:1.2,0x2a2a28);sAdd(STAT,BOX,px+sx*.58,y+.95,pz+sz*.58,sx?.05:3.8,.05,sx?3.8:.05,0x2a2a28);
   for(const e of[-1.85,1.85])sAdd(STAT,BOX,px+sx*.58+ax*e,y+.5,pz+sz*.58+az*e,.05,1,.05,0x2a2a28);
   if(y+3.2<h-1.5){const dd=k%2?1:-1;slantBox(STAT,[px+ax*dd*1.6+sx*.25,y+.05,pz+az*dd*1.6+sz*.25],[px-ax*dd*1.3+sx*.25,y+3.15,pz-az*dd*1.3+sz*.25],.6,.08,0x2a2a28,9)}}}
 MID=0;addCol({x,z,hw:w/2,hd:d/2,h})}
const roll=t=>{const st=Z();for(const k in t){const[a,b]=t[k];st[k]=Math.round(R(a,b))}return st};

/* ---- the ten building models. Local metres, front door faces +z (the S side).
   rooms: [id, type, x0,z0,x1,z1, ...more rects]; '$' type = the shop's own kind.
   links: [roomA, roomB, doorPos?]; ext: [room, side, doorPos?, wide?]; stairs: [x0,z0,x1,z1, upDir] from that floor up one. ---- */
const MODELS=[
 {name:'Bungalow',W:12,D:10,roof:'gable',floors:[
  {rooms:[['liv','living',0,5,7,10],['kit','kitchen',7,5,12,10],['bed','bedroom',0,0,4.5,5],['hal','hall',4.5,2.4,7,5],['bth','bath',4.5,0,7,2.4],['bd2','bedroom',7,0,12,5]],
   links:[['liv','kit'],['liv','hal'],['hal','bed'],['hal','bth'],['hal','bd2']],ext:[['liv','S'],['kit','E']]}]},
 {name:'Two-story house',W:12.4,D:11,roof:'gable',floors:[
  {rooms:[['din','dining',0,0,8,5],['liv','living',0,5,8,11],['hal','hall',8,0,12.4,8.6],['kit','kitchen',8,8.6,12.4,11]],
   links:[['din','hal'],['liv','hal'],['hal','kit'],['liv','din'],['liv','kit']],ext:[['liv','S'],['din','N']],stairs:[[10.2,2.6,12.4,6.6,'N']]},
  {rooms:[['bd1','bedroom',0,0,8,5.5],['bd2','bedroom',0,5.5,8,11],['hal','hall',8,0,12.4,8.6],['bth','bath',8,8.6,12.4,11]],
   links:[['bd1','hal'],['bd2','hal'],['hal','bth']]}]},
 {name:'Ranch with garage',W:13,D:12,roof:'flat',floors:[
  {rooms:[['liv','living',0,6,8,12],['gar','garage',8,6,13,12],['kit','kitchen',0,0,4,6],['hal','hall',4,3.5,8,6],['bed','bedroom',4,0,8,3.5]],
   links:[['liv','kit'],['liv','hal'],['hal','bed'],['hal','kit'],['liv','gar']],ext:[['liv','S'],['gar','S',null,1],['kit','W']]}]},
 {name:'Duplex',W:13,D:10,roof:'gable',floors:[
  {rooms:[['lvA','living',0,4.5,6.5,10],['bdA','bedroom',0,0,3.5,4.5],['ktA','kitchen',3.5,2.2,6.5,4.5],['btA','bath',3.5,0,6.5,2.2],
          ['lvB','living',6.5,4.5,13,10],['bdB','bedroom',9.5,0,13,4.5],['ktB','kitchen',6.5,2.2,9.5,4.5],['btB','bath',6.5,0,9.5,2.2]],
   links:[['lvA','bdA'],['lvA','ktA'],['ktA','btA'],['lvB','bdB'],['lvB','ktB'],['ktB','btB']],ext:[['lvA','S'],['lvB','S'],['bdA','N'],['bdB','N']]}]},
 {name:'Townhouse',W:8.4,D:13,roof:'gable',floors:[
  {rooms:[['kit','kitchen',0,0,4,8.6],['hal','hall',4,0,8.4,8.6],['liv','living',0,8.6,8.4,13]],
   links:[['kit','hal'],['hal','liv'],['kit','liv']],ext:[['liv','S'],['kit','N']],stairs:[[6.2,2.6,8.4,6.6,'N']]},
  {rooms:[['bd1','bedroom',0,0,4,5],['bth','bath',0,5,4,8.6],['hal','hall',4,0,8.4,8.6],['bd2','bedroom',0,8.6,8.4,13]],
   links:[['hal','bd1',1.3],['bd1','bth'],['bth','bd2']],stairs:[[4,2.6,6.2,6.6,'S']]},
  {rooms:[['bd3','bedroom',0,0,4,8.6],['hal','hall',4,0,8.4,8.6],['off','office',0,8.6,8.4,13]],
   links:[['hal','bd3',1.3],['hal','off']]}]},
 {name:'Corner store',W:13,D:13,roof:'flat',floors:[
  {rooms:[['shp','$',0,4,8.6,13,8.6,8.6,13,13],['stk','stockroom',0,0,8.6,4],['hal','hall',8.6,0,13,8.6]],
   links:[['shp','hal'],['stk','hal'],['shp','stk']],ext:[['shp','S',null,1],['hal','E',1.3]],stairs:[[10.8,2.6,13,6.6,'N']]},
  {rooms:[['kit','kitchen',0,0,8.6,4],['liv','living',0,4,8.6,13],['hal','hall',8.6,0,13,8.6],['bed','bedroom',8.6,8.6,13,13]],
   links:[['kit','hal'],['liv','hal'],['hal','bed'],['liv','kit']]}]},
 {name:'Shop',W:12,D:12,roof:'flat',floors:[
  {rooms:[['flr','$',0,4,12,12],['stk','stockroom',0,0,7,4],['off','office',7,0,12,4]],
   links:[['flr','stk'],['flr','off']],ext:[['flr','S',null,1],['stk','N']]}]},
 {name:'Gun shop',W:11,D:12,roof:'flat',winSides:'S',floors:[
  {rooms:[['flr','$',0,5,11,12],['arm','stockroom',0,0,6,5],['off','office',6,0,11,5]],
   links:[['flr','arm'],['flr','off'],['arm','off']],ext:[['flr','S',null,1],['arm','W']]}]},
 {name:'Apartment block',W:26,D:18,roof:'flat',floors:[
  {rooms:[['lob','hall',10.8,0,15.2,18],['lA','living',0,9,10.8,18],['kA','kitchen',0,4.5,5.4,9],['bA','bath',5.4,4.5,10.8,9],['dA','bedroom',0,0,10.8,4.5],
          ['lB','living',15.2,9,26,18],['kB','kitchen',20.6,4.5,26,9],['bB','bath',15.2,4.5,20.6,9],['dB','bedroom',15.2,0,26,4.5]],
   links:[['lob','lA',13.5],['lob','lB',13.5],['lA','kA'],['lA','bA'],['kA','dA'],['lB','kB'],['lB','bB'],['kB','dB']],ext:[['lob','S',null,1],['lob','N']],stairs:[[13,2.6,15.2,6.6,'N']]},
  {rooms:[['hal','hall',10.8,0,15.2,9],['dA','bedroom',0,0,10.8,4.5],['kA','kitchen',0,4.5,5.4,9],['bA','bath',5.4,4.5,10.8,9],['lA','living',0,9,13,18],
          ['dB','bedroom',15.2,0,26,4.5],['kB','kitchen',20.6,4.5,26,9],['bB','bath',15.2,4.5,20.6,9],['lB','living',13,9,26,18]],
   links:[['hal','dA',1.3],['hal','dB',1.3],['dA','kA'],['kA','lA'],['lA','bA'],['dB','kB'],['kB','lB'],['lB','bB']],stairs:[[10.8,2.6,13,6.6,'S']]},
  {rooms:[['hal','hall',10.8,0,15.2,9],['dA','bedroom',0,0,10.8,4.5],['kA','kitchen',0,4.5,5.4,9],['eA','hall',5.4,4.5,10.8,9],['lA','living',0,9,13,18],
          ['dB','bedroom',15.2,0,26,4.5],['kB','kitchen',20.6,4.5,26,9],['bB','bath',15.2,4.5,20.6,9],['lB','living',13,9,26,18]],
   links:[['hal','eA',7.8],['eA','dA'],['eA','kA'],['eA','lA'],['hal','dB'],['dB','kB'],['kB','lB'],['lB','bB']]}]},
 {name:'Warehouse',W:26,D:18,roof:'flat',floors:[
  {rooms:[['cor','hall',0,0,4.4,8.6],['flr','$',4.4,0,26,18,0,8.6,4.4,18]],
   links:[['cor','flr']],ext:[['flr','S',null,1],['flr','E',null,1],['cor','N']],stairs:[[0,2.6,2.2,6.6,'N']]},
  {rooms:[['cor','hall',0,0,4.4,8.6],['off','office',4.4,0,12,8.6],['stk','stockroom',12,0,18,8.6]],
   links:[['cor','off'],['off','stk']]}]}
];
const KMODEL={house:[0,0,1,1,1,2,3,4],grocery:[5],pharmacy:[6],hardware:[6],gunshop:[7],apartment:[8],warehouse:[9]};
// turn a model into walls, doors, windows and rooms (local coordinates; pure data)
const rectsOf=r=>{const o=[];for(let k=2;k<r.length;k+=4)o.push({x0:r[k],z0:r[k+1],x1:r[k+2],z1:r[k+3]});return o};
// walls are found by rasterising the room plan at 10 cm and tracing every edge between two different labels
// (-1 outside, -2 open void above a lower floor). Cached per model, since it is the same for every copy.
function modelRuns(M){if(M._runs)return M._runs;const RS=10,NX=Math.round(M.W*RS),NZ=Math.round(M.D*RS);let foot=null;
 return M._runs=M.floors.map((F,lv)=>{const lab=new Int16Array(NX*NZ).fill(-1);
  if(lv>0)for(let k=0;k<lab.length;k++)if(foot[k]>=0)lab[k]=-2;
  F.rooms.forEach((r,i)=>{for(const q of rectsOf(r))for(let a=Math.round(q.x0*RS);a<Math.round(q.x1*RS);a++)for(let b=Math.round(q.z0*RS);b<Math.round(q.z1*RS);b++)lab[a*NZ+b]=i});
  if(lv===0)foot=lab;
  const L=(i,j)=>i<0||j<0||i>=NX||j>=NZ?-1:lab[i*NZ+j],runs=[];
  for(const h of[false,true]){const NI=h?NZ:NX,NJ=h?NX:NZ;for(let i=0;i<=NI;i++){let cur=null;for(let j=0;j<=NJ;j++){
   const A=j<NJ?(h?L(j,i-1):L(i-1,j)):-9,Bq=j<NJ?(h?L(j,i):L(i,j)):-9,wall=j<NJ&&A!==Bq;
   if(cur&&(!wall||cur.A!==A||cur.B!==Bq)){cur.b=j/RS;runs.push(cur);cur=null}
   if(wall&&!cur)cur={h,f:i/RS,a:j/RS,A,B:Bq}}}}
  return runs})}
function planModel(M,kind){const all=modelRuns(M);
 return M.floors.map((F,lv)=>{const runs=all[lv].map(r=>({...r,ops:[]}));
  const rooms=F.rooms.map(r=>({id:r[0],t:r[1]==='$'?kind:r[1],rects:rectsOf(r)}));
  const idx=id=>rooms.findIndex(r=>r.id===id),len=r=>r.b-r.a,fits=(r,pos)=>pos!=null&&pos>=r.a+1.1&&pos<=r.b-1.1;
  const pickRun=(c,pos)=>{if(!c.length)return null;const r=c.find(r=>fits(r,pos));return r||c.sort((p,q)=>len(q)-len(p))[0]};
  for(const[a,b,pos]of F.links||[]){const ia=idx(a),ib=idx(b),r=pickRun(runs.filter(r=>(r.A===ia&&r.B===ib)||(r.A===ib&&r.B===ia)),pos);if(r&&len(r)>=2.3)r.ops.push({c:fits(r,pos)?pos:(r.a+r.b)/2,w:1.9,k:'door'})}
  for(const[a,side,pos,wide]of F.ext||[]){const ia=idx(a),h=side==='N'||side==='S',lo=side==='N'||side==='W';
   const r=pickRun(runs.filter(r=>r.h===h&&(lo?r.A===-1&&r.B===ia:r.A===ia&&r.B===-1)),pos);if(r)r.ops.push({c:fits(r,pos)?pos:(r.a+r.b)/2,w:wide?2.8:1.9,k:'door',ext:1})}
  for(const r of runs){const ext=r.A===-1||r.B===-1,vo=r.A===-2||r.B===-2;
   if(vo&&!ext){r.rail=true;continue}if(!ext)continue;if(vo){r.facade=true;continue}
   const side=r.h?(r.A===-1?'N':'S'):(r.A===-1?'W':'E');r.side=side;
   if(M.winSides&&!M.winSides.includes(side))continue;const n=Math.floor(len(r)/3.6);
   for(let k=0;k<n;k++){const c=r.a+len(r)*(k+.5)/n;if(c-r.a<1.2||r.b-c<1.2||r.ops.some(o=>Math.abs(o.c-c)<o.w/2+1))continue;if(Math.random()<.7)r.ops.push({c,w:1.3,k:'win'})}}
  return{rooms,runs,stairs:(F.stairs||[]).map(s=>({x0:s[0],z0:s[1],x1:s[2],z1:s[3],up:s[4]}))}})}
/* ---- placing a planned building in the world ---- */
const WALLC=[0xb8ad98,0x9aa3a0,0xa89480,0xc2b59a,0x8c8a80,0x9c8f84,0x7f8c94,0xb09a86],ICOL=0xd6cfbd,ROOFC=[0x5a3a30,0x3c4450,0x6a4a38,0x4a4a46,0x7a4030,0x3a4a3a];
const FLOORC={house:0x6b5038,apartment:0x6b5a48,grocery:0x8a8a82,pharmacy:0x9a9a94,gunshop:0x4e4640,hardware:0x5a5852,warehouse:0x4a4a46};
const PRISM=(()=>{const v=[-.5,0,-.5,.5,0,-.5,.5,1,0, -.5,0,-.5,.5,1,0,-.5,1,0, .5,0,.5,-.5,0,.5,-.5,1,0, .5,0,.5,-.5,1,0,.5,1,0, -.5,0,-.5,-.5,1,0,-.5,0,.5, .5,0,.5,.5,1,0,.5,0,-.5];
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(v,3));g.computeVertexNormals();return g})();
