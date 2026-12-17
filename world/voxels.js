'use strict';
/* ================= voxel world: walls, upper floors and roofs are grids of blocks made of real materials ================= */
// hp: hits per block · pen: what a bullet loses going through (99 stops it) · span: how far blocks hold out sideways with nothing under them
// thr: if a storey keeps less than this share of its wall blocks, everything above it comes down · melee: damage per swing
const MATS={
 1:{n:'brick',hp:10,pen:99,span:4,thr:.5,melee:1,inner:0x6a3a2c,deb:[0x8a4a36,0x6e4436,0x9a8a7a]},
 2:{n:'wood siding',hp:5,pen:3,span:10,thr:.55,melee:3,inner:0x7a6248,deb:[0x8a7050,0x6a5038,0xb8a888]},
 3:{n:'drywall',hp:3,pen:1,span:10,thr:.6,melee:3,inner:0x8a7258,deb:[0xd6cfbd,0xb8b0a0]},
 4:{n:'concrete',hp:16,pen:99,span:14,thr:.35,melee:.4,inner:0x5a5852,deb:[0x8c8a84,0x6a6862]},
 7:{n:'wood',hp:5,pen:3,span:10,thr:.55,melee:3,inner:0x5a4430,deb:[0x6b5038,0x5a4430]},
 8:{n:'roofing',hp:4,pen:3,span:10,thr:.55,melee:3,inner:0x6b5038,deb:[0x4a3a34,0x6b5038]},
 14:{n:'cinder block',hp:8,pen:99,span:3,thr:.5,melee:1,inner:0x5e5a52,deb:[0x9a968c,0x7e7a72,0x6a665e]},
 15:{n:'stucco over brick',hp:9,pen:99,span:4,thr:.5,melee:1,inner:0x8a4a36,deb:[0xc2b59a,0x8a4a36]}};
const WPAL={1:[0x8a4a36,0x7a3e30,0x96583e,0x7e4a3a,0x9a5a40],2:[0xa8b0a8,0xc2b59a,0x8c9aa0,0xb8a888,0x9a8470,0xd0c8b4,0x7d8f7a,0x6a7a8a],
 4:[0x8c8a84,0x9a968c,0x7e7c76,0xa49e90],14:[0x9a968c,0x8a8680,0xa8a296],15:[0xc2b59a,0xd0c4a8,0xb8ad98,0xc8b08a,0xa8b0a0]};
const VC=.25,SC=.5,PCS=[],pmap=new Map(),CHK=new Map(),CHS=CELL*2,VDIRTY=new Set(),BDIRTY=new Set(),SETTLE=new Set();
const VMAT=voxMat(),VDEP=cutPatch(new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking}));
const chunkOf=(x,z)=>{const k=Math.floor((x+HALF)/CHS)*100+Math.floor((z+HALF)/CHS);let c=CHK.get(k);if(!c)CHK.set(k,c={k,pcs:[],mesh:null,dirty:true});return c};
const intPiece=p=>p.B&&((p.kind==='w'&&p.col===ICOL)||(p.kind==='f'&&!p.roof&&p.lv>0));
const ichunk=B=>{let c=CHK.get('i'+B.id);if(!c){CHK.set('i'+B.id,c={k:'i'+B.id,pcs:[],mesh:null,dirty:true,B});B.ich=c}return c};
function regPiece(p){PCS.push(p);bucketAdd(pmap,p,p.x0,p.z0,p.x1,p.z1);p.chunk=intPiece(p)?ichunk(p.B):chunkOf((p.x0+p.x1)/2,(p.z0+p.z1)/2);p.chunk.pcs.push(p);if(p.B)p.B.pieces.push(p)}
function wallPiece(horiz,fixed,u0,u1,lv,h0,h1,col,coll,B,rail){const l=u1-u0,h=h1-h0,cols=Math.max(1,Math.round(l/VC)),rows=Math.max(1,Math.round(h/VC)),mat=rail?7:col===ICOL?3:B?B.wm:4;
 const p={kind:'w',horiz,fixed,u0,u1,lv,y0:lv*FH,h0,h1,cols,rows,cw:l/cols,ch:h/rows,hp:null,mat,mhp:MATS[mat].hp,col,cut:CUTV,coll,rail:!!rail,B,boxes:[],
  x0:horiz?u0:fixed-WT/2,x1:horiz?u1:fixed+WT/2,z0:horiz?fixed-WT/2:u0,z1:horiz?fixed+WT/2:u1};
 regPiece(p);if(coll)pieceCols(p);if(coll&&!rail&&B){B.sup0[lv]+=cols*rows;B.sup[lv]+=cols*rows}return p}
function slabPiece(x0,z0,x1,z1,y0,t,lv,col,mat,B,roof){const cols=Math.max(1,Math.round((x1-x0)/SC)),rows=Math.max(1,Math.round((z1-z0)/SC));
 const p={kind:'f',x0,z0,x1,z1,y0,t,lv,cols,rows,cw:(x1-x0)/cols,cd:(z1-z0)/rows,hp:null,mat,mhp:MATS[mat].hp,col,cut:CUTV,B,roof:!!roof,lost:0};regPiece(p);return p}
function removeCol(b){for(let i=Math.floor((b.x-b.hw-1)/BG);i<=Math.floor((b.x+b.hw+1)/BG);i++)for(let j=Math.floor((b.z-b.hd-1)/BG);j<=Math.floor((b.z+b.hd+1)/BG);j++){const l=bmap.get(bk(i,j));if(l){const k=l.indexOf(b);if(k>=0)l.splice(k,1)}}}
// colliders follow the blocks: a column stops people if anything below 2 m stands, and stops sight if anything at eye height stands
function pieceCols(p){if(p.kind!=='w')return;for(const b of p.boxes)removeCol(b);p.boxes.length=0;if(!p.coll)return;
 const b0=o=>{bucketAdd(bmap,o,o.x-o.hw-1,o.z-o.hd-1,o.x+o.hw+1,o.z+o.hd+1);p.boxes.push(o)};
 const add=(c0,c1,nw,ns)=>{const a=p.u0+c0*p.cw,b=p.u0+c1*p.cw,m=(a+b)/2,l=b-a;b0({x:p.horiz?m:p.fixed,z:p.horiz?p.fixed:m,hw:(p.horiz?l:WT)/2,hd:(p.horiz?WT:l)/2,lv:p.lv,wallP:p,nw,ns})};
 if(!p.hp){const o={x:p.horiz?(p.u0+p.u1)/2:p.fixed,z:p.horiz?p.fixed:(p.u0+p.u1)/2,hw:p.horiz?(p.u1-p.u0)/2:WT/2,hd:p.horiz?WT/2:(p.u1-p.u0)/2,lv:p.lv,wallP:p,nw:false,ns:p.rail};addCol(o);p.boxes.push(o);return}
 let run=0,st=0;
 for(let c=0;c<=p.cols;c++){let s=0;if(c<p.cols)for(let r=0;r<p.rows;r++){if(!p.hp[r*p.cols+c])continue;const y=p.h0+(r+.5)*p.ch;if(y<2)s|=1;if(y>1.1&&y<1.9&&!p.rail)s|=2}
  if(s!==st){if(st)add(run,c,!(st&1),!(st&2));st=s;run=c}}}
const cellW=(p,c,r)=>{if(p.kind==='f')return{x:p.x0+(c+.5)*p.cw,y:p.y0+p.t/2,z:p.z0+(r+.5)*p.cd};const u=p.u0+(c+.5)*p.cw;return{x:p.horiz?u:p.fixed,y:p.y0+p.h0+(r+.5)*p.ch,z:p.horiz?p.fixed:u}};
// walking on upper floors needs floor under your feet
function floorOK(x,z,lv){for(const p of bucket(pmap,x,z)){if(p.kind!=='f'||p.lv!==lv||p.roof||x<p.x0||x>p.x1||z<p.z0||z>p.z1)continue;if(!p.hp)return true;
  return p.hp[clamp(Math.floor((z-p.z0)/p.cd),0,p.rows-1)*p.cols+clamp(Math.floor((x-p.x0)/p.cw),0,p.cols-1)]>0}return true}
// meshing: an untouched piece is one box; a damaged one is runs of blocks, cracked ones showing what's underneath
let VA=null,VMAP=null;const VCOL=new THREE.Color(),VCR=new THREE.Color();
const FACES=[[1,0,0,1,0,1,1,0,0,1,1,0,1,1,1],[-1,0,0,0,0,0,0,0,1,0,1,1,0,1,0],[0,1,0,0,1,1,1,1,1,1,1,0,0,1,0],[0,-1,0,0,0,0,1,0,0,1,0,1,0,0,1],[0,0,1,0,0,1,1,0,1,1,1,1,0,1,1],[0,0,-1,1,0,0,0,0,0,0,1,0,1,1,0]];
// a wall face that looks into a room is painted plaster, wallpaper or tile; cracked blocks show the structure under it
let VFX=-1,VFN=null,VFP=null,VCRK=false,VSKIP=-1;
function vbox(x0,y0,z0,x1,y1,z1,cc,mat,cut){const X=[x0,x1],Y=[y0,y1],Zs=[z0,z1];
 for(let fi=0;fi<6;fi++){const f=FACES[fi];if(fi===VSKIP)continue;let c=cc,m=mat;if(VFX>=0&&f[VFX]!==0&&!VCRK){const o=f[VFX]<0?VFN:VFP;if(o){c=o[0];m=o[1]}}
  for(const k of[0,1,2,0,2,3]){const x=X[f[3+k*3]],y=Y[f[4+k*3]],z=Zs[f[5+k*3]];VA.p.push(x,y,z);VA.n.push(f[0],f[1],f[2]);VA.c.push(c.r,c.g,c.b);VA.a.push(cut);VMAP(x,y,z);VA.m.push(m)}}}
const RPAL={living:[0xcfc3a8,0xb9c4b0,0xd2b8a0,0xc8c0b8,0xa8b4a0],bedroom:[0xb8c4cc,0xc8b8c4,0xd0c8b0,0xa8b8c0,0xd8c8b8],kitchen:[0xd8cc9c,0xc8d0b0,0xe0d4b8],bath:[0xd8dcd8,0xb8ccd0,0xe0d8d0],dining:[0xc8b090,0xd0c4b0,0xb8a888],hall:[0xc0b098,0xd0c4b0,0xc8c0b0],office:[0xc8ccc8,0xb8c0c8]};
const CEIL=[LIN(0xd8d4c8),3];
function roomFace(rm){if(rm.wallF!==undefined)return rm.wallF;const pal=RPAL[rm.t],hs=Math.abs(Math.round(rm.B.x*7+rm.B.z*13))+rm.id*5;
 rm.wallF=pal?[LIN(pal[hs%pal.length]),rm.t==='bath'||rm.t==='kitchen'?17:hs%3===0?16:3]:rm.t==='garage'||rm.t==='stockroom'?null:[LIN(0xcfcbc0),3];return rm.wallF}
const SHD=new THREE.Color();
// ---- deco: frames, sills, lintels, shutters, boards, steps, gutters, chimneys, roof gear. Each item hangs on one block
// of a wall or slab piece and is gone as soon as that block is.
const TRIMC=[0xe8e4da,0xe0d8c4,0xe8e4da,0x3a4a3a,0x5a4030,0x8a8a84,0xd8d0bc],SHUTC=[0x2f4a36,0x2a3448,0x262626,0x6a2a24,0xd8d4c8,0x4a5a6a],DC=new THREE.Color();
function deco(p,r,c,b,col,mat){if(!p)return;(p.deco||(p.deco=[])).push({r:Math.min(p.rows-1,Math.max(0,r|0)),c:Math.min(p.cols-1,Math.max(0,c|0)),b,col,mat})}
function dbox(horiz,fixed,u0,u1,y0,y1,n0,n1){const a=Math.min(n0,n1),b=Math.max(n0,n1);return horiz?[u0,y0,fixed+a,u1,y1,fixed+b]:[fixed+a,y0,u0,fixed+b,y1,u1]}
function cellAt(p,x,z){return p.kind==='w'?[0,Math.floor(((p.horiz?x:z)-p.u0)/p.cw)]:[Math.floor((z-p.z0)/p.cd),Math.floor((x-p.x0)/p.cw)]}
function decoMesh(p){VFX=-1;VCRK=false;VMAP=(x,y,z)=>VA.v.push(x*8,y*8,z*8);
 for(const d of p.deco){if(p.hp&&p.hp[d.r*p.cols+d.c]===0)continue;DC.setHex(d.col).convertSRGBToLinear();const b=d.b;
  VSKIP=p.kind==='w'?(p.horiz?((b[2]+b[5])/2>p.fixed?5:4):((b[0]+b[3])/2>p.fixed?1:0)):(b[1]<=p.y0+p.t+.02?3:-1);vbox(b[0],b[1],b[2],b[3],b[4],b[5],DC,d.mat,p.cut)}VSKIP=-1}
function pieceMesh(p){pieceMesh0(p);if(p.deco)decoMesh(p)}
const WV=[new THREE.Vector3(),new THREE.Vector3(),new THREE.Vector3(),new THREE.Vector3()];
function vtri(a,b,c,n,col,m,cut){WV[0].subVectors(b,a);WV[1].subVectors(c,a);WV[0].cross(WV[1]);if(WV[0].dot(n)<0){const t=b;b=c;c=t}
 for(const q of[a,b,c]){VA.p.push(q.x,q.y,q.z);VA.n.push(n.x,n.y,n.z);VA.c.push(col.r,col.g,col.b);VA.a.push(cut);VMAP(q.x,q.y,q.z);VA.m.push(m)}}
const GV=[...Array(6)].map(()=>new THREE.Vector3()),GNV=new THREE.Vector3();
function gableMesh(p,shade){const Y0=p.y0,Y1=p.y0+p.t,ny=Math.max(1,Math.round(p.t/.125)),ax=p.gab===1;VMAP=(x,y,z)=>VA.v.push((x-p.x0)/p.cw*4,(y-Y0)/p.t*ny,(z-p.z0)/p.cd*4);
 const NA=ax?p.cols:p.rows,NB=ax?p.rows:p.cols,lA=ax?p.cw:p.cd,lB=ax?p.cd:p.cw,A0=ax?p.x0:p.z0,B0=ax?p.z0:p.x0;
 const hpAt=(a,b)=>!p.hp?p.mhp:ax?p.hp[b*p.cols+a]:p.hp[a*p.cols+b];
 const W=(i,s,y,t)=>ax?GV[i].set(s,y,t):GV[i].set(t,y,s),Nn=(s,y,t)=>(ax?GNV.set(s,y,t):GNV.set(t,y,s)).normalize();
 for(let b=0;b<NB;b++){const edge=b===0||b===NB-1;let a0=0,cl=-1;
  for(let a=0;a<=NA;a++){const v=a<NA?hpAt(a,b):0,k=v===0?0:v<=p.mhp*.55?2:1;if(k===cl)continue;
   if(cl>0){const s0=A0+a0*lA,s1=A0+a*lA,t0=B0+b*lB,t1=t0+lB,col=shade(cl,b),cut=p.cut,m=p.mat,bc=VCRK?col:CEIL[0],bm=VCRK?m:CEIL[1];
    if(!edge){if(ax)vbox(s0,Y0,t0,s1,Y1,t1,col,m,cut);else vbox(t0,Y0,s0,t1,Y1,s1,col,m,cut)}
    else{const ridge=NB===1,out=b===0?t0:t1,inn=b===0?t1:t0,tm=(t0+t1)/2,dt=Math.abs(t1-t0),h=Y1-Y0;
     if(ridge){W(0,s0,Y0,t0);W(1,s1,Y0,t0);W(2,s0,Y1,tm);W(3,s1,Y1,tm);W(4,s0,Y0,t1);W(5,s1,Y0,t1);
      Nn(0,dt/2,-h);vtri(GV[0],GV[1],GV[3],GNV,col,m,cut);vtri(GV[0],GV[3],GV[2],GNV,col,m,cut);
      Nn(0,dt/2,h);vtri(GV[4],GV[5],GV[3],GNV,col,m,cut);vtri(GV[4],GV[3],GV[2],GNV,col,m,cut);
      Nn(0,-1,0);vtri(GV[0],GV[1],GV[5],GNV,bc,bm,cut);vtri(GV[0],GV[5],GV[4],GNV,bc,bm,cut);
      Nn(-1,0,0);vtri(GV[0],GV[2],GV[4],GNV,col,m,cut);Nn(1,0,0);vtri(GV[1],GV[3],GV[5],GNV,col,m,cut)}
     else{const sg=Math.sign(out-inn);W(0,s0,Y0,out);W(1,s1,Y0,out);W(2,s0,Y1,inn);W(3,s1,Y1,inn);W(4,s0,Y0,inn);W(5,s1,Y0,inn);
      Nn(0,dt,sg*h);vtri(GV[0],GV[1],GV[3],GNV,col,m,cut);vtri(GV[0],GV[3],GV[2],GNV,col,m,cut);
      Nn(0,-1,0);vtri(GV[0],GV[1],GV[5],GNV,bc,bm,cut);vtri(GV[0],GV[5],GV[4],GNV,bc,bm,cut);
      Nn(0,0,-sg);vtri(GV[4],GV[5],GV[3],GNV,col,m,cut);vtri(GV[4],GV[3],GV[2],GNV,col,m,cut);
      Nn(-1,0,0);vtri(GV[0],GV[2],GV[4],GNV,col,m,cut);Nn(1,0,0);vtri(GV[1],GV[3],GV[5],GNV,col,m,cut)}}}
   cl=k;a0=a}}}
