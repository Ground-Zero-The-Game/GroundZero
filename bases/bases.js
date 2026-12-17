'use strict';
/* ================= bases =================
 A base starts from a real building you claim as its HQ. The HQ is fortified around its own doors,
 windows and roof (fort.js). Around it is a rectangular compound: the HQ's footprint plus a yard that
 grows with the base level, cut back where it would run into a neighbouring building. Its wall is a
 run of sections with health (b.wall[i]) that you build tier by tier (b.wb[i], takeover.js); zombies must
 break a built section to get in, while your people pass. Yard buildings (FT, buildings.js) stand in the compound. */
const bases=[];let bid=0;
const TIER=['','Wooden palisade','Scrap-metal wall','Cinder-block wall','HESCO barrier','Concrete T-wall'];
const YARD=b=>8+3*b.lvl;                       // yard depth around the HQ, in metres
const SEC=4;                                   // wall section length
// "radius" of the base for inside/near checks elsewhere: the compound's larger half-size
const brad=b=>b.rect?Math.max(b.rect.x1-b.rect.x0,b.rect.z1-b.rect.z0)/2:9+b.lvl*2;
const wallN=b=>b.secs?b.secs.length:10;
// a finished blacksmith forges reinforcements: +30% wall health
const wallMax=b=>Math.round((60+40*b.lvl)*(nBuilt(b,'blacksmith')?1.3:1));
const insideRect=(b,x,z,m=0)=>b.rect&&x>b.rect.x0-m&&x<b.rect.x1+m&&z>b.rect.z0-m&&z<b.rect.z1+m;
// yard slots grow with the walls; converted buildings take no yard slot
const slotsOf=b=>2+b.lvl*2+b.fac.filter(f=>f.conv).length;
const nBuilt=(b,t)=>{let n=0;for(const f of b.fac)if(f.t===t&&f.built)n++;return n};
const bedsOf=b=>3+6*nBuilt(b,'beds')+10*nBuilt(b,'barracks');
function recap(b){const s=nBuilt(b,'storage');b.cap={food:60+s*80,water:60+s*80,scrap:60+s*80,ammo:300+s*800,meds:60+s*80};b.tower=nBuilt(b,'tower')>0;wallDirty=true}
const residents=b=>COL.filter(e=>e.home===b);
const homeBase=()=>(P&&P.home&&bases.includes(P.home))?P.home:bases[0]||null;
const totalBeds=()=>bases.reduce((s,b)=>s+bedsOf(b),0);
const recruitCap=()=>4+totalBeds();
function baseAt(e){const h=e.home;if(h&&h.cap&&insideRect(h,e.x,e.z))return h;for(const b of bases)if(insideRect(b,e.x,e.z))return b;return null}
let wallDirty=true,facDirty=true;

/* ---- layout: compound rectangle and wall sections ---- */
// the building to claim at (x,z): the one you stand in, or the nearest within reach
function hqNear(x,z,reach){const h=houseAt(x,z);if(h)return h;let best=null,bd=reach;
 for(const H of houses){if(bases.some(b=>b.hq===H))continue;const d=Math.hypot(Math.max(0,Math.abs(x-H.x)-H.hw),Math.max(0,Math.abs(z-H.z)-H.hd));if(d<bd){bd=d;best=H}}return best}
