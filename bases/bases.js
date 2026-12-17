'use strict';
/* ================= bases =================
 A base starts from a real building you claim as its HQ (takeover.js: barricade, then set up an outpost).
 The HQ is fortified around its own doors, windows and roof (fort.js). Around it is a round build zone
 (zoneR) that grows with the base level: everything you build goes inside it (builder.js).
 Nothing is built for you: walls, gates and towers are pieces you place. A placed wall or gate is a
 b.fac entry with f.seg (builders put it up like any building); once built it becomes a wall section:
 b.secs[i] (its ends), b.wall[i] (health), b.wb[i] (tier). Zombies must break a section to get in;
 your people pass. */
const bases=[];let bid=0;
const TIER=['','Wooden palisade','Scrap-metal wall','Cinder-block wall','HESCO barrier','Concrete T-wall','Sandbags'];
const SEC=4;                                   // wall section length
const zoneR=b=>30+4.5*(b.lvl-1);               // build zone radius: 30 m at level 1, 70 m at level 10
// "radius" of the base proper (deposit, guard, siege checks elsewhere): the HQ plus a short yard
const brad=b=>b.hq?Math.max(b.hq.hw,b.hq.hd)+9:12;
const wallN=b=>b.secs?b.secs.length:0;
// a finished blacksmith forges reinforcements: +30% wall health
const wallMax=b=>Math.round((60+40*Math.min(b.lvl,5))*(nBuilt(b,'blacksmith')?1.3:1));
// inside the build zone (kept under its old name: other threads call it)
const insideRect=(b,x,z,m=0)=>!!b.secs&&Math.hypot(x-b.x,z-b.z)<zoneR(b)+m;
const isPiece=f=>!!f.seg;
const nBuildings=b=>b.fac.filter(f=>!f.seg&&!f.emp).length;   // wall, trench and emplacement pieces take no slot
// building slots grow with the level; converted buildings and wall pieces take no slot
const slotsOf=b=>4+b.lvl*2+b.fac.filter(f=>f.conv).length;
const nBuilt=(b,t)=>{let n=0;for(const f of b.fac)if(f.t===t&&f.built)n+=f.conv?2:1;return n};   // a converted building counts double
const bedsOf=b=>3+6*nBuilt(b,'beds')+10*nBuilt(b,'barracks');
function recap(b){const s=nBuilt(b,'storage');b.cap={food:60+s*80,water:60+s*80,scrap:60+s*80,ammo:300+s*800,meds:60+s*80};b.tower=nBuilt(b,'tower')>0;wallDirty=true}
const residents=b=>COL.filter(e=>e.home===b);
const homeBase=()=>(P&&P.home&&bases.includes(P.home))?P.home:bases[0]||null;
const totalBeds=()=>bases.reduce((s,b)=>s+bedsOf(b),0);
const recruitCap=()=>4+totalBeds();
function baseAt(e){const h=e.home;if(h&&h.cap&&insideRect(h,e.x,e.z))return h;for(const b of bases)if(insideRect(b,e.x,e.z))return b;return null}
let wallDirty=true,facDirty=true;

/* ---- layout: the build zone, and wall sections from built pieces ---- */
// the building to claim at (x,z): the one you stand in, or the nearest within reach
function hqNear(x,z,reach){const h=houseAt(x,z);if(h)return h;let best=null,bd=reach;
 for(const H of houses){if(bases.some(b=>b.hq===H))continue;const d=Math.hypot(Math.max(0,Math.abs(x-H.x)-H.hw),Math.max(0,Math.abs(z-H.z)-H.hd));if(d<bd){bd=d;best=H}}return best}