function pieceMesh0(p){VCOL.setHex(p.col).convertSRGBToLinear();VCR.setHex(MATS[p.mat].inner).convertSRGBToLinear();const t=WT/2;
 const shade=(k,row)=>{VCRK=k===2;return k===2?SHD.copy(VCR).multiplyScalar(.85):SHD.copy(VCOL)};VCRK=false;
 if(p.kind==='w'){const Y=p.y0+p.h0,hz=p.horiz,f0=p.fixed-t;
  if(!p.wf){p.wf=[null,null];if(p.mat!==7){const mx=(p.u0+p.u1)/2;for(const sg of[-1,1]){const rm=roomAt(hz?mx:p.fixed+sg*.4,hz?p.fixed+sg*.4:mx,p.lv);if(rm)p.wf[sg<0?0:1]=roomFace(rm)}}}
  VFX=hz?2:0;VFN=p.wf[0];VFP=p.wf[1];
  VMAP=hz?(x,y,z)=>VA.v.push((x-p.u0)/p.cw*2,(y-Y)/p.ch*2,(z-f0)/WT*2):(x,y,z)=>VA.v.push((x-f0)/WT*2,(y-Y)/p.ch*2,(z-p.u0)/p.cw*2);
  const bx=(a0,a1,y0,y1,c)=>{if(hz)vbox(a0,y0,p.fixed-t,a1,y1,p.fixed+t,c,p.mat,p.cut);else vbox(p.fixed-t,y0,a0,p.fixed+t,y1,a1,c,p.mat,p.cut)};
  if(!p.hp){bx(p.u0,p.u1,Y,p.y0+p.h1,VCOL);VFX=-1;return}
  for(let row=0;row<p.rows;row++){const y0=Y+row*p.ch,y1=y0+p.ch;let c0=0,cl=-1;
   for(let c=0;c<=p.cols;c++){const v=c<p.cols?p.hp[row*p.cols+c]:0,k=v===0?0:v<=p.mhp*.55?2:1;
    if(k!==cl){if(cl>0)bx(p.u0+c0*p.cw,p.u0+c*p.cw,y0,y1,shade(cl,row));cl=k;c0=c}}}VFX=-1}
 else if(p.gab){VFX=1;VFN=CEIL;VFP=null;gableMesh(p,shade);VFX=-1}
 else{VFX=1;VFN=CEIL;VFP=null;const Y0=p.y0,Y1=p.y0+p.t,ny=Math.max(1,Math.round(p.t/.125));VMAP=(x,y,z)=>VA.v.push((x-p.x0)/p.cw*4,(y-Y0)/p.t*ny,(z-p.z0)/p.cd*4);
  if(!p.hp){vbox(p.x0,Y0,p.z0,p.x1,Y1,p.z1,VCOL,p.mat,p.cut);VFX=-1;return}
  for(let r=0;r<p.rows;r++){const z0=p.z0+r*p.cd,z1=z0+p.cd;let c0=0,cl=-1;
   for(let c=0;c<=p.cols;c++){const v=c<p.cols?p.hp[r*p.cols+c]:0,k=v===0?0:v<=p.mhp*.55?2:1;
    if(k!==cl){if(cl>0)vbox(p.x0+c0*p.cw,Y0,z0,p.x0+c*p.cw,Y1,z1,shade(cl,r),p.mat,p.cut);cl=k;c0=c}}}VFX=-1}}
function buildChunk(c){VA={p:[],n:[],c:[],a:[],v:[],m:[]};for(const p of c.pcs)pieceMesh(p);
 const g=new THREE.BufferGeometry(),F=(T,a,n,nz)=>new THREE.BufferAttribute(new T(a),n,!!nz).onUpload(freeArr),nn=new Int8Array(VA.n.length);for(let i=0;i<nn.length;i++)nn[i]=Math.round(VA.n[i]*127);
 g.setAttribute('position',F(Float32Array,VA.p,3));g.setAttribute('normal',new THREE.BufferAttribute(nn,3,true).onUpload(freeArr));
 g.setAttribute('color',F(Float32Array,VA.c,3));g.setAttribute('aCut',F(Int16Array,VA.a,1));g.setAttribute('aVox',F(Float32Array,VA.v,3));g.setAttribute('aMat',F(Uint8Array,VA.m,1));g.computeBoundingSphere();VA=null;
 if(c.mesh){c.mesh.geometry.dispose();c.mesh.geometry=g}else{c.mesh=new THREE.Mesh(g,VMAT);c.mesh.customDepthMaterial=VDEP;c.mesh.castShadow=c.mesh.receiveShadow=true;scene.add(c.mesh)}c.dirty=false}
function piecesNear(x0,z0,x1,z1){const out=new Set();for(let i=Math.floor(x0/BG);i<=Math.floor(x1/BG);i++)for(let j=Math.floor(z0/BG);j<=Math.floor(z1/BG);j++){const l=pmap.get(bk(i,j));if(l)for(const p of l)if(p.x1>=x0&&p.x0<=x1&&p.z1>=z0&&p.z0<=z1)out.add(p)}return out}
const hpOf=p=>p.hp||(p.hp=new Uint8Array(p.cols*p.rows).fill(p.mhp));
function cellGone(p){if(p.kind==='w'){if(p.coll&&!p.rail&&p.B){p.B.sup[p.lv]--;BDIRTY.add(p.B)}if(p.h0<.01&&!p.rail)SETTLE.add(p)}
 else{p.lost++;if(p.B)BDIRTY.add(p.B);if(p.lost>p.cols*p.rows*.55&&!p.caved){p.caved=true;wreck(p,1,Math.min(1,120/(p.cols*p.rows)))}}}
function damageCell(p,c,r,d,vx=0,vz=0){if(c<0||r<0||c>=p.cols||r>=p.rows||d<=0)return false;const H=hpOf(p),i=r*p.cols+c;if(!H[i])return false;
 const v=Math.max(0,H[i]-d);H[i]=v;VDIRTY.add(p);p.chunk.dirty=true;const w=cellW(p,c,r),fy=p.kind==='f'?p.y0-FH+.2:p.y0;
 if(!v){S.blocks=(S.blocks||0)+1;cellGone(p);const m=p.mat,dc=Math.random()<.5?p.col:pick(MATS[m].deb);
  if(m===2||m===7||m===8){let a=c,b=c;const L=1+Math.floor(R(1,4)),dir=Math.random()<.5?-1:1;for(let k=1;k<L;k++){const c2=c+dir*k;if(c2<0||c2>=p.cols||!H[r*p.cols+c2])break;H[r*p.cols+c2]=0;S.blocks++;cellGone(p);if(c2<a)a=c2;if(c2>b)b=c2}
   const w0=cellW(p,a,r),w1=cellW(p,b,r),len=(b-a+1)*(p.kind==='f'?p.cw:p.cw);
   if(p.kind==='f')debris((w0.x+w1.x)/2,w.y,(w0.z+w1.z)/2,dc,vx+R(-1,1),R(.5,2),vz+R(-1,1),Math.max(0,fy),0,m,[len,.035,p.cd*.9],0,0);
   else debris((w0.x+w1.x)/2,w.y,(w0.z+w1.z)/2,p.col,vx+R(-1.5,1.5),R(1,3),vz+R(-1.5,1.5),Math.max(0,fy),0,m,[len,.032,p.ch*.9],p.horiz?0:Math.PI/2,Math.PI/2)}
  else debris(w.x,w.y,w.z,dc,vx+R(-2,2),R(1,4),vz+R(-2,2),Math.max(0,fy),0,m)}
 else if(Math.random()<.5)debris(w.x,w.y,w.z,pick(MATS[p.mat].deb),vx*.3+R(-1,1),R(1,3),vz*.3+R(-1,1),Math.max(0,fy),.07);return !v}
// knock out a share of a piece's blocks at once (collapse), throwing some of them as falling chunks
function wreck(p,frac,pr){const H=hpOf(p);let n=0;for(let i=0;i<H.length;i++){if(!H[i]||Math.random()>frac)continue;H[i]=0;n++;
  if(p.kind==='w'&&p.coll&&!p.rail&&p.B)p.B.sup[p.lv]--;
  if(Math.random()<pr){const c=i%p.cols,r=(i-c)/p.cols,w=cellW(p,c,r);debris(w.x,w.y,w.z,Math.random()<.5?p.col:pick(MATS[p.mat].deb),R(-1.5,1.5),R(-2,1),R(-1.5,1.5),p.B&&p.B.top<99?p.B.top*FH+.2:(p.kind==='f'?Math.max(0,p.y0-FH+.2):p.y0),R(.22,.5),p.mat)}}
 if(n){VDIRTY.add(p);p.chunk.dirty=true}return n}
// masonry can only hold out a short way sideways with nothing under it; what has no path down to the floor falls
function settle(p){if(!p.hp)return;const C=p.cols,Rr=p.rows,sp=MATS[p.mat].span,H=p.hp,ok=new Int16Array(C*Rr).fill(-1),q=[];
 for(let c=0;c<C;c++)if(H[c]){ok[c]=sp;q.push(c)}
 for(let r=0;r<Rr;r++)for(const c of[0,C-1]){const i=r*C+c;if(H[i]&&ok[i]<sp){ok[i]=sp;q.push(i)}}   // tied into the walls at each end
 while(q.length){const i=q.pop(),c=i%C,s=ok[i];
  if(i+C<C*Rr&&H[i+C]&&ok[i+C]<s){ok[i+C]=s;q.push(i+C)}
  if(s>0)for(const j of[c>0?i-1:-1,c<C-1?i+1:-1,i-C]){if(j<0||!H[j]||ok[j]>=s-1)continue;ok[j]=s-1;q.push(j)}}
 let n=0;for(let i=0;i<H.length;i++){if(!H[i]||ok[i]>=0)continue;H[i]=0;n++;if(p.coll&&p.B){p.B.sup[p.lv]--;BDIRTY.add(p.B)}
  if(Math.random()<.6){const c=i%C,r=(i-c)/C,w=cellW(p,c,r);debris(w.x,w.y,w.z,Math.random()<.5?p.col:pick(MATS[p.mat].deb),R(-1,1),R(-1,.5),R(-1,1),p.y0,R(.15,.3),p.mat)}}
 if(n){VDIRTY.add(p);p.chunk.dirty=true;S.fell=(S.fell||0)+n}}
// a storey whose walls are too far gone brings down everything above it
const RUB=[],RUBM=4000;let rubDirty=false;
function collapse(B,L){if(B.top<=L)return;const was=Math.min(B.top,B.nf);B.top=L;let tot=0;for(const p of B.pieces)if(p.lv>L)tot+=p.cols*p.rows;const pr=Math.min(1,380/Math.max(1,tot));
 for(const p of B.pieces){if(p.lv>L)wreck(p,1,pr);else if(p.lv===L&&p.kind==='w'&&!p.rail&&p.coll)wreck(p,.4,pr*.4)}
 const fy=L*FH+.2,ms=[B.wm,3,7,8];for(let i=0;i<50+(was-L)*40&&RUB.length<RUBM;i++){const mm=pick(ms),d=debShape(mm,R(.25,.6)),k=mm===7||mm===2?R(1,1.8):R(1,2.2);RUB.push({x:B.x+R(-B.hw,B.hw)*.92,z:B.z+R(-B.hd,B.hd)*.92,y:fy+d[1]*k/2+R(0,.5)*(was-L),sx:d[0]*k,sy:d[1]*k,sz:d[2]*k,col:pick(MATS[mm].deb),ry:R(0,3),rx:R(-.3,.3)})}rubDirty=true;
 for(const e of ents){if(e.dead||houseAt(e.x,e.z)!==B)continue;if(e.lv>L){const dh=e.lv-L;e.lv=L;e.y=L*FH;hurt(e,22*dh+R(0,20),null)}else if(e.lv===L&&Math.random()<.5)hurt(e,R(10,40),null)}
 for(const o of doors.concat(wins))if(o.B===B&&o.lv>L&&!o.broken){o.broken=true;o.hp=0}doorDirty=winDirty=true;
 for(const s of B.rooms)if(s.lv>L){s.stock=Z();s.gone=true}
 for(let l=L+1;l<NL;l++)navPatch(B.x-B.hw,B.z-B.hd,B.x+B.hw,B.z+B.hd,l);
 const d=Math.hypot(B.x-P.x,B.z-P.z);S.shake=Math.max(S.shake||0,clamp(1-d/70,0,1)*.9);bang(clamp(1-d/90,0,1));bang(clamp(1-d/90,0,1));
 for(let i=0;i<40&&SMK.length<380;i++)SMK.push({x:B.x+R(-B.hw,B.hw),y:fy+R(0,2),z:B.z+R(-B.hd,B.hd),vx:R(-1.5,1.5),vy:R(.3,1.2),vz:R(-1.5,1.5),s:R(.8,1.6),t:.3,life:R(4,8)});
 for(let i=0;i<30;i++)debris(B.x+R(-B.hw,B.hw),fy+R(0,(was-L)*FH),B.z+R(-B.hd,B.hd),pick([0x8a867c,0x6a665e,0x9a8a7a]),R(-3,3),R(0,3),R(-3,3),fy-.2,R(.08,.2));
 if(d<120)log(`The ${bName(B).toLowerCase()} ${L===0?'caves in':'loses its '+(was-L>1?'upper floors':'top floor')}.`,'#e47e4c')}
function storeyCheck(B){for(let L=0;L<Math.min(B.nf,B.top+1);L++)if(B.sup0[L]>0&&B.sup[L]/B.sup0[L]<MATS[B.wm].thr){collapse(B,L);return}}
// first wall block along a ray at a height that changes with distance
function rayWall(x,z,fx,fz,maxd,lv,y0,slope=0){for(let d=.3;d<maxd;d+=.12){const px=x+fx*d,pz=z+fz*d,y=y0+slope*d;if(y<0||y>FH)return null;
  for(const p of bucket(pmap,px,pz)){if(p.kind!=='w'||p.lv!==lv||px<p.x0-.02||px>p.x1+.02||pz<p.z0-.02||pz>p.z1+.02)continue;const c=Math.floor(((p.horiz?px:pz)-p.u0)/p.cw),r=Math.floor((y-p.h0)/p.ch);
   if(c<0||c>=p.cols||r<0||r>=p.rows||(p.hp&&!p.hp[r*p.cols+c]))continue;return{p,c,r,d,x:px,z:pz,y:p.y0+y}}}return null}