function layout(b){const H=b.hq,m=YARD(b),c=H?{x0:H.x-H.hw,x1:H.x+H.hw,z0:H.z-H.hd,z1:H.z+H.hd}:{x0:b.x-3,x1:b.x+3,z0:b.z-3,z1:b.z+3};
 const r={x0:c.x0-m,x1:c.x1+m,z0:c.z0-m,z1:c.z1+m},MIN=4.5;
 // pull a side in to clear each neighbouring building or compound it would cut through
 const obst=houses.filter(o=>o!==H).map(o=>({x0:o.x-o.hw,x1:o.x+o.hw,z0:o.z-o.hd,z1:o.z+o.hd})).concat(bases.filter(o=>o!==b&&o.rect).map(o=>o.rect));
 for(const o of obst){if(o.x1<r.x0-1||o.x0>r.x1+1||o.z1<r.z0-1||o.z0>r.z1+1)continue;
  const opts=[];if(o.x0-1.5>=c.x1+MIN)opts.push(['x1',o.x0-1.5]);if(o.x1+1.5<=c.x0-MIN)opts.push(['x0',o.x1+1.5]);
  if(o.z0-1.5>=c.z1+MIN)opts.push(['z1',o.z0-1.5]);if(o.z1+1.5<=c.z0-MIN)opts.push(['z0',o.z1+1.5]);
  if(!opts.length)continue;opts.sort((p,q)=>Math.abs(r[p[0]]-p[1])-Math.abs(r[q[0]]-q[1]));r[opts[0][0]]=opts[0][1]}
 const L=HALF-3;r.x0=Math.max(r.x0,-L);r.x1=Math.min(r.x1,L);r.z0=Math.max(r.z0,-L);r.z1=Math.min(r.z1,L);b.rect=r;
 // sections, walked so that each one's outward side is on its left: north (x1→x0), west, south, east
 const sides=[[r.x1,r.z0,r.x0,r.z0],[r.x0,r.z0,r.x0,r.z1],[r.x0,r.z1,r.x1,r.z1],[r.x1,r.z1,r.x1,r.z0]];b.secs=[];
 for(const[ax,az,bx,bz]of sides){const len=Math.hypot(bx-ax,bz-az),n=Math.max(1,Math.round(len/SEC));
  for(let i=0;i<n;i++)b.secs.push({x0:ax+(bx-ax)*i/n,z0:az+(bz-az)*i/n,x1:ax+(bx-ax)*(i+1)/n,z1:az+(bz-az)*(i+1)/n})}
 // the gate: the section in front of the HQ's main door (or the one nearest the street side)
 const dr=H&&doors.find(d=>d.B===H&&d.ext&&d.lv===0);const g=dr?{x:dr.x+(dr.horiz?0:Math.sign(dr.x-H.x))*30,z:dr.z+(dr.horiz?Math.sign(dr.z-H.z):0)*30}:{x:b.x,z:r.z1+30};
 let gi=0,gd=1e9;b.secs.forEach((s,i)=>{const d=Math.hypot((s.x0+s.x1)/2-g.x,(s.z0+s.z1)/2-g.z);if(d<gd){gd=d;gi=i}});b.gate=gi;b.secs[gi].gate=true}
// index of the wall section nearest (x,z)
function segOf(b,x,z){let bi=0,bd=1e9;b.secs.forEach((s,i)=>{const d=Math.hypot((s.x0+s.x1)/2-x,(s.z0+s.z1)/2-z);if(d<bd){bd=d;bi=i}});return bi}
// a point just inside wall section i, for repairers (hook for colony.js)
function wallPt(b,i){const s=b.secs[i],mx=(s.x0+s.x1)/2,mz=(s.z0+s.z1)/2,dx=b.x-mx,dz=b.z-mz,d=Math.hypot(dx,dz)||1;return{x:mx+dx/d*1.2,z:mz+dz/d*1.2}}
// zombies stop at a standing wall section; they stand outside it and batter it (sets e.blk for ai.js)
function baseBlock(e){e.blk=null;for(const b of bases){const r=b.rect;if(!r||e.x<r.x0-1||e.x>r.x1+1||e.z<r.z0-1||e.z>r.z1+1)continue;
  const dW=e.x-r.x0,dE=r.x1-e.x,dN=e.z-r.z0,dS=r.z1-e.z,m=Math.min(dW,dE,dN,dS);if(m>1.4)continue;
  const i=segOf(b,e.x,e.z);if(!b.wb||!b.wb[i]||b.wall[i]<=0)continue;
  if(m===dW)e.x=r.x0-.6;else if(m===dE)e.x=r.x1+.6;else if(m===dN)e.z=r.z0-.6;else e.z=r.z1+.6;e.blk={b,i}}}

/* ---- yard building spots: a grid over the yard, clear of the HQ, the walls and the gate road ---- */
function yardSpots(b){const r=b.rect,H=b.hq,out=[],g=b.secs[b.gate],gx=(g.x0+g.x1)/2,gz=(g.z0+g.z1)/2,hx=H?H.x:b.x,hz=H?H.z:b.z;
 const road=(x,z)=>{const vx=hx-gx,vz=hz-gz,L2=vx*vx+vz*vz||1,t=clamp(((x-gx)*vx+(z-gz)*vz)/L2,0,1);return Math.hypot(x-gx-vx*t,z-gz-vz*t)<4.2};
 for(let x=r.x0+3.4;x<=r.x1-3.4;x+=5.2)for(let z=r.z0+3.4;z<=r.z1-3.4;z+=5.2){
  if(H&&Math.abs(x-H.x)<H.hw+3.6&&Math.abs(z-H.z)<H.hd+3.6)continue;
  // keep clear of other buildings in the compound: they may be converted, with props around them
  if(houses.some(o=>o!==H&&Math.abs(x-o.x)<o.hw+6&&Math.abs(z-o.z)<o.hd+6))continue;if(road(x,z)||solid(x,z,2.4)||TER.wet(x,z)||TER.rough(x,z,2.5)>.8)continue;
  out.push({x,z,d:Math.hypot(x-hx,z-hz)})}
 return out.sort((p,q)=>p.d-q.d)}
