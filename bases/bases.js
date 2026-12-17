'use strict';
/* ================= bases ================= */
const bases=[];let bid=0;
const brad=b=>9+b.lvl*2;
const SLOT_R=6.2;
const wallN=b=>10+b.lvl*5,wallMax=b=>60+40*b.lvl;
const segOf=(b,x,z)=>{let a=Math.atan2(z-b.z,x-b.x);if(a<0)a+=6.283;return Math.min(wallN(b)-1,Math.floor(a/6.283*wallN(b)))};
const slotsOf=b=>2+b.lvl*2;
const nBuilt=(b,t)=>{let n=0;for(const f of b.fac)if(f.t===t&&f.built)n++;return n};
const bedsOf=b=>3+6*nBuilt(b,'beds');
function recap(b){const s=nBuilt(b,'storage');b.cap={food:60+s*80,water:60+s*80,scrap:60+s*80,ammo:300+s*800,meds:60+s*80};b.tower=nBuilt(b,'tower')>0}
const residents=b=>COL.filter(e=>e.home===b);
const homeBase=()=>(P&&P.home&&bases.includes(P.home))?P.home:bases[0]||null;
const totalBeds=()=>bases.reduce((s,b)=>s+bedsOf(b),0);
const recruitCap=()=>4+totalBeds();
function baseAt(e){const h=e.home;if(h&&h.cap&&dist(e,h)<brad(h))return h;for(const b of bases)if(dist(e,b)<brad(b))return b;return null}
const IW=instanced(BOX,5*40,true),IFc=instanced(BOX,80,true);let wallDirty=true,facDirty=true;
function drawBases(){
 if(wallDirty){wallDirty=false;let n=0;for(const b of bases){const N=wallN(b),r=brad(b),wh=1+b.lvl*.35;for(let i=0;i<N;i++){const f=b.wall[i]/wallMax(b);if(f<=0)continue;const a=(i+.5)/N*6.283;
   D3.position.set(b.x+Math.cos(a)*r,wh*Math.max(.15,f)/2,b.z+Math.sin(a)*r);D3.rotation.set(0,-a+Math.PI/2,0);D3.scale.set(r*6.283/N*.95,wh*Math.max(.15,f),.5);D3.updateMatrix();IW.setMatrixAt(n,D3.matrix);IW.setColorAt(n,ccol(i%2?0x5b5246:0x6b5f4e));n++}}
  IW.count=n;IW.instanceMatrix.needsUpdate=true;IW.instanceColor.needsUpdate=true}
 if(facDirty){facDirty=false;let n=0;for(const b of bases)for(const f of b.fac){const h=f.t==='tower'?6:f.t==='beds'?1.8:1.4,y=f.built?h:.3+h*(f.prog/FT[f.t].work)*.8;
   D3.position.set(f.x,y/2,f.z);D3.rotation.set(0,0,0);D3.scale.set(2.4,y,2.4);D3.updateMatrix();IFc.setMatrixAt(n,D3.matrix);RC2.setHex(FT[f.t].col).convertSRGBToLinear();if(!f.built)RC2.multiplyScalar(.5);IFc.setColorAt(n,RC2);n++}
  IFc.count=n;IFc.instanceMatrix.needsUpdate=true;if(IFc.instanceColor)IFc.instanceColor.needsUpdate=true}}
function buildBase(b){if(b.g)scene.remove(b.g);const g=new THREE.Group();b.g=g;g.position.set(b.x,0,b.z);
 const disc=new THREE.Mesh(new THREE.CircleGeometry(brad(b),36),new THREE.MeshBasicMaterial({color:0x6fd36a,transparent:true,opacity:.07,depthWrite:false}));disc.rotation.x=-Math.PI/2;disc.position.y=.15;g.add(disc);
 const pole=new THREE.Mesh(BOX,mat(0x777066));pole.scale.set(.2,6,.2);pole.position.y=3;g.add(pole);
 const fl=new THREE.Mesh(BOX,mat(0x6fd36a));fl.scale.set(.1,1.2,2);fl.position.set(0,5.3,1);g.add(fl);
 if(!b.wall||b.wall.length!==wallN(b))b.wall=Array(wallN(b)).fill(wallMax(b));recap(b);wallDirty=facDirty=true;scene.add(g)}
function newBase(x,z){const b={id:bid++,name:BNAMES[bases.length]||'Outpost '+(bases.length+1),x,z,lvl:1,stock:Z(),tgt:Z(),man:Z(),auto:{food:true,water:true,scrap:true,ammo:true,meds:true},lock:{food:false,water:false,scrap:false,ammo:false,meds:false},
 reserved:Z(),inbound:Z(),rate:Z(),prev:Z(),fac:[],pri:1,scavPri:'any',recipe:'ammo',morale:60,deaths:0,alerts:[],siege:0,medUse:0,res:[]};bases.push(b);buildBase(b);return b}
const clearSpot=(x,z)=>!solid(x,z,4)&&[0,1,2,3,4,5,6,7].filter(i=>solid(x+Math.cos(i*.785)*7,z+Math.sin(i*.785)*7,1)).length<=3;
function foundBase(){if(bases.length>=5)return log('Five bases is the most one colony can hold.');if(P.inv.scrap<10)return log('A base needs 10 scrap in your pack. Search crates and buildings.');
 if(bases.some(b=>dist(b,P)<45))return log('Too close to another base. Spread out.');if(!clearSpot(P.x,P.z))return log('Too cramped here. Find open ground: an empty lot or a crossroads.');
 P.inv.scrap-=10;const b=newBase(P.x,P.z);log(`Founded ${b.name}. Your pack gets unloaded into its stockpile when you walk in.`,'#6fd36a');
 COL.forEach(e=>{if(!e.home)e.home=b});P.inside=null}
function placeFac(b,t,quiet){if(b.fac.length>=slotsOf(b)){if(!quiet)log(`${b.name} has no free building slots. Upgrade its walls.`);return null}
 const used=new Set(b.fac.map(f=>f.slot));let s=0;while(s<12&&(used.has(s)||solid(b.x+Math.cos(s/12*6.283+.26)*SLOT_R,b.z+Math.sin(s/12*6.283+.26)*SLOT_R,1.6)))s++;if(s>=12){if(!quiet)log(`No clear ground left inside ${b.name}.`);return null}
 const a=s/12*6.283+.26,f={t,slot:s,x:b.x+Math.cos(a)*SLOT_R,z:b.z+Math.sin(a)*SLOT_R,built:false,prog:0,paid:0,wk:0};b.fac.push(f);facDirty=true;if(!quiet)log(`${FT[t].n} planned at ${b.name}. Builders need ${FT[t].cost} scrap there.`);return f}
const facCost=f=>FT[f.t].cost;
function computeTargets(b){const res=b.res,n=res.length;let g=0;for(const e of res)if(e.job==='guard')g++;
 let site=0;for(const f of b.fac)if(!f.built)site+=facCost(f)-f.paid;let wl=0;for(const h of b.wall)wl+=(wallMax(b)-h)/20;
 const auto={food:Math.ceil(n*4+4),water:Math.ceil(n*5+4),scrap:Math.ceil(site+(nBuilt(b,'workshop')?20:6)+wl),ammo:20+g*40+n*10,meds:Math.ceil(3+n*.4)};
 for(const r of RES)b.tgt[r]=Math.min(b.cap[r],b.auto[r]?auto[r]:b.man[r])}