// a bullet: chips every wall it crosses and goes on through drywall and wood until it runs out of punch; masonry stops it
function shootRay(x,z,fx,fz,maxd,lv,y0,slope,pow){let last=null;for(let d=.3;d<maxd;d+=.1){const px=x+fx*d,pz=z+fz*d,y=y0+slope*d;if(y<0||y>FH)return{d,pow:0};
  for(const p of bucket(pmap,px,pz)){if(p.kind!=='w'||p===last||p.lv!==lv||px<p.x0-.02||px>p.x1+.02||pz<p.z0-.02||pz>p.z1+.02)continue;const c=Math.floor(((p.horiz?px:pz)-p.u0)/p.cw),r=Math.floor((y-p.h0)/p.ch);
   if(c<0||c>=p.cols||r<0||r>=p.rows||(p.hp&&!p.hp[r*p.cols+c]))continue;damageCell(p,c,r,3,-fx*2,-fz*2);last=p;const pen=MATS[p.mat].pen;
   if(pen>=pow)return{d,pow:0,x:px,z:pz};pow-=pen;break}}return{d:maxd,pow}}
// debris: instanced chunks with gravity that bounce, settle and fade; rubble heaps stay
const DBM=900,DB=[],IDb=instanced(BOX,DBM,true),IRb=instanced(BOX,RUBM,true);
function debShape(mat,s){switch(mat){
 case 2:case 7:return[R(.5,1.1),.032,R(.13,.19)];
 case 8:return[R(.3,.6),.025,R(.2,.38)];
 case 1:case 15:return Math.random()<.5?[R(.2,.45),R(.07,.14),R(.1,.2)]:[.21,.065,.1];
 case 14:return[R(.2,.4),R(.14,.2),R(.18,.2)];
 case 4:return[R(.2,.6),R(.08,.22),R(.2,.5)];
 case 3:case 16:case 17:return[R(.2,.5),.016,R(.2,.45)];
 case 9:return[R(.3,.7),.012,R(.25,.5)];
 default:return[s,s,s]}}
// dims: [length, thickness, width]; a piece tumbles, bounces, then settles flat and stays as rubble
function debris(x,y,z,col,vx,vy,vz,fy,s=R(.1,.24),mat=0,dims=null,ry0=null,rx0=null){if(DB.length>=DBM)DB.shift();const d=dims||debShape(mat,s);
 DB.push({x,y,z,vx,vy,vz,fy,sx:d[0],sy:d[1],sz:d[2],col,t:mat?R(7,11):R(1.5,3),ry:ry0??R(0,6),rx:rx0??R(0,6),rz:ry0!=null?0:R(0,6),wx:R(-7,7),wy:R(-4,4),wz:R(-7,7),mat,rest:0})}
function debrisTick(dt){let n=0;for(let i=DB.length-1;i>=0;i--){const d=DB[i];d.t-=dt;if(d.t<=0){DB.splice(i,1);continue}
  if(d.rest>.6){if(d.mat&&RUB.length<RUBM&&Math.max(d.sx,d.sz)>.18){RUB.push({x:d.x,y:d.fy+d.sy/2,z:d.z,sx:d.sx,sy:d.sy,sz:d.sz,col:d.col,ry:d.ry,rx:0});rubDirty=true;DB.splice(i,1)}continue}
  d.vy-=18*dt;d.x+=d.vx*dt;d.y+=d.vy*dt;d.z+=d.vz*dt;d.rx+=d.wx*dt;d.ry+=d.wy*dt;d.rz+=d.wz*dt;
  const lo=d.fy+d.sy/2;if(d.y<lo){d.y=lo;d.vy*=-.25;d.vx*=.45;d.vz*=.45;d.wx*=.35;d.wy*=.4;d.wz*=.35;
   const k=Math.min(1,dt*10);d.rx+=(Math.round(d.rx/Math.PI)*Math.PI-d.rx)*k;d.rz+=(Math.round(d.rz/Math.PI)*Math.PI-d.rz)*k;
   if(Math.abs(d.vy)<.6&&Math.hypot(d.vx,d.vz)<.3)d.rest+=dt}}
 for(const d of DB){const k=Math.min(1,d.t*1.2);D3.position.set(d.x,d.y,d.z);D3.rotation.set(d.rx,d.ry,d.rz,'YXZ');D3.scale.set(d.sx*k,d.sy*k,d.sz*k);D3.updateMatrix();IDb.setMatrixAt(n,D3.matrix);IDb.setColorAt(n,ccol(d.col));n++}
 D3.rotation.set(0,0,0,'XYZ');IDb.count=n;IDb.instanceMatrix.needsUpdate=true;if(IDb.instanceColor)IDb.instanceColor.needsUpdate=true;
 if(rubDirty){rubDirty=false;RUB.forEach((r,i)=>{D3.position.set(r.x,r.y,r.z);D3.rotation.set(r.rx||0,r.ry,0);if(r.sx)D3.scale.set(r.sx,r.sy,r.sz);else D3.scale.set(r.s,r.s*.7,r.s*.9);D3.updateMatrix();IRb.setMatrixAt(i,D3.matrix);IRb.setColorAt(i,ccol(r.col))});
  IRb.count=RUB.length;IRb.instanceMatrix.needsUpdate=true;if(IRb.instanceColor)IRb.instanceColor.needsUpdate=true}}
// explosions and grenades
const GRN=[],IGr=instanced(new THREE.SphereGeometry(.13,8,6),24,true);
const FIRE=new THREE.Mesh(new THREE.SphereGeometry(1,16,12),new THREE.MeshBasicMaterial({color:0xffa040,transparent:true,opacity:0,depthWrite:false}));FIRE.visible=false;scene.add(FIRE);
const BOOM=new THREE.PointLight(0xffa050,0,32,2);scene.add(BOOM);const BOOMS=[];
function throwGren(){if(S.mode!=='tps'||P.dead||P.sleeping||anyUI())return;if(!(P.gren>0))return log('Out of grenades.');P.gren--;
 const fx=-Math.sin(yaw),fz=-Math.cos(yaw),want=clamp(16-pitch*20,4,24),y0=1.6,hit=rayWall(P.x,P.z,fx,fz,want,P.lv,y0,0);
 const d=hit?Math.max(.6,hit.d-.45):want;let tx=P.x+fx*d,tz=P.z+fz*d,lv=P.lv;if(lv>0&&(!roomAt(tx,tz,lv)||!floorOK(tx,tz,lv)))lv=0;
 GRN.push({sx:P.x,sz:P.z,sy:(P.y||0)+y0,tx,tz,ty:lv*FH+.15,lv,ft:.85,t:0,fuse:2,src:P});alertZ(P)}
function grenTick(dt){let n=0;for(let i=GRN.length-1;i>=0;i--){const g=GRN[i];g.t+=dt;if(g.t>=g.fuse){GRN.splice(i,1);explode(g.tx,g.ty+.2,g.tz,g.lv,3.2,g.src)}}
 for(const g of GRN){const s=Math.min(1,g.t/g.ft),x=g.sx+(g.tx-g.sx)*s,z=g.sz+(g.tz-g.sz)*s,y=g.sy+(g.ty-g.sy)*s+Math.sin(s*Math.PI)*2.2;
  D3.position.set(x,y,z);D3.rotation.set(0,0,0);D3.scale.set(1,1,1);D3.updateMatrix();IGr.setMatrixAt(n,D3.matrix);IGr.setColorAt(n,ccol(0x3a4a2a));n++}
 IGr.count=n;IGr.instanceMatrix.needsUpdate=true;if(IGr.instanceColor)IGr.instanceColor.needsUpdate=true}
function explode(x,y,z,lv,rad=3.2,src=null){BOOMS.push({x,y,z,t:0,rad});const dp=Math.hypot(x-P.x,z-P.z);S.shake=Math.max(S.shake||0,clamp(1-dp/45,0,1)*.6);
 bang(clamp(1-dp/90,0,1));bang(clamp(1-dp/90,0,1)*.8);
 let gone=0;for(const p of piecesNear(x-rad,z-rad,x+rad,z+rad)){if(p.kind==='w'?p.lv!==lv:(p.lv!==lv&&p.lv!==lv+1))continue;
  let c0=0,c1=p.cols-1,r0=0,r1=p.rows-1;if(p.kind==='f'){c0=Math.max(0,Math.floor((x-rad-p.x0)/p.cw));c1=Math.min(p.cols-1,Math.floor((x+rad-p.x0)/p.cw));r0=Math.max(0,Math.floor((z-rad-p.z0)/p.cd));r1=Math.min(p.rows-1,Math.floor((z+rad-p.z0)/p.cd))}
  for(let r=r0;r<=r1;r++)for(let c=c0;c<=c1;c++){const w=cellW(p,c,r),d=Math.hypot(w.x-x,w.y-y,w.z-z);if(d>=rad)continue;const dm=Math.round(18*(1-d/rad));if(dm<=0)continue;
   const k=6/(d+.5);if(damageCell(p,c,r,dm,(w.x-x)*k,(w.z-z)*k))gone++}}
 for(const e of hQuery(x,z,rad+2)){if(e.dead||e.lv!==lv)continue;const d=Math.hypot(e.x-x,e.z-z),R2=rad+1.6;if(d>=R2)continue;const k=1-d/R2;
  if(d>.01){e.x+=(e.x-x)/d*k*1.2;e.z+=(e.z-z)/d*k*1.2}hurt(e,Math.round(120*k),e.zed||e.fac==='you'?null:src)}
 for(const o of doors.concat(wins)){if(o.broken||o.lv!==lv||Math.abs(o.x-x)>rad+.5||Math.abs(o.z-z)>rad+.5)continue;o.broken=true;o.hp=0;
  if(o.kd==='win'){winDirty=true;if(o.lv===0)navPatch(o.x-1,o.z-1,o.x+1,o.z+1,0)}else{doorDirty=true;o.open=false;openDoors.delete(o)}}
 for(let i=0;i<22;i++)debris(x+R(-.5,.5),y+R(0,.5),z+R(-.5,.5),pick([0x3a3833,0x55524a,0x2a2622]),R(-6,6),R(3,9),R(-6,6),lv*FH,R(.08,.2));
 for(let i=0;i<18;i++)SMK.push({x:x+R(-1.2,1.2),y:y+R(0,1.2),z:z+R(-1.2,1.2),vx:R(-.6,.6),vy:R(.8,2),vz:R(-.6,.6),s:R(.4,.9),t:0,life:R(3,7)});
 for(const zz of hQuery(x,z,45))if(zz.zed&&!zz.dead&&!zz.tgt)zz.raid={x:x+R(-3,3),z:z+R(-3,3),lv};
 if(dp<60&&gone>0&&S.clock>(S.boomLogT||0)){S.boomLogT=S.clock+3;log(`The blast tears ${gone} blocks out of the building.`,'#e47e4c')}return gone}
// zombies stuck on a wall with prey behind it beat their way through: wood and drywall go fast, masonry slowly
function batter(e,p){const u=p.horiz?e.x:e.z,c=Math.floor((u-p.u0)/p.cw),m=MATS[p.mat].melee;e.face=Math.atan2(p.horiz?0:p.fixed-e.x,p.horiz?p.fixed-e.z:0);let broke=false;
 const rmax=Math.min(p.rows,Math.ceil((2-p.h0)/p.ch));if(rmax<=0)return;
 for(let k=0;k<4;k++){const d=m>=1?Math.round(m):Math.random()<m?1:0;if(damageCell(p,c+Math.floor(R(-2,3)),Math.floor(R(0,rmax)),d))broke=true}
 if(broke&&Math.hypot(e.x-P.x,e.z-P.z)<30&&S.clock>(S.batT||0)){S.batT=S.clock+10;log('Something is beating its way through a wall nearby.','#e0573f')}}
// smoke puffs
const SMK=[],FLM=[];
// soft sprites for smoke and flame: camera-facing quads with a round, puffy falloff, drawn in one call each
const SPR=(()=>{const mk=(fire,max)=>{const g=new THREE.InstancedBufferGeometry();g.copy(new THREE.PlaneGeometry(1,1));
  const a=new THREE.InstancedBufferAttribute(new Float32Array(max*4),4),b=new THREE.InstancedBufferAttribute(new Float32Array(max*4),4);a.setUsage(THREE.DynamicDrawUsage);b.setUsage(THREE.DynamicDrawUsage);g.setAttribute('iP',a);g.setAttribute('iQ',b);g.instanceCount=0;
  const m=new THREE.ShaderMaterial({uniforms:{uAmb:{value:new THREE.Color(1,1,1)},uFog:{value:new THREE.Color()},uFd:{value:0}},transparent:true,depthWrite:false,blending:fire?THREE.AdditiveBlending:THREE.NormalBlending,
   vertexShader:`attribute vec4 iP,iQ;varying vec2 vU;varying vec4 vQ;varying float vD,vS;
void main(){vU=position.xy;vQ=iQ;vec4 mv=modelViewMatrix*vec4(iP.xyz,1.);float r=iP.y*.5+fract(sin(dot(iP.xz,vec2(12.9,78.2)))*437.5)*6.28;vS=r;
 mv.xy+=mat2(cos(r),sin(r),-sin(r),cos(r))*position.xy*iP.w;vD=-mv.z;gl_Position=projectionMatrix*mv;}`,
   fragmentShader:`uniform vec3 uAmb,uFog;uniform float uFd;varying vec2 vU;varying vec4 vQ;varying float vD,vS;
float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.55);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1.,0.)),f.x),mix(h2(i+vec2(0.,1.)),h2(i+vec2(1.,1.)),f.x),f.y);}
void main(){vec2 u=vU*2.;float r=length(u),nz=n2(u*2.2+vS*3.)*.6+n2(u*4.7-vS)*.4;float a=smoothstep(1.,.25,r+(nz-.5)*.55);if(a<.004)discard;
 float fg=1.-exp(-uFd*uFd*vD*vD);
 ${fire?'gl_FragColor=vec4(vQ.rgb*a*a*vQ.a*(1.-fg),1.);':'vec3 c=vQ.rgb*uAmb*(.75+.35*nz);gl_FragColor=vec4(mix(c,uFog,fg),a*vQ.a*(.6+.5*nz));'}}`});
  const o=new THREE.Mesh(g,m);o.frustumCulled=false;o.renderOrder=fire?3:2;scene.add(o);return {g,a,b,m,max}};
 const S1=mk(0,420),F1=mk(1,700),CSM=new THREE.Color(),cp=new THREE.Vector3();
 function fill(L,list,fn){let n=0;for(const p of list){if(n>=L.max)break;fn(p,L.a.array,L.b.array,n*4);n++}L.g.instanceCount=n;L.a.needsUpdate=L.b.needsUpdate=true;L.a.updateRange.count=L.b.updateRange.count=Math.max(1,n)*4}
 return {draw(){const f=scene.fog;for(const L of[S1,F1]){L.m.uniforms.uFog.value.copy(f.color);L.m.uniforms.uFd.value=f.density}
   S1.m.uniforms.uAmb.value.copy(hemi.color).multiplyScalar(hemi.intensity*.9).add(CSM.copy(sun.color).multiplyScalar(sun.intensity*.28));
   cp.copy(cam.position);SMK.sort((p,q)=>((q.x-cp.x)**2+(q.y-cp.y)**2+(q.z-cp.z)**2)-((p.x-cp.x)**2+(p.y-cp.y)**2+(p.z-cp.z)**2));
   fill(S1,SMK,(s,a,b,o)=>{const k=s.s*(1+s.t*.5)*2.3,f=Math.min(1,(s.life-s.t)*.5,s.t*5+.2);a[o]=s.x;a[o+1]=s.y;a[o+2]=s.z;a[o+3]=k;const hot=s.t<.25;b[o]=hot?1.6:.36;b[o+1]=hot?.9:.34;b[o+2]=hot?.4:.31;b[o+3]=f*(s.d||.55)});
   fill(F1,FLM,(p,a,b,o)=>{const u=p.t/p.life,k=p.s*(1-u*.65);a[o]=p.x;a[o+1]=p.y;a[o+2]=p.z;a[o+3]=k;b[o]=3.2;b[o+1]=1.5-u*.9;b[o+2]=.45-u*.4;b[o+3]=(1-u)*1.1})}}})();