// turn a yard building's front toward the HQ, square to the compound
function faceHQ(b,x,z){const dx=b.x-x,dz=b.z-z;return Math.abs(dx)>Math.abs(dz)?(dx>0?Math.PI/2:-Math.PI/2):(dz>0?0:Math.PI)}

// walls redraw at most four times a second: zombies batter them every frame in a siege
let wallT=0;
function drawBases(){TKO.tick();TKO.draw();const now=performance.now();if(wallDirty&&now-wallT>250){wallDirty=false;wallT=now;FORT.draw()}if(facDirty||BLD.stale()){facDirty=false;BLD.draw();CONV.draw()}}
// walls are built, not free: b.wb[i] is the tier standing on section i (0 = none). When the compound
// grows, each new section keeps the tier of the old section in the same direction from the HQ.
function buildBase(b){const old=b.secs,owb=b.wb;layout(b);
 if(!owb||!old)b.wb=b.secs.map(()=>0);else if(old.length!==b.secs.length||b.wb.length!==b.secs.length){const ang=s=>Math.atan2((s.z0+s.z1)/2-b.z,(s.x0+s.x1)/2-b.x);
  b.wb=b.secs.map(s=>{const a=ang(s);let bi=0,bd=9;old.forEach((o,i)=>{const d=Math.abs(Math.atan2(Math.sin(ang(o)-a),Math.cos(ang(o)-a)));if(d<bd){bd=d;bi=i}});return owb[bi]||0})}
 if(!b.wall||b.wall.length!==wallN(b))b.wall=Array(wallN(b)).fill(wallMax(b));recap(b);FORT.harden(b);wallDirty=facDirty=true}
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
 P.inv.scrap-=10;const b=newBase(H.x,H.z,H);log(`Claimed the ${H.model||'building'} as ${b.name}. Your people board it up. Build its walls from the right-click menu. Your pack gets unloaded into its stockpile when you walk in.`,'#6fd36a');
 COL.forEach(e=>{if(!e.home)e.home=b});P.inside=null}
function placeFac(b,t,quiet){if(b.fac.length>=slotsOf(b)){if(!quiet)log(`${b.name} has no free building slots. Upgrade its walls.`);return null}
 const sp=yardSpots(b).find(p=>b.fac.every(f=>Math.hypot(f.x-p.x,f.z-p.z)>4.6));if(!sp){if(!quiet)log(`No clear ground left inside ${b.name}.`);return null}
 const f={t,slot:b.fac.length,x:sp.x,z:sp.z,ry:faceHQ(b,sp.x,sp.z),built:false,prog:0,paid:0,wk:0};b.fac.push(f);facDirty=true;if(!quiet)log(`${FT[t].n} planned at ${b.name}. Builders need ${FT[t].cost} scrap there.`);return f}
// converting a building reuses its walls and roof: half the scrap
const facCost=f=>f.conv?Math.ceil(FT[f.t].cost*.5):FT[f.t].cost;
function computeTargets(b){const res=b.res,n=res.length;let g=0;for(const e of res)if(e.job==='guard')g++;
 let site=0;for(const f of b.fac)if(!f.built)site+=facCost(f)-f.paid;let wl=0;b.wall.forEach((h,i)=>{if(b.wb&&b.wb[i])wl+=(wallMax(b)-h)/20});
 const auto={food:Math.ceil(n*4+4),water:Math.ceil(n*5+4),scrap:Math.ceil(site+(nBuilt(b,'workshop')?20:6)+wl),ammo:20+g*40+n*10,meds:Math.ceil(3+n*.4)};
 for(const r of RES)b.tgt[r]=Math.min(b.cap[r],b.auto[r]?auto[r]:b.man[r])}