function layout(b){const R=zoneR(b);b.rect={x0:b.x-R,x1:b.x+R,z0:b.z-R,z1:b.z+R};if(!b.secs){b.secs=[];b.wb=[]}if(!b.wall||b.wall.length!==b.secs.length)b.wall=b.secs.map(()=>wallMax(b))}
// a finished wall or gate piece becomes a wall section
function addSection(b,f){f.si=b.secs.length;b.secs.push({x0:f.seg.x0,z0:f.seg.z0,x1:f.seg.x1,z1:f.seg.z1,h:f.seg.h,th:f.seg.th,gate:f.t==='gate'});b.wall.push(wallMax(b));b.wb.push(f.tier||1);wallDirty=true}
// index of the wall section nearest (x,z)
function segOf(b,x,z){let bi=0,bd=1e9;b.secs.forEach((s,i)=>{const d=segD(s,x,z).d;if(d<bd){bd=d;bi=i}});return bi}
// distance from (x,z) to a section, and which side of it the point is on
function segD(s,x,z){const vx=s.x1-s.x0,vz=s.z1-s.z0,L2=vx*vx+vz*vz||1,t=clamp(((x-s.x0)*vx+(z-s.z0)*vz)/L2,0,1),px=s.x0+vx*t,pz=s.z0+vz*t;
 return{d:Math.hypot(x-px,z-pz),px,pz,side:Math.sign(vx*(z-s.z0)-vz*(x-s.x0))||1,nx:-vz/Math.sqrt(L2),nz:vx/Math.sqrt(L2)}}
// a point beside wall section i on the HQ's side, for repairers (hook for colony.js)
function wallPt(b,i){const s=b.secs[i],q=segD(s,b.x,b.z),k=q.side*1.2;return{x:(s.x0+s.x1)/2+q.nx*k,z:(s.z0+s.z1)/2+q.nz*k}}
// dug trench pieces (refreshed by builder.js); inTrench(x,z) says whether a point is down in one (a hook for cover in combat)
const TRL=[];
function inTrench(x,z){for(const s of TRL){if(Math.abs(x-s.x0)>3&&Math.abs(x-s.x1)>3||Math.abs(z-s.z0)>3&&Math.abs(z-s.z1)>3)continue;if(segD(s,x,z).d<s.w/2)return true}return false}
// zombies stop at a standing wall section; they stand on their side of it and batter it (sets e.blk for ai.js)
function baseBlock(e){e.blk=null;
  // zombies wade through trenches at under half speed
  if(TRL.length&&e._tx!==undefined&&inTrench(e.x,e.z)){e.x=e._tx+(e.x-e._tx)*.45;e.z=e._tz+(e.z-e._tz)*.45}e._tx=e.x;e._tz=e.z;
 for(const b of bases){if(!b.secs||!b.secs.length||Math.abs(e.x-b.x)>zoneR(b)+3||Math.abs(e.z-b.z)>zoneR(b)+3)continue;
  for(let i=0;i<b.secs.length;i++){if(!b.wb[i]||b.wall[i]<=0)continue;const s=b.secs[i],q=segD(s,e.x,e.z);if(q.d>.7)continue;
   const sd=e.pside&&e.pside.i===i&&e.pside.b===b?e.pside.s:q.side;e.x=q.px+q.nx*sd*.7;e.z=q.pz+q.nz*sd*.7;e.blk={b,i};return}
  // remember which side of the nearest section it is on, so it can't be pushed through
  if(b.secs.length){const i=segOf(b,e.x,e.z),q=segD(b.secs[i],e.x,e.z);if(q.d<2.5)e.pside={b,i,s:q.side};else e.pside=null}}}

/* ---- yard building spots (colony screen's Build tab): a grid near the HQ, inside the zone ---- */
function yardSpots(b){const H=b.hq,out=[],hx=H?H.x:b.x,hz=H?H.z:b.z,R=Math.min(zoneR(b),34);
 for(let x=hx-R;x<=hx+R;x+=4)for(let z=hz-R;z<=hz+R;z+=4){if(Math.hypot(x-b.x,z-b.z)>zoneR(b)-3)continue;
  if(H&&Math.abs(x-H.x)<H.hw+3.6&&Math.abs(z-H.z)<H.hd+3.6)continue;
  // keep clear of other buildings in the compound: they may be converted, with props around them
  if(houses.some(o=>o!==H&&Math.abs(x-o.x)<o.hw+6&&Math.abs(z-o.z)<o.hd+6))continue;if(solid(x,z,2.4)||TER.wet(x,z)||TER.rough(x,z,2.5)>.8)continue;
  out.push({x,z,d:Math.hypot(x-hx,z-hz)})}
 return out.sort((p,q)=>p.d-q.d)}
// turn a yard building's front toward the HQ, square to the compound
function faceHQ(b,x,z){const dx=b.x-x,dz=b.z-z;return Math.abs(dx)>Math.abs(dz)?(dx>0?Math.PI/2:-Math.PI/2):(dz>0?0:Math.PI)}