function voxTick(dt){if(VDIRTY.size){for(const p of SETTLE)settle(p);SETTLE.clear();for(const p of VDIRTY){if(p.kind==='w')pieceCols(p);navPatch(p.x0,p.z0,p.x1,p.z1,p.lv)}VDIRTY.clear()}
 if(BDIRTY.size){for(const B of BDIRTY)storeyCheck(B);BDIRTY.clear()}
 let n=0;for(const c of CHK.values())if(c.dirty&&n<3){buildChunk(c);n++}grenTick(dt);debrisTick(dt)}
function voxFrame(dt){for(let i=BOOMS.length-1;i>=0;i--){const b=BOOMS[i];b.t+=dt;if(b.t>.6)BOOMS.splice(i,1)}
 const b=BOOMS[BOOMS.length-1];if(b){const s=b.t/.6;FIRE.visible=true;FIRE.position.set(b.x,b.y+.3,b.z);FIRE.scale.setScalar(b.rad*(.35+.65*Math.sqrt(s)));FIRE.material.opacity=.85*(1-s);
  FIRE.material.color.setHex(s<.3?0xffd070:0xff7a30);BOOM.position.set(b.x,b.y+1.5,b.z);BOOM.intensity=8*(1-s)}else{FIRE.visible=false;BOOM.intensity=0}
 VU.uTime.value+=dt;for(let i=FLM.length-1;i>=0;i--){const q=FLM[i];q.t+=dt;if(q.t>q.life){FLM.splice(i,1);continue}q.y+=q.vy*dt;q.x+=q.vx*dt;q.z+=q.vz*dt}
 for(const f of FIRES){if(Math.abs(f.x-cam.position.x)>110||Math.abs(f.z-cam.position.z)>110)continue;f.fa+=dt*16*f.s;while(f.fa>1&&FLM.length<690){f.fa-=1;FLM.push({x:f.x+R(-.22,.22)*f.s,y:f.y+R(0,.15),z:f.z+R(-.22,.22)*f.s,vx:R(-.15,.15),vy:R(1.1,2)*f.s,vz:R(-.15,.15),s:R(.45,.8)*f.s,t:0,life:R(.45,.85)})}f.acc+=dt;if(f.acc>.4){f.acc=0;if(SMK.length<370&&Math.abs(f.x-cam.position.x)<140&&Math.abs(f.z-cam.position.z)<140)SMK.push({x:f.x+R(-.3,.3)*f.s,y:f.y+1.1*f.s,z:f.z+R(-.3,.3)*f.s,vx:R(-.25,.25)+.35,vy:R(1.2,2),vz:R(-.25,.25),s:R(.35,.6)*f.s,t:.26,life:R(5,8)})}}
 let n=0;for(let i=SMK.length-1;i>=0;i--){const s=SMK[i];s.t+=dt;if(s.t>s.life){SMK.splice(i,1);continue}s.x+=s.vx*dt;s.y+=s.vy*dt;s.z+=s.vz*dt;s.vy*=.985}
 SPR.draw();
 SKY.position.copy(cam.position);
 if(S.shake>0){S.shake-=dt;const k=S.shake*.35;cam.position.x+=R(-k,k);cam.position.y+=R(-k,k);cam.position.z+=R(-k,k)}}
function wallLine(horiz,fixed,a,b,ops,col,lv,B,rail){const y0=lv*FH,top=rail?1.1:FH;ops.sort((p,q)=>p.c-q.c);let cur=a;
 const seg=(u0,u1,h0,h1,c,coll)=>{if(u1-u0<.02)return null;return wallPiece(horiz,fixed,u0,u1,lv,h0,h1,c,coll,B,rail)};
 const ext=!rail&&B&&col!==ICOL,t=WT/2,ex=B?(Math.sign(fixed-(horiz?B.z:B.x))||1):1,DB=(u0,u1,a,b,n0,n1)=>dbox(horiz,fixed,u0,u1,a,b,n0,n1);
 const full=(u0,u1)=>{const p=seg(u0,u1,0,top,col,true);if(p&&ext&&u1-u0>.3){const m=p.cols>>1;
   if(lv===0)deco(p,0,m,DB(u0,u1,0,.42,(t-.01)*ex,(t+.045)*ex),B.plinth,4);
   else if(B.band)deco(p,0,m,DB(u0,u1,y0-.1,y0+.08,(t-.01)*ex,(t+.07)*ex),B.lint||B.trim,B.lint?4:19)}return p};
 for(const o of ops){const u0=o.c-o.w/2,u1=o.c+o.w/2,m=o.c,cx=horiz?m:fixed,cz=horiz?fixed:m;full(cur,u0);
  if(o.k==='door'){const ph=seg(u0,u1,2.3,FH,col,false);
   if(ph&&B&&!rail){const tc=ext?B.trim:0xe2ddd0,sides=ext?[ex,-ex]:[1,-1];
    for(const sg of sides){const a=(t-.02)*sg,b=(t+.05)*sg;deco(ph,0,0,DB(u0-.09,u0,y0,y0+2.4,a,b),tc,19);deco(ph,0,ph.cols-1,DB(u1,u1+.09,y0,y0+2.4,a,b),tc,19);deco(ph,0,ph.cols>>1,DB(u0-.09,u1+.09,y0+2.3,y0+2.42,a,b),tc,19)}
    if(ext&&lv===0){deco(ph,0,ph.cols>>1,DB(u0-.35,u1+.35,0,.2,t*ex,(t+.75)*ex),0x8e8a80,4);
     if(B.porch&&o.w<1.5){deco(ph,1,ph.cols>>1,DB(u0-.6,u1+.6,2.62,2.74,t*ex,(t+1.25)*ex),B.porch,8);deco(ph,1,ph.cols>>1,DB(u0-.62,u1+.62,2.56,2.62,(t+1.15)*ex,(t+1.27)*ex),B.trim,19)}
     deco(ph,0,ph.cols-1,DB(u1+.18,u1+.32,1.85,2.1,t*ex,(t+.12)*ex),0x2a2a28,9)}}const hp=o.ext?150:90,d={kd:'door',id:doors.length,x:cx,z:cz,horiz,w:o.w,lv,B,open:false,hp,max:hp,broken:false,ext:!!o.ext,hold:0,sw:Math.random()<.5?1:-1,hx:horiz?u0:fixed,hz:horiz?fixed:u0};
   doors.push(d);addCol({x:cx,z:cz,hw:horiz?o.w/2:.1,hd:horiz?.1:o.w/2,lv,door:d});bucketAdd(dmap,d,cx-1.7,cz-1.7,cx+1.7,cz+1.7)}
  else{const ps=seg(u0,u1,0,.95,col,false),ph=seg(u0,u1,2.1,FH,col,false);
   if(ps&&ext){const tc=B.trim,mid=ps.cols>>1,rt=ps.rows-1,a=(t-.02)*ex,b=(t+.05)*ex,ln=B.lint;
    deco(ps,rt,mid,DB(u0-.1,u1+.1,y0+.86,y0+.95,(t-.02)*ex,(t+.14)*ex),ln||tc,ln?4:19);
    deco(ps,rt,0,DB(u0-.08,u0,y0+.95,y0+2.1,a,b),tc,19);deco(ps,rt,ps.cols-1,DB(u1,u1+.08,y0+.95,y0+2.1,a,b),tc,19);
    if(ph)deco(ph,0,ph.cols>>1,DB(u0-(ln?.15:.08),u1+(ln?.15:.08),y0+2.1,y0+(ln?2.32:2.19),a,(t+(ln?.035:.05))*ex),ln||tc,ln?4:19);
    if(B.shut&&o.w<1.7){const sw=Math.min(.46,o.w*.4);deco(ps,rt,0,DB(u0-.1-sw,u0-.1,y0+.97,y0+2.08,t*ex,(t+.05)*ex),B.shut,19);deco(ps,rt,ps.cols-1,DB(u1+.1,u1+.1+sw,y0+.97,y0+2.08,t*ex,(t+.05)*ex),B.shut,19)}
    if(B.board&&Math.random()<.55){for(const yy of[1.18,1.52,1.86])if(Math.random()<.85){const j=R(-.05,.05);deco(ps,rt,mid,DB(u0-.12+j,u1+.12+j,y0+yy-.07+j,y0+yy+.07+j,(t+.04)*ex,(t+.08)*ex),pick([0x6a5a48,0x7a6a54,0x5a4a3a,0x8a7a62]),7)}}
    if(B.ac&&lv>0&&Math.random()<.3)deco(ps,rt,mid,DB(o.c-.32,o.c+.32,y0+.62,y0+1.05,t*ex,(t+.42)*ex),0xa8a8a0,9);
    deco(ps,rt,mid,DB(u0-.06,u1+.06,y0+.9,y0+.95,(t-.02)*-ex,(t+.1)*-ex),0xe8e4da,19)}const w={kd:'win',id:wins.length,x:cx,z:cz,horiz,w:o.w,lv,B,hp:10,broken:false};wins.push(w);addCol({x:cx,z:cz,hw:horiz?o.w/2:WT/2,hd:horiz?WT/2:o.w/2,lv,win:w})}
  cur=u1}
 full(cur,b)}
const ROT={S:(u,v)=>[u,v],N:(u,v)=>[-u,-v],E:(u,v)=>[v,-u],W:(u,v)=>[-v,u]};
const DIRV={S:[0,1],N:[0,-1],E:[1,0],W:[-1,0]},vDir=(x,z)=>x>.5?'E':x<-.5?'W':z>.5?'S':'N';
function placeBuilding(mi,kind,cx,cz,fs){const M=MODELS[mi],plan=planModel(M,kind),rot=ROT[fs],side=fs==='E'||fs==='W';
 const tp=(x,z)=>{const[u,v]=rot(x-M.W/2,z-M.D/2);return{x:cx+u,z:cz+v}},tr=q=>{const a=tp(q.x0,q.z0),b=tp(q.x1,q.z1);return{x0:Math.min(a.x,b.x),z0:Math.min(a.z,b.z),x1:Math.max(a.x,b.x),z1:Math.max(a.z,b.z)}};
 const td=d=>{const[x,z]=rot(...DIRV[d]);return vDir(x,z)};
 const B={id:houses.length,pieces:[],sup0:[0,0,0,0],sup:[0,0,0,0],top:99,x:cx,z:cz,hw:(side?M.D:M.W)/2,hd:(side?M.W:M.D)/2,kind,model:M.name,nf:M.floors.length,rooms:[],stairs:[],known:Math.hypot(cx,cz)<80};houses.push(B);
 bucketAdd(hmap,B,cx-B.hw,cz-B.hd,cx+B.hw,cz+B.hd);
 const wm=B.wm=kind==='house'?pick([2,2,15,1,14]):kind==='apartment'?pick([1,1,15,4]):kind==='warehouse'?pick([14,14,4]):pick([14,1,15,4]),col=pick(WPAL[wm]),fmat=(kind==='apartment'||kind==='warehouse'||kind==='hardware')?4:7;
 B.trim=pick(TRIMC);B.lint=(wm===1||wm===14||wm===15)&&Math.random()<.75?pick([0xb4ae9e,0xc8c0ac,0x9a948a]):0;B.shut=kind==='house'&&Math.random()<.45?pick(SHUTC):0;
 B.board=Math.random()<.3;B.porch=kind==='house'&&Math.random()<.6?pick(ROOFC):0;B.band=kind!=='house'&&Math.random()<.7;B.ac=kind==='apartment'||Math.random()<.2;
 B.plinth=wm===2?0x6a665e:pick([0x6e6a62,0x7a766e,0x5e5a54]);
 plan.forEach((F,lv)=>{CUTV=B.id*8+lv;
  for(const r of F.runs){const p0=tp(r.h?r.a:r.f,r.h?r.f:r.a),p1=tp(r.h?r.b:r.f,r.h?r.f:r.b),horiz=Math.abs(p0.z-p1.z)<1e-6,fixed=horiz?p0.z:p0.x;
   const ops=r.ops.map(o=>{const q=tp(r.h?o.c:r.f,r.h?r.f:o.c);return{...o,c:horiz?q.x:q.z}});
   wallLine(horiz,fixed,Math.min(horiz?p0.x:p0.z,horiz?p1.x:p1.z),Math.max(horiz?p0.x:p0.z,horiz?p1.x:p1.z),ops,r.rail?0x5a4a3a:r.A>=0&&r.B>=0?ICOL:col,lv,B,r.rail)}
  const holes=lv>0?plan[lv-1].stairs.map(tr):[];
  for(const rm of F.rooms){const rects=rm.rects.map(tr);
   for(const q of rects){let parts=[q];for(const h of holes)parts=parts.flatMap(p=>{if(h.x1<=p.x0||h.x0>=p.x1||h.z1<=p.z0||h.z0>=p.z1)return[p];const o=[];
     if(h.x0>p.x0)o.push({...p,x1:h.x0});if(h.x1<p.x1)o.push({...p,x0:h.x1});const mx0=Math.max(p.x0,h.x0),mx1=Math.min(p.x1,h.x1);
     if(h.z0>p.z0)o.push({x0:mx0,x1:mx1,z0:p.z0,z1:h.z0});if(h.z1<p.z1)o.push({x0:mx0,x1:mx1,z0:h.z1,z1:p.z1});return o});
    for(const p of parts){if(lv)slabPiece(p.x0,p.z0,p.x1,p.z1,lv*FH-.2,.2,lv,FLOORC[kind],fmat,B);else{MID=fmat;sAdd(STAT,BOX,(p.x0+p.x1)/2,.16,(p.z0+p.z1)/2,p.x1-p.x0,.08,p.z1-p.z0,FLOORC[kind]);MID=0}}}
   const big=rects.slice().sort((p,q)=>(q.x1-q.x0)*(q.z1-q.z0)-(p.x1-p.x0)*(p.z1-p.z0))[0],stIn=(x,z)=>F.stairs.concat(lv>0?plan[lv-1].stairs:[]).map(tr).some(s=>x>s.x0-1&&x<s.x1+1&&z>s.z0-1&&z<s.z1+1);
   let px=(big.x0+big.x1)/2,pz=(big.z0+big.z1)/2;if(stIn(px,pz))for(const[fx,fz]of[[.25,.25],[.75,.25],[.25,.75],[.75,.75],[.5,.15],[.5,.85],[.15,.5],[.85,.5]]){const x=big.x0+(big.x1-big.x0)*fx,z=big.z0+(big.z1-big.z0)*fz;if(!stIn(x,z)){px=x;pz=z;break}}
   const t=rm.t,half={};if(t==='stockroom'&&SITE[kind])for(const k in SITE[kind].s)half[k]=SITE[kind].s[k].map(v=>v*.6);
   const s={id:sites.length,B,t,lv,x:px,z:pz,rects,r:big,b:{x:(big.x0+big.x1)/2,z:(big.z0+big.z1)/2,hw:(big.x1-big.x0)/2,hd:(big.z1-big.z0)/2,y0:lv*FH,y1:lv*FH+FH},stock:roll(t==='stockroom'?half:SITE[t].s),claim:0,get known(){return B.known},set known(v){B.known=v}};
   sites.push(s);B.rooms.push(s)}
  for(const s0 of F.stairs){const s={...tr(s0),up:td(s0.up),lv,B};stairs.push(s);B.stairs.push(s);bucketAdd(smap,s,s.x0,s.z0,s.x1,s.z1);
   const along=s.up==='N'||s.up==='S',L=along?s.z1-s.z0:s.x1-s.x0,n=12;
   MID=7;for(let i=0;i<n;i++){const f0=i/n,f1=(i+1)/n,h=(i+1)/n*FH;let a0,a1;if(s.up==='N'||s.up==='W'){a1=(along?s.z1:s.x1)-f0*L;a0=a1-L/n}else{a0=(along?s.z0:s.x0)+f0*L;a1=a0+L/n}
    if(along)sAdd(STAT,BOX,(s.x0+s.x1)/2,lv*FH+h/2,(a0+a1)/2,s.x1-s.x0,h,a1-a0,0x6a5a48);else sAdd(STAT,BOX,(a0+a1)/2,lv*FH+h/2,(s.z0+s.z1)/2,a1-a0,h,s.z1-s.z0,0x6a5a48)}
   // rails: below, the long sides and the top; above, the long sides and the open end of the hole
   const rail=(x0,z0,x1,z1,l2,vis)=>{const x=(x0+x1)/2,z=(z0+z1)/2,w=Math.max(.3,x1-x0),d=Math.max(.3,z1-z0);addCol({x,z,hw:w/2,hd:d/2,lv:l2});if(vis){CUTV=B.id*8+l2;sAdd(STAT,BOX,x,l2*FH+.55,z,w,1.1,d,0x5a4a3a);CUTV=B.id*8+lv}};
   const top={N:[s.x0,s.z0,s.x1,s.z0],S:[s.x0,s.z1,s.x1,s.z1],E:[s.x1,s.z0,s.x1,s.z1],W:[s.x0,s.z0,s.x0,s.z1]}[s.up],bot={N:[s.x0,s.z1,s.x1,s.z1],S:[s.x0,s.z0,s.x1,s.z0],E:[s.x0,s.z0,s.x0,s.z1],W:[s.x1,s.z0,s.x1,s.z1]}[s.up];
   const sides=along?[[s.x0,s.z0,s.x0,s.z1],[s.x1,s.z0,s.x1,s.z1]]:[[s.x0,s.z0,s.x1,s.z0],[s.x0,s.z1,s.x1,s.z1]];
   for(const q of sides){rail(...q,lv,false);rail(...q,lv+1,true)}rail(...top,lv,false);rail(...bot,lv+1,true)}});
 // roof
 CUTV=B.id*8+B.nf;const ry=B.nf*FH,rc=pick(ROOFC);
 if(M.roof==='gable'){const lx=B.hw>=B.hd,H=Math.min(2.4,Math.min(B.hw,B.hd)*.5),n=Math.max(4,Math.round(H/.25)),sp=(lx?B.hd:B.hw)+.35,L2=(lx?B.hw:B.hd)+.35;
  let r0=null;for(let i=0;i<n;i++){const hf=sp*(1-i/n);if(hf<.2)break;const q=lx?slabPiece(cx-L2,cz-hf,cx+L2,cz+hf,ry+i*H/n,H/n,B.nf,rc,8,B,true):slabPiece(cx-hf,cz-L2,cx+hf,cz+L2,ry+i*H/n,H/n,B.nf,rc,8,B,true);q.gab=lx?1:2;if(!r0)r0=q}
  if(r0){const gc=pick([0xe0dcd0,0x6a6660,0x3a3a38,0xd8d4c8]);
   if(lx){deco(r0,0,r0.cols>>1,[cx-L2,ry-.14,cz-sp-.12,cx+L2,ry+.02,cz-sp+.04],gc,9);deco(r0,r0.rows-1,r0.cols>>1,[cx-L2,ry-.14,cz+sp-.04,cx+L2,ry+.02,cz+sp+.12],gc,9)}
   else{deco(r0,r0.rows>>1,0,[cx-sp-.12,ry-.14,cz-L2,cx-sp+.04,ry+.02,cz+L2],gc,9);deco(r0,r0.rows>>1,r0.cols-1,[cx+sp-.04,ry-.14,cz-L2,cx+sp+.12,ry+.02,cz+L2],gc,9)}
   for(const sx of[-1,1]){const dx=lx?cx+sx*(L2-.25):cx-sp+.05,dz=lx?cz-sp+.05:cz+sx*(L2-.25),[rr,cc]=cellAt(r0,dx,dz);deco(r0,rr,cc,[dx-.07,0,dz-.07,dx+.07,ry,dz+.07],gc,9)}
   if(B.kind==='house'&&Math.random()<.7){const f=R(.3,.65)*(Math.random()<.5?-1:1),chx=lx?cx+B.hw*f:cx+R(-.6,.6),chz=lx?cz+R(-.6,.6):cz+B.hd*f,[rr,cc]=cellAt(r0,chx,chz);
    deco(r0,rr,cc,[chx-.36,ry,chz-.36,chx+.36,ry+H+.75,chz+.36],pick([0x7a3a2c,0x8a4a36,0x6a6a66]),1);deco(r0,rr,cc,[chx-.43,ry+H+.75,chz-.43,chx+.43,ry+H+.88,chz+.43],0x6a665e,4)}}}
 else{for(const rm of plan[0].rooms)for(const q of rm.rects){const p=tr(q);slabPiece(p.x0-.15,p.z0-.15,p.x1+.15,p.z1+.15,ry,.25,B.nf,0x6a6862,B.kind==='house'?7:4,B,true)}
  if(plan[0].rooms.length&&B.kind!=='house'){const cc=B.lint||pick([0x9a948a,0xb4ae9e,0x7a766e]);
   for(const[hz,fx,a,b]of[[1,cz-B.hd,cx-B.hw,cx+B.hw],[1,cz+B.hd,cx-B.hw,cx+B.hw],[0,cx-B.hw,cz-B.hd,cz+B.hd],[0,cx+B.hw,cz-B.hd,cz+B.hd]]){
    const p=wallPiece(!!hz,fx,a,b,B.nf,.25,1,col,false,B,false),ex=Math.sign(fx-(hz?cz:cx))||1;deco(p,p.rows-1,p.cols>>1,dbox(!!hz,fx,a-.2,b+.2,ry+.98,ry+1.14,(WT/2-.05)*ex,(WT/2+.2)*ex),cc,4)}}
  const rps=PCS.filter(p=>p.B===B&&p.kind==='f'&&p.lv===B.nf);
  const gear=(w,h,d,col,mat,top)=>{const p=pick(rps);if(!p||p.x1-p.x0<w+1.5||p.z1-p.z0<d+1.5)return;const x=R(p.x0+w/2+.6,p.x1-w/2-.6),z=R(p.z0+d/2+.6,p.z1-d/2-.6),[rr,cc]=cellAt(p,x,z),y=ry+.25;
   deco(p,rr,cc,[x-w/2,y,z-d/2,x+w/2,y+h,z+d/2],col,mat);if(top)deco(p,rr,cc,[x-w*.3,y+h,z-d*.3,x+w*.3,y+h+.06,z+d*.3],top,9)};
  if(rps.length){const nA=B.kind==='house'?1:2+Math.floor(R(0,3));for(let i=0;i<nA;i++)gear(1.2,.8,.9,pick([0xa8a8a0,0x9a9a92,0xb8b4aa]),9,0x2a2a28);
   for(let i=0;i<3;i++)gear(.3,.5,.3,0x7a7a74,9);
   if(B.kind==='apartment'&&Math.random()<.7){gear(2.4,2.5,2.4,col,B.wm,0);}
   if((B.kind==='apartment'||B.kind==='warehouse')&&Math.random()<.5)gear(1.6,1.8,1.6,pick([0x6a5a48,0x5a5a56]),9,0x3a3a36)}}
 CUTV=-1;MID=0;return B}
const BKS=Object.keys(BK).filter(k=>BK[k].w>0),BKW=BKS.reduce((s,k)=>s+BK[k].w,0);
const pickKind=()=>{let r=Math.random()*BKW;for(const k of BKS){r-=BK[k].w;if(r<=0)return k}return'house'};
const LOTS=[],EMPTYB=[];
const mdim=(mi,fs)=>{const M=MODELS[mi];return fs==='E'||fs==='W'?[M.D,M.W]:[M.W,M.D]};
for(let gx=-HALF;gx<HALF;gx+=CELL)for(let gz=-HALF;gz<HALF;gz+=CELL){
 const cx=gx+CELL/2,cz=gz+CELL/2,s=CELL-ROAD;MID=4;sAdd(FLAT,BOX,cx,.07,cz,s,.14,s,0x8e8a80);MID=Math.random()<.7?6:13;sAdd(FLAT,BOX,cx,.075,cz,s-3.2,.15,s-3.2,MID===6?pick([0x5e6a3a,0x6a6c40,0x56623e,0x72703f,0x7a7048]):0x6a5a44);MID=0;
 const blk=blocked(cx,cz,s/2);if(!blk&&Math.random()<.1){EMPTYB.push({cx,cz,s});continue}
 const r=blk?.99:Math.random();
 if(r<.14)addB(cx,cz,s-5,s-5,R(10,42));
 else if(r<.3){const apt=Math.random()<.55,mi=apt?8:9,fs=pick(['N','S','E','W']);placeBuilding(mi,apt?'apartment':Math.random()<.6?'warehouse':'hardware',cx,cz,fs)}
 else for(const qx of[-1,1])for(const qz of[-1,1]){if(Math.random()<.1)continue;const x=cx+qx*s/4,z=cz+qz*s/4,L=s/2-3.5;if(avoid.some(a=>Math.hypot(a.x-x,a.z-z)<a.r*.55+L/2+1))continue;
  if(Math.hypot(cx,cz)<130&&Math.random()<.1){addB(x,z,L,L,R(8,26));continue}
  const kind=pickKind(),mi=pick(KMODEL[kind]),fs=Math.random()<.5?(qx>0?'E':'W'):(qz>0?'S':'N'),[W,D]=mdim(mi,fs);
  const B=placeBuilding(mi,kind,x+(L-W)/2*qx,z+(L-D)/2*qz,fs);if(kind==='house'){const ox=cx+qx*(s/2-1.6),oz=cz+qz*(s/2-1.6);LOTS.push({B,qx,qz,x0:Math.min(cx,ox),x1:Math.max(cx,ox),z0:Math.min(cz,oz),z1:Math.max(cz,oz)})}}}
FL.slice(0,3).forEach(f=>{const h=FAC[f].home,tc=FAC[f].col;MID=13;sAdd(FLAT,BOX,h.x,.16,h.z,24,.03,24,0x6a5a44);
 for(let i=0;i<5;i++){const a=i/5*6.28+.3,tx=h.x+Math.cos(a)*8,tz=h.z+Math.sin(a)*8,ca=Math.cos(a),sa=Math.sin(a),L=2.6;
  for(const sd of[-1,1])slantBox(STAT,[tx,1.55,tz],[tx-sa*sd*1.25,.15,tz+ca*sd*1.25],L,.06,i%2?tc:0x5a5a3a,21);MID=21;sAdd(STAT,BOX,tx,.16,tz,1.2,.04,.9,0x3a3a2a,-a)}
 MID=9;for(let i=0;i<8;i++){const a=R(0,6.28),r=R(3,5);sAdd(STAT,BOX,h.x+Math.cos(a)*r,.4,h.z+Math.sin(a)*r,.6,.8,.6,pick([0x4a5a3a,0x3a4a5a,0x6a5a3a]),R(0,3))}
 MID=7;for(let i=0;i<6;i++){const a=R(0,6.28),r=R(3,5.5);sAdd(STAT,BOX,h.x+Math.cos(a)*r,.45,h.z+Math.sin(a)*r,.9,.9,.9,0x7a6248,R(0,3))}
 MID=13;for(let i=0;i<8;i++){const a=i/8*6.28;sAdd(STAT,BOX,h.x+Math.cos(a)*.75,.28,h.z+Math.sin(a)*.75,.4,.22,.3,0x6a6660,-a)}MID=7;sAdd(STAT,BOX,h.x,.3,h.z,.9,.15,.2,0x3a2a1a,.5);sAdd(STAT,BOX,h.x,.32,h.z,.9,.15,.2,0x3a2a1a,-.6);
 flames(h.x,.3,h.z,1);MID=13;for(let k=0;k<3;k++){const a=R(0,6.28),r=11.5;for(let j=0;j<5;j++){const b=a+(j-2)*.09;for(let l=0;l<3;l++)sAdd(STAT,BOX,h.x+Math.cos(b)*r,.25+l*.22,h.z+Math.sin(b)*r,.52,.22,.34,0x9a8a6a,-b)}}MID=0});