// walls redraw at most four times a second: zombies batter them every frame in a siege
let wallT=0;
function drawBases(){TKO.tick();TKO.draw();BUILD.tick();const now=performance.now();if(wallDirty&&now-wallT>250){wallDirty=false;wallT=now;FORT.draw()}if(facDirty||BLD.stale()){facDirty=false;BLD.draw();CONV.draw();if(bases.some(b=>b.fac.some(f=>f.seg&&!f.built)))wallDirty=true}}
// (re)builds a base's zone and fortification; b.wall=null first fully repairs its walls (colony screen upgrade)
function buildBase(b){layout(b);recap(b);FORT.harden(b);wallDirty=facDirty=true}
function newBase(x,z,hq){const H=hq||hqNear(x,z,60);if(H){x=H.x;z=H.z}
 const b={id:bid++,name:BNAMES[bases.length]||'Outpost '+(bases.length+1),x,z,hq:H,lvl:1,stock:Z(),tgt:Z(),man:Z(),auto:{food:true,water:true,scrap:true,ammo:true,meds:true},lock:{food:false,water:false,scrap:false,ammo:false,meds:false},
 reserved:Z(),inbound:Z(),rate:Z(),prev:Z(),fac:[],pri:1,scavPri:'any',recipe:'ammo',morale:60,deaths:0,alerts:[],siege:0,medUse:0,res:[]};bases.push(b);if(H)H.known=true;buildBase(b);return b}
const clearSpot=(x,z)=>!solid(x,z,4)&&[0,1,2,3,4,5,6,7].filter(i=>solid(x+Math.cos(i*.785)*7,z+Math.sin(i*.785)*7,1)).length<=3;
function foundBase(){if(CONV.tryOpen(hqNear(P.x,P.z,4)))return;
 if(bases.length>=5)return log('Five bases is the most one colony can hold.');
 const H=hqNear(P.x,P.z,4);if(!H)return log('Stand in or next to a building to claim it as your HQ.');
 if(bases.some(b=>b.hq===H))return log('That building is already a base.');
 if(bases.some(b=>dist(b,H)<60))return log('Too close to another base. Spread out.');
 if(P.inv.scrap<10)return log('Claiming a building needs 10 scrap in your pack to fortify it. Search crates and buildings.');
 P.inv.scrap-=10;const b=newBase(H.x,H.z,H);log(`Claimed the ${H.model||'building'} as ${b.name}. Your people board it up. Press B in the command view to build. Your pack gets unloaded into its stockpile when you walk in.`,'#6fd36a');
 COL.forEach(e=>{if(!e.home)e.home=b});P.inside=null}
function placeFac(b,t,quiet){if(nBuildings(b)>=slotsOf(b)){if(!quiet)log(`${b.name} has no free building slots. Upgrade the base.`);return null}
 const sp=yardSpots(b).find(p=>b.fac.every(f=>Math.hypot(f.x-p.x,f.z-p.z)>4.6));if(!sp){if(!quiet)log(`No clear ground left inside ${b.name}.`);return null}
 const f={t,slot:b.fac.length,x:sp.x,z:sp.z,ry:faceHQ(b,sp.x,sp.z),built:false,prog:0,paid:0,wk:0};b.fac.push(f);facDirty=true;if(!quiet)log(`${FT[t].n} planned at ${b.name}. Builders need ${FT[t].cost} scrap there.`);return f}
// converting a house costs more than a new yard building, and counts double (bigger, stronger: nBuilt)
const facCost=f=>f.seg?(f.cost||FT[f.t].cost*(f.tier||1)):f.conv?Math.ceil(FT[f.t].cost*1.5):FT[f.t].cost;
function computeTargets(b){const res=b.res,n=res.length;let g=0;for(const e of res)if(e.job==='guard')g++;
 let site=0;for(const f of b.fac)if(!f.built)site+=facCost(f)-f.paid;let wl=0;b.wall.forEach((h,i)=>{if(b.wb&&b.wb[i])wl+=(wallMax(b)-h)/20});
 const auto={food:Math.ceil(n*4+4),water:Math.ceil(n*5+4),scrap:Math.ceil(site+(nBuilt(b,'workshop')?20:6)+wl),ammo:20+g*40+n*10,meds:Math.ceil(3+n*.4)};
 for(const r of RES)b.tgt[r]=Math.min(b.cap[r],b.auto[r]?auto[r]:b.man[r])}