// ---- street life: trees, streetlights, road lines, litter and rubble (all baked; trunks and poles block)
// ---- furniture: every room gets what its type calls for, set against the walls and kept clear of doors, stairs and
// its search spot. Upstairs it hangs on the floor slab (and falls with it); downstairs it is baked with the room's cut.
const FABC=[0x6a4a3a,0x4a5a6a,0x7a6a4a,0x5a6a4a,0x8a4a3a,0x5a4a6a,0x6a6a62,0x9a8a6a],WOODC=[0x6a4a30,0x5a3a26,0x8a6a48,0x4a3424,0x7a5a3a],RUGC=[0x7a3a2a,0x3a4a6a,0x6a5a3a,0x4a5a4a,0x8a6a4a];
function furnish(s){const B=s.B,lv=s.lv,r=s.r,fy=lv?lv*FH:.2,cut=B.id*8+lv;if(r.x1-r.x0<2.2||r.z1-r.z0<2.2)return;
 const keep=[];for(const d of doors)if(d.B===B&&d.lv===lv)keep.push([d.x-1.25,d.z-1.25,d.x+1.25,d.z+1.25]);
 for(const st of B.stairs)if(st.lv===lv||st.lv===lv-1)keep.push([st.x0-.9,st.z0-.9,st.x1+.9,st.z1+.9]);keep.push([s.x-1,s.z-1,s.x+1,s.z+1]);
 const wins_=wins.filter(w=>w.B===B&&w.lv===lv);
 const put=(x0,z0,x1,z1,y0,y1,col,m)=>{if(lv){const ps=piecesNear(x0,z0,x1,z1);let p=null;for(const q of ps)if(q.kind==='f'&&q.lv===lv&&!q.roof&&(x0+x1)/2>=q.x0&&(x0+x1)/2<=q.x1&&(z0+z1)/2>=q.z0&&(z0+z1)/2<=q.z1){p=q;break}
   if(!p)return;const[rr,cc]=cellAt(p,(x0+x1)/2,(z0+z1)/2);deco(p,rr,cc,[x0,fy+y0,z0,x1,fy+y1,z1],col,m)}
  else{CUTV=cut;MID=m;sAdd(IFL,BOX,(x0+x1)/2,fy+(y0+y1)/2,(z0+z1)/2,x1-x0,y1-y0,z1-z0,col);MID=0;CUTV=-1}};
 const clear=(x0,z0,x1,z1)=>x0>=r.x0+.05&&x1<=r.x1-.05&&z0>=r.z0+.05&&z1<=r.z1-.05&&!keep.some(k=>x0<k[2]&&x1>k[0]&&z0<k[3]&&z1>k[1]);
 // an item against a wall: side 0..3 = N,S,W,E wall, along = 0..1 position, w = width along the wall, d = depth into the room.
 // parts are [u0,u1,n0,n1,y0,y1,col,mat] in metres from the item's left end and the wall face
 const place=(w,d,parts,tall,tries)=>{for(let k=0;k<(tries||8);k++){const sd=Math.floor(R(0,4)),hz=sd<2,L=hz?r.x1-r.x0:r.z1-r.z0;if(L<w+.4)continue;const a=R(.2,L-w-.2);
   let x0,z0,x1,z1,map;
   if(sd===0){x0=r.x0+a;x1=x0+w;z0=r.z0+.17;z1=z0+d;map=(u,n)=>[x0+u,z0+n]}else if(sd===1){x0=r.x0+a;x1=x0+w;z1=r.z1-.17;z0=z1-d;map=(u,n)=>[x1-u,z1-n]}
   else if(sd===2){z0=r.z0+a;z1=z0+w;x0=r.x0+.17;x1=x0+d;map=(u,n)=>[x0+n,z1-u]}else{z0=r.z0+a;z1=z0+w;x1=r.x1-.17;x0=x1-d;map=(u,n)=>[x1-n,z0+u]}
   if(!clear(x0,z0,x1,z1))continue;
   if(tall&&wins_.some(q=>q.horiz===hz&&Math.abs((hz?q.z:q.x)-(sd===0?r.z0:sd===1?r.z1:sd===2?r.x0:r.x1))<.4&&(hz?q.x>x0-q.w/2&&q.x<x1+q.w/2:q.z>z0-q.w/2&&q.z<z1+q.w/2)))continue;
   keep.push([x0-.1,z0-.1,x1+.1,z1+.1]);
   for(const p of parts){const A=map(p[0],p[2]),Bq=map(p[1],p[3]);put(Math.min(A[0],Bq[0]),Math.min(A[1],Bq[1]),Math.max(A[0],Bq[0]),Math.max(A[1],Bq[1]),p[4],p[5],p[6],p[7])}
   return {x0,z0,x1,z1}}return null};
 // a free-standing item (tables, rugs) somewhere near the middle
 const mid=(w,d,parts)=>{for(let k=0;k<8;k++){const cx=R(r.x0+w/2+.5,r.x1-w/2-.5),cz=R(r.z0+d/2+.5,r.z1-d/2-.5);if(!(cx>0||cx<=0))return;const x0=cx-w/2,z0=cz-d/2;if(!clear(x0,z0,x0+w,z0+d))continue;keep.push([x0,z0,x0+w,z0+d]);
   for(const p of parts)put(x0+p[0],z0+p[2],x0+p[1],z0+p[3],p[4],p[5],p[6],p[7]);return true}return false};
 const wd=pick(WOODC),fb=pick(FABC),t=s.t;
 const sofa=c=>[[0,2,0,.85,0,.42,c,21],[0,2,0,.22,.42,.9,c,21],[0,.2,.22,.85,.42,.62,c,21],[1.8,2,.22,.85,.42,.62,c,21],[.1,1.9,.6,.8,.42,.5,c,21]];
 const table=(w,d,c)=>[[0,w,0,d,.7,.76,c,7],[.05,.12,.05,.12,0,.7,c,7],[w-.12,w-.05,.05,.12,0,.7,c,7],[.05,.12,d-.12,d-.05,0,.7,c,7],[w-.12,w-.05,d-.12,d-.05,0,.7,c,7]];
 const shelf=(w,h,d,c,goods)=>{const o=[[0,w,0,d,0,.06,c,7],[0,.05,0,d,0,h,c,7],[w-.05,w,0,d,0,h,c,7],[0,w,0,.04,0,h,c,7],[0,w,0,d,h-.04,h,c,7]];
  for(let y=.42;y<h-.1;y+=.42){o.push([0,w,0,d,y,y+.04,c,7]);if(goods)o.push([.06,w-.06,.06,d-.05,y+.04,y+.04+R(.2,.32),pick(goods),23])}return o};
 if(t==='living'){place(2,.85,sofa(fb),0);place(.85,.8,[[0,.85,0,.8,0,.42,fb,21],[0,.85,0,.2,.42,.85,fb,21],[0,.15,.2,.8,.42,.6,fb,21],[.7,.85,.2,.8,.42,.6,fb,21]],0);
  place(1.4,.45,[[0,1.4,0,.45,0,.5,wd,7],[.15,1.25,.15,.25,.5,1.15,0x101214,22],[.2,1.2,.12,.26,.55,1.1,0x1a2028,12]],0);place(1,.35,shelf(1,1.9,.35,wd,[0x8a3a2a,0x3a4a6a,0xd8d0b8,0x4a6a3a,0x6a5a3a]),1);
  mid(2.2,1.6,[[0,2.2,0,1.6,0,.015,pick(RUGC),21]]);mid(1.1,.6,[[0,1.1,0,.6,.38,.44,wd,7],[.05,1.05,.05,.55,0,.38,wd,7]])}
 else if(t==='kitchen'){const cc=pick([0xe8e4d8,0x8a6a48,0x5a6a5a,0xb8b0a0]),ct=pick([0x3a3836,0xd8d4c8,0x8a7a62]);
  place(2.4,.62,[[0,2.4,0,.6,0,.86,cc,7],[0,2.4,0,.62,.86,.92,ct,22],[.9,1.5,.12,.5,.88,.925,0x9a9c9e,9],[0,2.4,0,.34,1.45,2.15,cc,7]],1,12);
  place(.8,.75,[[0,.8,0,.75,0,1.8,pick([0xd8d8d4,0xb8bcbe,0xe8e4dc]),22],[.7,.74,.72,.76,.9,1.5,0x8a8a88,9]],1,12);
  place(.76,.66,[[0,.76,0,.66,0,.9,0xd8d4cc,22],[.04,.72,.04,.62,.9,.93,0x1a1a1a,9],[0,.76,0,.08,.9,1.1,0xd8d4cc,22]],0,12);
  mid(1.2,.8,table(1.2,.8,wd).concat([[-.45,-.05,.2,.6,0,.45,wd,7],[1.25,1.65,.2,.6,0,.45,wd,7],[-.45,-.4,.2,.6,.45,.95,wd,7],[1.6,1.65,.2,.6,.45,.95,wd,7]]))}
 else if(t==='bedroom'){const bc=pick([0xd8d0c0,0x8a9ab0,0xb89a8a,0x9aa88a,0xc8b8a0,0x6a7a9a]);
  place(1.5,2.05,[[0,1.5,0,2.05,0,.3,wd,7],[0,1.5,.05,2,.3,.52,0xe0dcd4,21],[.05,1.45,.6,2,.52,.58,bc,21],[.15,.65,.1,.5,.52,.64,0xf0ece4,21],[.85,1.35,.1,.5,.52,.64,0xf0ece4,21],[0,1.5,0,.08,0,1.05,wd,7]],0,12);
  place(.5,.42,[[0,.5,0,.42,0,.55,wd,7],[.2,.3,.15,.25,.55,.85,0xd8c8a0,22]],0);place(1.2,.5,[[0,1.2,0,.5,0,.9,wd,7],[.05,1.15,.48,.5,.1,.85,wd,7]],0);
  place(1,.6,[[0,1,0,.6,0,2.05,wd,7],[.49,.51,.58,.61,.2,1.9,0x3a2a1a,7]],1);mid(1.6,1.2,[[0,1.6,0,1.2,0,.015,pick(RUGC),21]])}
 else if(t==='bath'){place(1.6,.74,[[0,1.6,0,.74,0,.55,0xe8e8e4,22],[.08,1.52,.08,.66,.5,.56,0xb8c4c8,22]],0,10);
  place(.42,.66,[[0,.42,0,.22,0,.85,0xe8e8e4,22],[.02,.4,.2,.66,0,.42,0xe8e8e4,22]],0,10);place(.62,.46,[[0,.62,0,.46,0,.84,0xe8e8e4,22],[.06,.56,0,.03,1.2,1.85,0x9ab0b8,12]],0,10)}
 else if(t==='dining'){mid(1.8,1,table(1.8,1,wd).concat([[.2,.6,-.5,-.1,0,.45,wd,7],[1.2,1.6,-.5,-.1,0,.45,wd,7],[.2,.6,1.1,1.5,0,.45,wd,7],[1.2,1.6,1.1,1.5,0,.45,wd,7]]));place(1.4,.45,[[0,1.4,0,.45,0,.85,wd,7]],0)}
 else if(t==='office'){for(let i=0;i<3;i++)place(1.4,.7,table(1.4,.7,pick([0x8a8478,0x6a6258,0x9a9488])).concat([[.5,.9,.05,.15,.76,1.15,0x16181a,22]]),0);place(.5,.6,[[0,.5,0,.6,0,1.3,0x7a7c7a,9]],1);place(.5,.6,[[0,.5,0,.6,0,1.3,0x6a6c6a,9]],1)}
 else if(t==='garage'){place(2,.6,[[0,2,0,.6,.85,.92,0x6a5a48,7],[0,.08,0,.6,0,.85,0x4a4a48,9],[1.92,2,0,.6,0,.85,0x4a4a48,9],[0,2,0,.05,.92,1.8,0x8a7a5a,7]],1);place(1,.45,shelf(1,1.8,.45,0x5a5a58,[0x8a6a3a,0x9a3a2a,0x3a5a3a,0x6a6a66]),1)}
 else if(t==='stockroom'||B.kind==='warehouse'){const rc=pick([0x2a4a7a,0xb85a1a,0x3a3a3a]);for(let i=0;i<4;i++)place(2.6,1,shelf(2.6,2.6,1,rc,[0x9a7a4a,0xa88a5a,0x8a6a40,0x6a6a5a]),1,10);
  for(let i=0;i<3;i++)mid(1.2,1,[[0,1.2,0,1,0,.14,0x8a7a5a,7],[.05,1.15,.05,.95,.14,R(.5,1.1),pick([0x9a7a4a,0xa88a5a,0x6a5a40]),7]])}
 else if(t==='hall'){place(.9,.35,[[0,.9,0,.35,0,.8,wd,7]],0);mid(1,1.8,[[0,1,0,1.8,0,.015,pick(RUGC),21]])}
 else{const goods=t==='pharmacy'?[0xe8e4dc,0x3a7ab8,0xd83a3a,0x6ab86a,0xf0e0a0]:t==='gunshop'?[0x3a3a34,0x5a4a3a,0x2a2a2a,0x6a6a5a]:t==='hardware'?[0xc84a2a,0x3a5a8a,0xd8a83a,0x5a5a58,0x3a6a3a]:[0xd8a03a,0xc83a2a,0x3a7a3a,0xe8d8b0,0x3a5aa8,0x8a3a6a];
  const sc=pick([0xd8d4cc,0x8a8c8e,0x5a4a3a]);for(let i=0;i<6;i++)place(2.2,.5,shelf(2.2,1.8,.5,sc,goods),1,10);
  for(let i=0;i<4;i++)mid(2.4,.9,[[0,2.4,0,.9,0,.08,sc,9],[1.15,1.25,.05,.85,.08,1.5,sc,9]].concat(shelf(2.4,1.5,.42,sc,goods).map(p=>[p[0],p[1],p[2],p[3],p[4],p[5],p[6],p[7]])).concat(shelf(2.4,1.5,.42,sc,goods).map(p=>[p[0],p[1],p[2]+.48,p[3]+.48,p[4],p[5],p[6],p[7]])));
  place(1.6,.7,[[0,1.6,0,.7,0,.95,pick([0x6a5a48,0x8a8478]),7],[.3,.7,.2,.5,.95,1.15,0x2a2a2a,22]],0)}
 // clutter on the floor: it is the end of the world
 for(let i=0;i<4;i++)if(Math.random()<.5)mid(.4,.4,[[0,R(.15,.4),0,R(.15,.4),0,R(.03,.25),pick([0xd8d0b8,0x8a6a48,0x5a5a56,0x9a3a2a,0x3a4a6a]),22]])}
const IFL=[];for(const s of sites)if(s.B&&s.r)furnish(s);
const LAMPS=[];
{const lines=[];for(let i=1;i<10;i++)lines.push(-HALF+i*CELL);
 const nearX=v=>{const m=((v+HALF)%CELL+CELL)%CELL;return m<8||m>CELL-8};
 MID=12;for(const k of lines)for(let t=-HALF+4;t<HALF-4;t+=5){if(nearX(t))continue;sAdd(STAT,BOX,k-.12,.015,t,.12,.03,2.6,0xc9a23a);sAdd(STAT,BOX,k+.12,.015,t,.12,.03,2.6,0xc9a23a);
  sAdd(STAT,BOX,t,.015,k-.12,2.6,.03,.12,0xc9a23a);sAdd(STAT,BOX,t,.015,k+.12,2.6,.03,.12,0xc9a23a)}
 // crosswalk stripes at each crossing
 for(const a of lines)for(const b of lines)for(const[dx,dz,hz]of[[0,-7.5,1],[0,7.5,1],[-7.5,0,0],[7.5,0,0]])for(let q=-4;q<=4;q+=1.6)sAdd(STAT,BOX,a+dx+(hz?q:0),.015,b+dz+(hz?0:q),hz?.7:2.2,.03,hz?2.2:.7,0xd8d2c0);
 // streetlights along every road, alternating sides
 MID=9;let side=1;for(const k of lines)for(let t=-HALF+14;t<HALF-10;t+=23){if(nearX(t))continue;side=-side;for(const vert of[0,1]){
   const x=vert?k+side*(ROAD/2-.4):t,z=vert?t:k+side*(ROAD/2-.4);if(blocked(x,z,2))continue;sAdd(STAT,BOX,x,2.7,z,.16,5.4,.16,0x2e2e2c);
   const ax=vert?-side*.7:0,az=vert?0:-side*.7;sAdd(STAT,BOX,x+ax/2,5.35,z+az/2,vert?1.4:.1,.1,vert?.1:1.4,0x2e2e2c);MID=18;sAdd(STAT,BOX,x+ax,5.22,z+az,.5,.12,.32,0xe8dcb0);LAMPS.push([x+ax,z+az]);MID=9;addCol({x,z,hw:.15,hd:.15})}}
 // ---- dressing helpers
 const B3=(x,y,z,w,h,d,col,m,ry)=>{MID=m;sAdd(STAT,BOX,x,y,z,w,h,d,col,ry||0)};
 const F3=(x,y,z,w,h,d,col,m)=>{MID=m;sAdd(FLAT,BOX,x,y,z,w,h,d,col)};
 const wire=(a,b,th,col)=>{const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2],L=Math.hypot(dx,dy,dz);D3.position.set((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2);
  D3.rotation.set(-Math.atan2(dy,Math.hypot(dx,dz)),Math.atan2(dx,dz),0,'YXZ');D3.scale.set(th,th,L);D3.updateMatrix();STAT.push([BOX,D3.matrix.clone(),col,-1,9]);D3.rotation.set(0,0,0,'XYZ')};
 const LEAF=[[0x3e5a24,0x4f6a2c,0x5e7430,0x6e8236],[0x46622a,0x56702e,0x66803a,0x7a8a3a],[0x56582a,0x6a6a2a,0x7a7230,0x8a7a34],[0x34502a,0x3e5a2a,0x4a6a30,0x587838],[0x6a4a24,0x7a5a2a,0x8a6a30,0x5a5a28]];
 const tree=(X,Z,sc,tall)=>{const kind=Math.random(),h=tall?R(3.6,4.5):R(2.3,3.4)*sc,tw=R(.34,.46)*sc;
  B3(X,h/2,Z,tw,h+.2,tw,0x4a3826,7);STAT[STAT.length-1][0]=CYL;sAdd(STAT,CYL,X,.25,Z,tw*1.5,.5,tw*1.5,0x46352a);STAT[STAT.length-1][4]=7;addCol({x:X,z:Z,hw:.25,hd:.25});
  if(kind<.66){const pal=Math.random()<.12?LEAF[4]:pick(LEAF.slice(0,4)),r=R(1.7,2.5)*sc,ry=r*R(.7,.88),cy=h+ry*.45;
   for(let j=0;j<3;j++){const a=R(0,6.28),l=R(.9,1.4)*sc;slantBox(STAT,[X,h-.6,Z],[X+Math.cos(a)*l,h+.5+R(0,.5),Z+Math.sin(a)*l],.14*sc,.14*sc,0x4a3826,7);STAT[STAT.length-1][0]=CYLZ}
   MID=10;sAdd(STAT,BLOB[Math.floor(R(0,2))],X,cy,Z,r*.82,ry*.85,r*.82,pal[1],R(0,6));
   const nb=3+Math.floor(R(0,3));for(let k=0;k<nb;k++){const a=k/nb*6.28+R(-.4,.4),d=r*R(.42,.62),s2=r*R(.42,.6);
    sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+Math.cos(a)*d,cy+R(-.35,.45)*ry,Z+Math.sin(a)*d,s2,s2*R(.75,.95),s2,pal[Math.floor(R(0,4))],R(0,6))}
   sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+R(-.3,.3),cy+ry*.55,Z+R(-.3,.3),r*.5,ry*.5,r*.5,pal[3],R(0,6))}
  else if(kind<.88){const c=pick([[0x24402a,0x2e4a2c,0x34502e],[0x2a4630,0x345234,0x283e2a]]),T=4+Math.floor(R(0,2));MID=10;
   for(let j=0;j<T;j++){const rr=(2.3-j*.42)*sc,y=h*.45+j*.9*sc;sAdd(STAT,PINE,X,y+.75*sc,Z,rr,1.5*sc,rr,c[j%3],R(0,6))}
   sAdd(STAT,PINE,X,h*.45+T*.9*sc+.5,Z,.5*sc,1.1*sc,.5*sc,c[1])}
  else{for(let j=0;j<4;j++){const a=R(0,6.28),l=R(.8,1.8),y=h-R(0,1.2);slantBox(STAT,[X,y-.3,Z],[X+Math.cos(a)*l,y+R(.2,.8),Z+Math.sin(a)*l],.12,.12,0x3e3024,7);STAT[STAT.length-1][0]=CYLZ}}};
 const bush=(X,Z,r,pal)=>{pal=pal||pick(LEAF.slice(0,4));MID=10;const n=2+Math.floor(R(0,3));
  for(let k=0;k<n;k++){const a=R(0,6.28),d=k?r*R(.3,.55):0,s2=r*(k?R(.5,.75):R(.75,.9));sAdd(STAT,BLOB[2+Math.floor(R(0,4))],X+Math.cos(a)*d,s2*.62,Z+Math.sin(a)*d,s2,s2*R(.7,.85),s2,pal[Math.min(3,k+Math.floor(R(0,2)))],R(0,6))}};
 const weeds=(X,Z,n)=>{for(let i=0;i<n;i++){const h=R(.25,.8);B3(X+R(-.7,.7),.15+h/2,Z+R(-.7,.7),R(.08,.16),h,R(.08,.16),pick([0x5a6a2a,0x6a6a2e,0x7a7438,0x4a5a26,0x8a7a40]),10)}};
 const CARC=[0x8a3a2a,0x3a5a7a,0x9a8a5a,0x4a5a3a,0x6a2e2e,0xb8b4a8,0x2a2a2c,0xd8d4cc,0x5a6a7a,0x7a5a3a,0x9aa0a4,0x3a4a6a];
 const car=(x,z,ry,burnt)=>{if(blocked(x,z,3)||solid(x,z,1.15)||houseAt(x,z))return false;const c=Math.cos(ry),s=Math.sin(ry),k=Math.floor(R(0,5)),L=k===1?3.9:k===4?4.9:4.5,W=1.85;
  const body=burnt?pick([0x2a2622,0x3a2e26,0x24201c,0x4a3424]):pick(CARC),gl=burnt?0x0c0b0a:0x1a222a,y0=burnt?0:.16;
  const P=(u,y,v,w,h,l,col,m)=>B3(x+c*u+s*v,y,z-s*u+c*v,w,h,l,col,m||9,ry);
  P(0,y0+.42,0,W,.5,L,body);P(0,y0+.28,L/2+.05,W-.08,.2,.12,0x262626);P(0,y0+.28,-L/2-.05,W-.08,.2,.12,0x262626);
  if(k===2){P(0,y0+.95,L*.14,W-.12,.56,L*.3,gl);P(0,y0+1.26,L*.14,W-.08,.07,L*.32,body);P(W/2-.05,y0+.78,-L*.24,.08,.24,L*.46,body);P(-W/2+.05,y0+.78,-L*.24,.08,.24,L*.46,body);P(0,y0+.78,-L/2+.05,W,.24,.08,body)}
  else if(k===4){P(0,y0+1.15,-L*.06,W-.04,.98,L*.84,body);P(0,y0+1.28,L*.36,W-.1,.42,.05,gl);P(W/2-.01,y0+1.32,L*.18,.04,.34,L*.3,gl);P(-W/2+.01,y0+1.32,L*.18,.04,.34,L*.3,gl)}
  else{const lc=k===1?L*.5:k===3?L*.6:L*.46,oz=k===1?-L*.1:k===3?-L*.08:-L*.05,hh=k===3?.62:.5;P(0,y0+.67+hh/2,oz,W-.14,hh,lc,gl);P(0,y0+.69+hh,oz,W-.1,.07,lc+.05,body);P(0,y0+.69+hh*.5,oz,W-.08,.08,.1,body)}
  if(!burnt){for(const a of[-.6,.6]){P(a,y0+.5,L/2+.01,.32,.12,.04,0xd8d4c0,12);P(a,y0+.52,-L/2-.01,.28,.12,.04,0x8a1a12,12)}
   for(const a of[-1,1])for(const b of[-1,1]){P(a*(W/2-.08),.33,b*L*.31,.26,.64,.64,0x161616);P(a*(W/2+.0),.33,b*L*.31,.04,.3,.3,0x8a8a86)}}
  else{F3(x,.152,z,W+1.4,.01,L+1.4,0x141210,5);for(const a of[-1,1])for(const b of[-1,1])P(a*(W/2-.1),.12,b*L*.31,.2,.24,.3,0x2a2420);if(Math.random()<.35)flames(x,y0+.75,z,1.3)}
  addCol({x,z,hw:Math.abs(c)*W/2+Math.abs(s)*L/2,hd:Math.abs(s)*W/2+Math.abs(c)*L/2,h:2});return true};
 // ---- house lots: paths, driveways, fences, hedges, bushes, mailboxes, bins, trees
 for(const lt of LOTS){const B=lt.B,{x0,x1,z0,z1,qx,qz}=lt;const fd=doors.filter(d=>d.B===B&&d.ext&&d.lv===0);
  const res=[];const free=(x,z,r)=>!solid(x,z,r)&&!houseAt(x,z)&&!res.some(q=>x>q[0]-r&&x<q[2]+r&&z>q[1]-r&&z<q[3]+r)&&x>x0+r&&x<x1-r&&z>z0+r&&z<z1-r;
  // street edges of this lot: x edge at qx side, z edge at qz side
  const ex=qx>0?x1:x0,ez=qz>0?z1:z0;
  // paths from each outside door to the nearest street edge
  for(const d of fd){if(d.w>1.5)continue;
   if(d.horiz){if((ez-B.z)*(d.z-B.z)<=0)continue;const a=Math.min(d.z,ez),b=Math.max(d.z,ez);if(b-a<14){F3(d.x,.16,(a+b)/2,1.1,.03,b-a,0x9a968c,4);res.push([d.x-.6,a,d.x+.6,b])}}
   else{if((ex-B.x)*(d.x-B.x)<=0)continue;const a=Math.min(d.x,ex),b=Math.max(d.x,ex);if(b-a<14){F3((a+b)/2,.16,d.z,b-a,.03,1.1,0x9a968c,4);res.push([a,d.z-.6,b,d.z+.6])}}}
  // driveway with a car on one side of the house
  if(Math.random()<.55){const alongX=Math.random()<.5;if(alongX){const zz=qz>0?Math.min(z1-2,B.z+B.hd+2.2):Math.max(z0+2,B.z-B.hd-2.2),a=Math.min(B.x,ex),b=Math.max(B.x,ex);
     if(b-a>4&&!res.some(q=>zz>q[1]-2&&zz<q[3]+2)){F3((a+b)/2,.158,zz,b-a,.02,3,0x8e8a80,4);res.push([a,zz-1.6,b,zz+1.6]);if(Math.random()<.6)car((a+b)/2+(qx>0?1:-1)*R(0,1.5),zz,Math.PI/2+(Math.random()<.5?0:Math.PI),Math.random()<.08)}}
   else{const xx=qx>0?Math.min(x1-2,B.x+B.hw+2.2):Math.max(x0+2,B.x-B.hw-2.2),a=Math.min(B.z,ez),b=Math.max(B.z,ez);
     if(b-a>4&&!res.some(q=>xx>q[0]-2&&xx<q[2]+2)){F3(xx,.158,(a+b)/2,3,.02,b-a,0x8e8a80,4);res.push([xx-1.6,a,xx+1.6,b]);if(Math.random()<.6)car(xx,(a+b)/2+(qz>0?1:-1)*R(0,1.5),Math.random()<.5?0:Math.PI,Math.random()<.08)}}}
  // front fence or hedge along both street edges, with gaps where paths and driveways cross
  const ft=Math.random(),fc=ft<.3?0xe2ded2:pick([0x8a7458,0x7a6650,0x9a8a70]),hp=pick(LEAF.slice(0,4));
  const edge=(horiz,fixed,a,b)=>{let u=a;const gaps=res.filter(q=>horiz?(fixed>q[1]-.8&&fixed<q[3]+.8):(fixed>q[0]-.8&&fixed<q[2]+.8)).map(q=>horiz?[q[0]-.3,q[2]+.3]:[q[1]-.3,q[3]+.3]).sort((p,q)=>p[0]-q[0]);
   const run=(u0,u1)=>{if(u1-u0<.6)return;const m=(u0+u1)/2,l=u1-u0;if(ft<.55){B3(horiz?m:fixed,.62,horiz?fixed:m,horiz?l:.07,.9,horiz?.07:l,fc,7);for(let p=u0;p<=u1;p+=2.2)B3(horiz?p:fixed,.66,horiz?fixed:p,.12,1.0,.12,fc,7)}
    else if(ft<.85)for(let p=u0;p<u1-.2;p+=1.1){const w=Math.min(1.15,u1-p),hh=R(.85,1.1);B3(horiz?p+w/2:fixed,.15+hh/2,horiz?fixed:p+w/2,horiz?w:.8,hh,horiz?.8:w,pick(hp),10)}};
   for(const g of gaps){if(g[1]<u||g[0]>b)continue;run(u,Math.min(b,g[0]));u=Math.max(u,g[1])}run(u,b)};
  if(ft<.85){edge(true,qz>0?z1-.3:z0+.3,x0+.3,x1-.3);edge(false,qx>0?x1-.3:x0+.3,z0+.3,z1-.3)}
  // tall privacy fence on the two inner edges, shared with the neighbours (blocks people)
  const pf=pick([0x8a7458,0x7a6650,0x6a5a48,0x9a8a70]);
  if(qx>0&&Math.random()<.8){const fx=x0;B3(fx,1.05,(z0+z1)/2,.08,1.8,z1-z0-.4,pf,7);for(let p=z0+.3;p<z1;p+=3.4)B3(fx,1.0,p,.14,1.9,.14,pf,7);addCol({x:fx,z:(z0+z1)/2,hw:.1,hd:(z1-z0)/2-.2,h:1.8})}
  if(qz>0&&Math.random()<.8){const fz=z0;B3((x0+x1)/2,1.05,fz,x1-x0-.4,1.8,.08,pf,7);for(let p=x0+.3;p<x1;p+=3.4)B3(p,1.0,fz,.14,1.9,.14,pf,7);addCol({x:(x0+x1)/2,z:fz,hw:(x1-x0)/2-.2,hd:.1,h:1.8})}
  // bushes along the house, a mailbox, wheelie bins, yard trees
  for(let i=0;i<5;i++){const side=Math.random()<.5,x=side?B.x+R(-B.hw,B.hw):B.x+(Math.random()<.5?-1:1)*(B.hw+.9),z=side?B.z+(Math.random()<.5?-1:1)*(B.hd+.9):B.z+R(-B.hd,B.hd);if(free(x,z,.7))bush(x,z,R(.5,.9))}
  if(fd.length){const d=fd[0],mx=d.horiz?d.x+1.4:ex+(qx>0?-.8:.8),mz=d.horiz?ez+(qz>0?-.8:.8):d.z+1.4;if(free(mx,mz,.3)){B3(mx,.7,mz,.08,1.1,.08,0x3a3a36,9);B3(mx,1.3,mz,.24,.26,.48,pick([0x2a2a2a,0x3a4a6a,0x6a2a24,0xb8b4aa]),9,d.horiz?0:Math.PI/2)}}
  for(let i=0;i<2;i++){const x=B.x+(qx>0?1:-1)*(B.hw+R(.6,1.4)),z=B.z+(qz>0?1:-1)*R(-B.hd,B.hd);if(free(x,z,.5)){if(Math.random()<.75)B3(x,.68,z,.62,1.05,.7,pick([0x2e4a32,0x3a3c3e,0x2a3a5a,0x1e1e20]),9);else{B3(x,.45,z,.62,.7,1.05,pick([0x2e4a32,0x3a3c3e]),9);for(let j=0;j<4;j++)B3(x+R(-.8,.8),.25,z+R(-.8,.8),R(.25,.45),R(.2,.35),R(.25,.45),pick([0x1e2024,0x3a3a34,0xd8d0c0,0x6a5a40]),9,R(0,3))}}}
  let nt=Math.floor(R(1,4));for(let i=0;i<16&&nt>0;i++){const x=R(x0+2,x1-2),z=R(z0+2,z1-2);if(free(x,z,2.4)){tree(x,z,R(.85,1.15));res.push([x-2,z-2,x+2,z+2]);nt--}}}
 // ---- empty blocks: parks, parking lots and lots gone wild
 for(const eb of EMPTYB){const{cx,cz,s}=eb,h=(s-3.2)/2,t=Math.random();
  if(t<.4){F3(cx,.162,cz,2,.03,s-3.4,0x9a968c,4);F3(cx,.162,cz,s-3.4,.03,2,0x9a968c,4);
   for(let i=0;i<40;i++){const x=cx+R(-h+2,h-2),z=cz+R(-h+2,h-2);if(Math.abs(x-cx)<2.5||Math.abs(z-cz)<2.5||solid(x,z,2.6))continue;tree(x,z,R(1,1.3))}
   for(const[dx,dz]of[[4,4],[-4,-4],[4,-4],[-4,4]]){const x=cx+dx*.6+(dx>0?1:-1)*R(2,8),z=cz+(dz>0?1.6:-1.6);if(solid(x,z,1))continue;B3(x,.5,z,1.6,.08,.5,0x6a4a30,7);B3(x,.75,z+(dz>0?.2:-.2),1.6,.4,.07,0x6a4a30,7);for(const a of[-.65,.65])B3(x+a,.3,z,.08,.42,.42,0x2a2a2a,9)}
   const px=cx+R(-h+5,-4),pz=cz+R(4,h-5);if(!solid(px,pz,3)){for(const a of[-1.4,1.4])B3(px+a,1.2,pz,.12,2.4,.12,0xc84a2a,9);B3(px,2.4,pz,3,.12,.12,0xc84a2a,9);for(const a of[-.6,.6]){B3(px+a,1.4,pz,.03,1.9,.03,0x3a3a3a,9);B3(px+a,.48,pz,.45,.06,.2,0x2a2a2a,9)}
    B3(px+4,.9,pz,.8,1.5,.8,0x3a6ab8,9);B3(px+4,.55,pz+1.3,.6,.08,2.2,0xd8b830,9);addCol({x:px,z:pz,hw:1.6,hd:.3})}}
  else if(t<.75){F3(cx,.158,cz,s-3.2,.02,s-3.2,0x3a3936,5);for(let r=-1;r<=1;r+=2)for(let i=-5;i<=5;i++){F3(cx+i*2.7,.17,cz+r*7,.1,.01,5,0xd8d2c0,12)}
   for(let r=-1;r<=1;r+=2)for(let i=-5;i<5;i++)if(Math.random()<.45)car(cx+i*2.7+1.35,cz+r*7,Math.random()<.5?0:Math.PI,Math.random()<.15);
   for(const dz of[-1,1]){const x=cx,z=cz+dz*1.2;B3(x,3,z,.18,6,.18,0x2e2e2c,9);B3(x,5.95,z,.5,.12,.32,0xe8dcb0,18);LAMPS.push([x,z]);addCol({x,z,hw:.15,hd:.15})}}
  else{F3(cx,.158,cz,s-3.4,.02,s-3.4,0x5a5038,13);
   for(let i=0;i<26;i++){const x=cx+R(-h+1,h-1),z=cz+R(-h+1,h-1);if(solid(x,z,1))continue;if(Math.random()<.5)bush(x,z,R(.6,1.3),LEAF[Math.random()<.5?2:4]);else weeds(x,z,10)}
   for(let i=0;i<4;i++){const x=cx+R(-h+3,h-3),z=cz+R(-h+3,h-3);if(!solid(x,z,3))tree(x,z,R(.9,1.2))}
   car(cx+R(-6,6),cz+R(-6,6),R(0,6.28),true);
   for(let i=0;i<3;i++){const x=cx+R(-h+3,h-3),z=cz+R(-h+3,h-3);for(let j=0;j<6;j++)B3(x+R(-1,1),.25,z+R(-1,1),R(.3,.6),R(.2,.5),R(.3,.6),pick([0x6a665e,0x5a4a3a,0x2a2a28,0x7a3a2a]),13,R(0,3))}
   for(let p=-h+.5;p<=h-.5;p+=2.6)for(const[x,z]of[[cx+p,cz-h+.3],[cx+p,cz+h-.3],[cx-h+.3,cz+p],[cx+h-.3,cz+p]])B3(x,.9,z,.07,1.5,.07,0x6a6a66,9);
   for(const[x,z,w,d]of[[cx,cz-h+.3,s-3.4,.04],[cx,cz+h-.3,s-3.4,.04],[cx-h+.3,cz,.04,s-3.4],[cx+h-.3,cz,.04,s-3.4]])B3(x,1.62,z,w,.05,d,0x6a6a66,9)}}
 // ---- streets: street trees, power lines, abandoned cars, signs, hydrants, barricades
 for(const k of lines)for(let t=-HALF+9;t<HALF-9;t+=11){if(nearX(t)||Math.random()<.55)continue;for(const vert of[0,1])for(const sd of[-1,1]){if(Math.random()<.5)continue;
   const x=vert?k+sd*(ROAD/2+.9):t,z=vert?t:k+sd*(ROAD/2+.9);if(blocked(x,z,2)||solid(x,z,1.8)||houseAt(x,z))continue;tree(x,z,R(.8,1),1)}}
 for(const k of lines){let prev=null;for(let t=-HALF+25;t<HALF-10;t+=30){if(nearX(t)){prev=null;continue}const x=k+ROAD/2+.45,z=t;if(blocked(x,z,2)||solid(x,z,.6)){prev=null;continue}
   B3(x,4.5,z,.26,9,.26,0x5a4632,7);B3(x,8.4,z,2.2,.14,.14,0x4a3a2a,7);for(const o of[-.9,0,.9])B3(x+o,8.55,z,.08,.16,.08,0x6a7a6a,9);addCol({x,z,hw:.15,hd:.15});
   if(Math.random()<.3)B3(x-.3,7.2,z,.5,.7,.5,0x5a5e5a,9);
   if(prev){for(const o of[-.9,0,.9]){const a=[x+o,8.62,prev],b=[x+o,8.62,z];let pa=a;for(let i=1;i<=4;i++){const f=i/4,pt=[x+o,8.62-.7*4*f*(1-f),prev+(z-prev)*f];wire(pa,pt,.035,0x1a1a1a);pa=pt}}}prev=z}}
 for(const k of lines){let prev=null;for(let t=-HALF+25;t<HALF-10;t+=30){if(nearX(t)){prev=null;continue}const x=t,z=k+ROAD/2+.45;if(blocked(x,z,2)||solid(x,z,.6)){prev=null;continue}
   B3(x,4.5,z,.26,9,.26,0x5a4632,7);B3(x,8.4,z,.14,.14,2.2,0x4a3a2a,7);for(const o of[-.9,0,.9])B3(x,8.55,z+o,.08,.16,.08,0x6a7a6a,9);addCol({x,z,hw:.15,hd:.15});
   if(prev!==null){for(const o of[-.9,0,.9]){let pa=[prev,8.62,z+o];for(let i=1;i<=4;i++){const f=i/4,pt=[prev+(x-prev)*f,8.62-.7*4*f*(1-f),z+o];wire(pa,pt,.035,0x1a1a1a);pa=pt}}}prev=x}}
 for(let i=0;i<150;i++){const k=Math.floor(R(1,10))*CELL-HALF,o=R(-HALF+10,HALF-10),v=Math.random()<.5;if(nearX(o))continue;const park=Math.random()<.6,lane=park?(Math.random()<.5?-1:1)*R(4.4,4.9):R(-3.5,3.5);
  const x=v?k+lane:o,z=v?o:k+lane,ry=(v?0:Math.PI/2)+(park?0:R(-.9,.9))+(Math.random()<.5?Math.PI:0);car(x,z,ry,Math.random()<.16)}
 for(const a of lines)for(const b of lines){if(blocked(a,b,8))continue;
  for(const[sx,sz]of[[1,1],[-1,-1]])if(Math.random()<.6){const x=a+sx*(ROAD/2+.5),z=b+sz*(ROAD/2+.5);if(!solid(x,z,.5)){B3(x,1.2,z,.07,2.4,.07,0x7a7a76,9);B3(x,2.35,z,.62,.62,.05,0x9a2a22,12,sx>0?0:Math.PI)}}
  if(Math.random()<.35){const x=a-(ROAD/2+.6),z=b+(ROAD/2+.9);if(!solid(x,z,.5)){B3(x,.42,z,.24,.55,.24,pick([0xa82a1e,0xc8a020]),9);B3(x,.74,z,.3,.1,.3,0x6a6a66,9)}}
  if(Math.random()<.12){for(let j=0;j<3;j++){const x=a+R(-4,4),z=b+R(-4,4);B3(x,.55,z,1.7,.22,.08,0xd86a2a,12,R(0,3));B3(x,.3,z,1.4,.6,.5,0x3a3a36,9,R(0,3))}
   const rx=a+R(-3,3),rz=b+(Math.random()<.5?-1:1)*R(3,5);for(let r=0;r<3;r++)for(let j=0;j<6;j++)B3(rx-1.6+j*.55+(r%2)*.27,.25+r*.22,rz,.52,.22,.32,0x9a8a6a,13)}
  if(Math.random()<.5){const x=a+R(-3,3),z=b+R(-3,3);if(!solid(x,z,.5))F3(x,.012,z,.7,.02,.7,0x2a2a28,9)}}
 for(let i=0;i<34;i++){const k=Math.floor(R(1,10))*CELL-HALF,o=R(-HALF+10,HALF-10),v=Math.random()<.5,sd=Math.random()<.5?-1:1,x=v?k+sd*(ROAD/2+.8):o,z=v?o:k+sd*(ROAD/2+.8);
  if(blocked(x,z,2)||solid(x,z,.8)||houseAt(x,z))continue;B3(x,.45,z,.6,.9,.6,0x4a3a2a,9);B3(x,.9,z,.66,.06,.66,0x3a2a20,9);flames(x,.92,z,.75);addCol({x,z,hw:.35,hd:.35})}
 // trash, rubble and paper drifts on pavements and in gutters
 for(let i=0;i<360;i++){const x=R(-HALF+5,HALF-5),z=R(-HALF+5,HALF-5);if(blocked(x,z,2)||houseAt(x,z)||solid(x,z,.8))continue;const t=Math.random();
  if(t<.35){const c=pick([0x7a746a,0x8a4a36,0x6a665e,0x9a968c]);for(let j=0;j<4+Math.floor(R(0,6));j++){const q=R(.15,.5);B3(x+R(-.9,.9),q/2,z+R(-.9,.9),q,q*R(.5,1),q*R(.7,1.2),c,13,R(0,3))}}
  else if(t<.7){for(let j=0;j<1+Math.floor(R(0,4));j++)B3(x+R(-.6,.6),.25,z+R(-.6,.6),.55,.5,.5,pick([0x1e2024,0x26282c,0x2e3a2e,0x3a3428]),9,R(0,3))}
  else if(t<.85){for(let j=0;j<5;j++)B3(x+R(-1.5,1.5),.02,z+R(-1.5,1.5),R(.15,.35),.02,R(.2,.35),pick([0xc8c0b0,0xa8a090,0x9a3a2a,0x5a6a8a]),12,R(0,3))}
  else weeds(x,z,8)}
 MID=0}
function freePt(cx,cz,rad,minR=0,lv=0){for(let i=0;i<14;i++){const a=R(0,6.283),r=R(minR,rad),x=cx+Math.cos(a)*r,z=cz+Math.sin(a)*r;if(!solid(x,z,1,lv))return{x,z,lv}}return{x:cx,z:cz,lv}}
const STYPES=Object.keys(SITE);
// night light map: pools of light from the streetlamps that still work (and later fires), read by the voxel shader
const LMN=512,LMD=new Uint8Array(LMN*LMN*4),LMT=new THREE.DataTexture(LMD,LMN,LMN,THREE.RGBAFormat);LMT.magFilter=LMT.minFilter=THREE.LinearFilter;
function lmSplat(x,z,r,R0,G0,B0,A0=0){const s=LMN/760,cx=(x+380)*s,cz=(z+380)*s,rr=r*s;for(let j=Math.max(0,Math.floor(cz-rr));j<=Math.min(LMN-1,Math.ceil(cz+rr));j++)for(let i=Math.max(0,Math.floor(cx-rr));i<=Math.min(LMN-1,Math.ceil(cx+rr));i++){
 const d=Math.hypot(i+.5-cx,j+.5-cz)/rr;if(d>=1)continue;const w=Math.pow(1-d*d,2),o=(j*LMN+i)*4;LMD[o]=Math.min(255,LMD[o]+R0*w);LMD[o+1]=Math.min(255,LMD[o+1]+G0*w);LMD[o+2]=Math.min(255,LMD[o+2]+B0*w);LMD[o+3]=Math.min(255,LMD[o+3]+A0*w)}LMT.needsUpdate=true}
for(const[x,z]of LAMPS)if(Math.random()<.4)lmSplat(x,z,8,230,150,70);
for(const f of FIRES)lmSplat(f.x,f.z,9*f.s+3,0,0,0,240);
VU.uLM.value=LMT;
bake(STAT,true);bake(FLAT,false);{const G=new Map();for(const it of IFL){const id=it[3]>>3;let l=G.get(id);if(!l)G.set(id,l=[]);l.push(it)}for(const[id,l]of G){const m=bake1(l,true);m.visible=false;houses[id].fm=m;houses[id].ivis=false}}STAT.length=FLAT.length=IFL.length=0;for(const c of CHK.values())buildChunk(c);
{const g=ground.geometry,pa=g.attributes.position,n=pa.count,vx=new Float32Array(n*3),cl=new Float32Array(n*3),cu=new Float32Array(n).fill(-1),mm=new Float32Array(n).fill(5),cc=LIN(0x3e3d39);
 for(let i=0;i<n;i++){vx[i*3]=pa.getX(i)/.5;vx[i*3+2]=-pa.getY(i)/.5;cl[i*3]=cc.r;cl[i*3+1]=cc.g;cl[i*3+2]=cc.b}
 g.setAttribute('aVox',new THREE.BufferAttribute(vx,3));g.setAttribute('color',new THREE.BufferAttribute(cl,3));g.setAttribute('aCut',new THREE.BufferAttribute(cu,1));g.setAttribute('aMat',new THREE.BufferAttribute(mm,1));ground.material=voxMat()}
// doors and window glass: instanced so they can swing, shatter and hide with the cutaway
const DGEO=new THREE.BoxGeometry(1,1,1).translate(.5,.5,0);
const IDr=instanced(DGEO,doors.length+1,true),IGl=instanced(BOX,wins.length+1,false);IGl.material.transparent=true;IGl.material.opacity=.45;IGl.material.depthWrite=false;
doors.forEach(d=>IDr.setColorAt(d.id,ccol(d.ext?0x5a3a24:0x8a6a4a)));wins.forEach(w=>IGl.setColorAt(w.id,ccol(0x6a8a9a)));IDr.count=doors.length;IGl.count=wins.length;
let doorDirty=true,winDirty=true;const openDoors=new Set();
const cutHid=(B,lv)=>lv>CUTLV[B.id]||lv>CUTU.uAll.value;
function drawOpenings(){if(doorDirty){doorDirty=false;for(const d of doors){if(d.broken||cutHid(d.B,d.lv))D3.scale.set(0,0,0);else D3.scale.set(d.w-.06,2.25,.07);
   D3.position.set(d.hx,d.lv*FH,d.hz);D3.rotation.set(0,(d.horiz?0:-Math.PI/2)+(d.open?-Math.PI/2*d.sw:0),0);D3.updateMatrix();IDr.setMatrixAt(d.id,D3.matrix)}IDr.instanceMatrix.needsUpdate=true}
 if(winDirty){winDirty=false;for(const w of wins){if(w.broken||cutHid(w.B,w.lv))D3.scale.set(0,0,0);else D3.scale.set(w.horiz?w.w:.05,1.15,w.horiz?.05:w.w);
   D3.position.set(w.x,w.lv*FH+1.52,w.z);D3.rotation.set(0,0,0);D3.updateMatrix();IGl.setMatrixAt(w.id,D3.matrix)}IGl.instanceMatrix.needsUpdate=true}}
const OPEN=new Set(),HRV=new THREE.Vector3();let hovB=null,hovT=0;
function hoverB(){if(S.mx===undefined||anyUI())return null;HRV.set(S.mx/innerWidth*2-1,-S.my/innerHeight*2+1,.5).unproject(cam).sub(cam.position).normalize();const o=cam.position;
 for(let t=1;t<460;t+=.7){const y=o.y+HRV.y*t;if(y<-.1)break;const x=o.x+HRV.x*t,z=o.z+HRV.z*t,B=houseAt(x,z);if(B&&y<B.nf*FH+3)return B}return null}
const occB=e=>e.lv>0&&e.B?e.B:houseAt(e.x,e.z);
function rtsHid(e){if(S.mode!=='rts')return false;const B=occB(e);return !!B&&!OPEN.has(B.id)}
function cutaway(){const want=new Map();
 if(S.mode==='tps'){if(P.lv>0||roomAt(P.x,P.z,0)){const B=houseAt(P.x,P.z)||P.B;if(B)want.set(B.id,P.lv)}}
 else{for(const e of COL){if(e.dead)continue;const B=occB(e);if(B){const l=want.get(B.id);want.set(B.id,l===undefined?e.lv:Math.min(l,e.lv))}}
  hovT-=1;if(hovT<=0){hovT=3;hovB=hoverB()}if(hovB&&!want.has(hovB.id))want.set(hovB.id,Math.min(S.viewL,hovB.nf-1))}
 let ch=false;for(const id of OPEN)if(!want.has(id)){CUTLV[id]=255;CUTD[id*4]=255;ch=true}
 for(const[id,l]of want)if(CUTLV[id]!==l){CUTLV[id]=l;CUTD[id*4]=l;ch=true}
 OPEN.clear();for(const id of want.keys())OPEN.add(id);
 if(CUTU.uAll.value!==99){CUTU.uAll.value=99;ch=true}
 if(ch){CUTT.needsUpdate=true;doorDirty=winDirty=true}
 const cx=cam.position.x,cz=cam.position.z,tps=S.mode==='tps';
 for(const B of houses){const show=OPEN.has(B.id)||(tps&&Math.abs(B.x-cx)<75+B.hw&&Math.abs(B.z-cz)<75+B.hd);if(B.ivis!==show){B.ivis=show;if(B.fm)B.fm.visible=show}if(B.ich&&B.ich.mesh)B.ich.mesh.visible=show}}
const siteLeft=s=>wt(s.stock);
function siteUpdate(s){}
const nextRoom=(B,from)=>{let best=null,bd=1e9;for(const s of B.rooms){if(s===from||siteLeft(s)<.5||s.claim>0)continue;const d=dist(s,from)+Math.abs(s.lv-from.lv)*6;if(d<bd){bd=d;best=s}}return best};

