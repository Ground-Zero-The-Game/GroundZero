'use strict';
{
const $=id=>document.getElementById(id);
const R=(a,b)=>a+Math.random()*(b-a), clamp=(v,a,b)=>Math.max(a,Math.min(b,v)), pick=a=>a[Math.floor(Math.random()*a.length)];
const dist=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const DAYLEN=360,HALF=230,CELL=46,ROAD=12,RNG=20,BG=20;

/* ================= resources, facilities, jobs ================= */
const RES=['food','water','scrap','ammo','meds'];
const RI={food:{n:'Food',c:0xd8b25a,css:'#d8b25a',w:1},water:{n:'Water',c:0x4aa3d8,css:'#5ab4e8',w:1},scrap:{n:'Scrap',c:0x9a948a,css:'#b8b2a6',w:1},ammo:{n:'Ammo',c:0xe47e4c,css:'#e47e4c',w:.05},meds:{n:'Meds',c:0xeeeeee,css:'#f0f0f0',w:.5}};
const Z=()=>({food:0,water:0,scrap:0,ammo:0,meds:0});
const wt=v=>RES.reduce((s,r)=>s+v[r]*RI[r].w,0);
const FT={
 storage:{n:'Storage',cost:15,work:20,col:0x7a6a4e,d:'+80 of every resource, +800 ammo'},
 beds:{n:'Bunkhouse',cost:12,work:20,col:0x6a5a7a,d:'+6 beds. Rested people work faster and stay happier'},
 garden:{n:'Garden',cost:18,work:25,col:0x5f8a3a,slots:3,job:'farm',d:'Up to 3 farmers, about 5 food a day each. Uses water'},
 well:{n:'Water collector',cost:14,work:20,col:0x3a7aa0,slots:2,job:'water',d:'4 water a day on its own, +8 per worker'},
 workshop:{n:'Workshop',cost:25,work:35,col:0x8a5a3a,slots:2,job:'craft',d:'Crafters turn scrap into ammo, or scrap and water into meds'},
 infirmary:{n:'Infirmary',cost:28,work:35,col:0xc8c8c8,slots:1,job:'medic',d:'A medic heals everyone in the base fast, using meds'},
 tower:{n:'Watchtower',cost:20,work:30,col:0x5a5a5a,d:'Guards here shoot farther. +6 morale'}
};
const JOBS={idle:'Idle',follow:'Follow you',guard:'Guard',farm:'Farmer',water:'Water worker',craft:'Crafter',medic:'Medic',build:'Builder',scav:'Scavenger',haul:'Hauler'};
const STATION={farm:'garden',water:'well',craft:'workshop',medic:'infirmary'};
const TRAITS={'Packmule':'Carries 50% more','Sharpshooter':'Much better aim','Green thumb':'Farms 40% faster','Tinkerer':'Crafts 40% faster','Light eater':'Eats 40% less','Insomniac':'Needs less sleep','Tough':'+40 health','Quick':'Moves 15% faster','Hoarder':'Brings home 30% more loot'};
const SITE={
 house:{n:'House',w:5,col:0xb8a27a,s:{food:[3,9],water:[2,7],scrap:[3,8],ammo:[0,20],meds:[0,2]}},
 grocery:{n:'Grocery',w:2,col:0xd8b25a,s:{food:[25,45],water:[15,30]}},
 pharmacy:{n:'Pharmacy',w:1,col:0xf0f0f0,s:{meds:[8,18],water:[3,8]}},
 gunshop:{n:'Gun shop',w:1,col:0xe47e4c,s:{ammo:[120,240],scrap:[3,8]}},
 hardware:{n:'Hardware store',w:2,col:0x9a948a,s:{scrap:[45,90]}},
 warehouse:{n:'Warehouse',w:1.5,col:0x8a7a5a,s:{scrap:[20,35],food:[10,22],water:[10,22]}}
};

/* ================= state ================= */
const S={time:.3,day:1,mode:'tps',fp:false,menu:true,speed:1,pausedU:false,clock:0,hordeDay:0,spT:0,facT:0,kills:0,flash:0,lockFail:false,pathBudget:0,
 today:{looted:0,hauled:0,grown:0,water:0,crafted:0,eaten:0,drunk:0,built:0},yday:null,search:null,sleepFF:false};
const FAC={
 you:{name:'Your colony',col:0x6fd36a},
 wardens:{name:'Wardens',col:0x4a7fe0,rep:10,need:40,home:{x:-165,z:-165},cost:'',css:'#7aa7f0'},
 scrappers:{name:'Scrappers',col:0xe0902e,rep:0,need:25,home:{x:165,z:-160},cost:'4 scrap',css:'#f0aa5a'},
 reavers:{name:'Reavers',col:0xc8352d,rep:-50,need:55,home:{x:160,z:165},cost:'',css:'#ef6a5f'},
 drifters:{name:'Drifters',col:0x8f8f86,rep:5,need:0,cost:'2 food',css:'#bdbdb4'}
};
const FL=['wardens','scrappers','reavers','drifters'];
const REL={'reavers|wardens':-80,'reavers|scrappers':-40,'scrappers|wardens':20};
const frel=(a,b)=>REL[[a,b].sort().join('|')]||0;
const NAMES='Mara Jonah Ike Rosa Dex Lena Tobi Wren Cole Nadia Ash Juno Pike Ola Remy Sage Hank Ivy Moss Kit Bo Faye Gus Lux Ren Tess Vic Yara Zed Odie Cass Eli Hale Nico Rue Sol Tam Uma Vee Abe Bram Cleo Dov Esme Finn Gail Hugo Iris Jax Kai Lou Mina Ned Opal Pax Quin Rhea Sid Tova'.split(' ');
const BNAMES=['Rooftop','Depot','Chapel','Yard','Tower'];

/* ================= three ================= */
const ren=new THREE.WebGLRenderer({antialias:true});ren.setPixelRatio(Math.min(devicePixelRatio,1.75));ren.setSize(innerWidth,innerHeight);
ren.shadowMap.enabled=true;ren.shadowMap.type=THREE.PCFSoftShadowMap;
$('game').appendChild(ren.domElement);const cvs=ren.domElement;
const scene=new THREE.Scene();scene.fog=new THREE.Fog(0x55524a,50,240);scene.background=new THREE.Color(0x55524a);
const cam=new THREE.PerspectiveCamera(65,innerWidth/innerHeight,.1,900);
const hemi=new THREE.HemisphereLight(0xc9cfc4,0x3a3328,.6);scene.add(hemi);
const sun=new THREE.DirectionalLight(0xffe2b8,.9);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);
Object.assign(sun.shadow.camera,{left:-80,right:80,top:80,bottom:-80,near:1,far:300});scene.add(sun,sun.target);
const flash=new THREE.SpotLight(0xfff1d0,0,45,.55,.6,1);scene.add(flash,flash.target);
const mc={},mat=c=>mc[c]||(mc[c]=new THREE.MeshLambertMaterial({color:c}));
const BOX=new THREE.BoxGeometry(1,1,1);
const ground=new THREE.Mesh(new THREE.PlaneGeometry(HALF*2+300,HALF*2+300),mat(0x34342f));ground.rotation.x=-Math.PI/2;ground.receiveShadow=true;scene.add(ground);

/* ================= city ================= */
const blds=[],bmap=new Map(),EMPTY=[],sites=[];
const bk=(i,j)=>i*10007+j;
function addCol(b){for(let i=Math.floor((b.x-b.hw-1)/BG);i<=Math.floor((b.x+b.hw+1)/BG);i++)for(let j=Math.floor((b.z-b.hd-1)/BG);j<=Math.floor((b.z+b.hd+1)/BG);j++){const k=bk(i,j);if(!bmap.has(k))bmap.set(k,[]);bmap.get(k).push(b)}blds.push(b)}
const near=(x,z)=>bmap.get(bk(Math.floor(x/BG),Math.floor(z/BG)))||EMPTY;
function solid(x,z,p=0){if(Math.abs(x)>HALF-2||Math.abs(z)>HALF-2)return true;for(const b of near(x,z))if(Math.abs(x-b.x)<b.hw+p&&Math.abs(z-b.z)<b.hd+p)return true;return false}
function los(a,b){const d=dist(a,b),n=Math.ceil(d/1.5);for(let i=1;i<n;i++){const t=i/n;if(solid(a.x+(b.x-a.x)*t,a.z+(b.z-a.z)*t))return false}return true}
const avoid=[{x:0,z:0,r:30}];FL.slice(0,3).forEach(f=>avoid.push({...FAC[f].home,r:32}));
const blocked=(x,z,r)=>avoid.some(a=>Math.hypot(a.x-x,a.z-z)<a.r+r);
const BC=[0x6b6a63,0x5d5a55,0x7a746a,0x585e5f,0x6e6158,0x4f4b46];
const pendingSites=[];
function addB(x,z,w,d,h){const m=new THREE.Mesh(BOX,mat(pick(BC)));m.scale.set(w,h,d);m.position.set(x,h/2,z);m.castShadow=m.receiveShadow=true;scene.add(m);
 if(h>6){const r=new THREE.Mesh(BOX,mat(0x2e2d29));r.scale.set(w*.4,1.6,d*.3);r.position.set(x+R(-w/5,w/5),h+.8,z+R(-d/5,d/5));scene.add(r)}
 const b={x,z,hw:w/2,hd:d/2,m};addCol(b);if(h>4&&Math.random()<.5)pendingSites.push(b)}
const swalk=mat(0x4a4943);
for(let gx=-HALF;gx<HALF;gx+=CELL)for(let gz=-HALF;gz<HALF;gz+=CELL){
 const cx=gx+CELL/2,cz=gz+CELL/2,s=CELL-ROAD;
 const sw=new THREE.Mesh(BOX,swalk);sw.scale.set(s,.12,s);sw.position.set(cx,.06,cz);sw.receiveShadow=true;scene.add(sw);
 if(blocked(cx,cz,s/2)||Math.random()<.14)continue;
 if(Math.random()<.4)addB(cx,cz,s-5,s-5,R(8,42));
 else for(const qx of[-1,1])for(const qz of[-1,1])if(Math.random()<.8)addB(cx+qx*s/4,cz+qz*s/4,s/2-3.5,s/2-3.5,R(5,24));
}
const CARC=[0x6b3b2a,0x55606a,0x7a6a4a,0x3f4a3a,0x6a2e2e];
for(let i=0;i<70;i++){const k=Math.floor(R(1,10))*CELL-HALF,o=R(-HALF+10,HALF-10),v=Math.random()<.5,lane=R(-3,3);
 const x=v?k+lane:o,z=v?o:k+lane;if(blocked(x,z,4)||solid(x,z,3))continue;
 const m=new THREE.Mesh(BOX,mat(CARC[i%5]));const w=v?2:4.3,d=v?4.3:2;m.scale.set(w,1.3,d);m.position.set(x,.65,z);m.castShadow=true;scene.add(m);
 const t=new THREE.Mesh(BOX,mat(0x2a2a28));t.scale.set(v?1.8:2,.7,v?2:1.8);t.position.set(x,1.6,z);scene.add(t);addCol({x,z,hw:w/2,hd:d/2})}
const fireM=new THREE.MeshBasicMaterial({color:0xff9a3c});
FL.slice(0,3).forEach(f=>{const h=FAC[f].home;for(let i=0;i<5;i++){const a=i/5*6.28,t=new THREE.Mesh(new THREE.ConeGeometry(2.2,2.6,4),mat(FAC[f].col));t.position.set(h.x+Math.cos(a)*9,1.3,h.z+Math.sin(a)*9);t.castShadow=true;scene.add(t)}
 const fm=new THREE.Mesh(new THREE.SphereGeometry(.7,8,6),fireM);fm.position.set(h.x,.5,h.z);scene.add(fm)});
function freePt(cx,cz,rad,minR=0){for(let i=0;i<14;i++){const a=R(0,6.283),r=R(minR,rad),x=cx+Math.cos(a)*r,z=cz+Math.sin(a)*r;if(!solid(x,z,1))return{x,z}}return{x:cx,z:cz}}
// loot sites
const STYPES=Object.keys(SITE),STW=STYPES.reduce((s,k)=>s+SITE[k].w,0);
const postG=new THREE.BoxGeometry(.2,2.6,.2),signG=new THREE.BoxGeometry(1,.6,.12),emptyM=mat(0x3a3a36);
for(const b of pendingSites){
 const c=[[b.x,b.z+b.hd+1.6],[b.x,b.z-b.hd-1.6],[b.x+b.hw+1.6,b.z],[b.x-b.hw-1.6,b.z]].find(([x,z])=>!solid(x,z,.7));if(!c)continue;
 let r=Math.random()*STW,t=STYPES[0];for(const k of STYPES){r-=SITE[k].w;if(r<=0){t=k;break}}
 const st=Z();for(const k in SITE[t].s){const [a,bb]=SITE[t].s[k];st[k]=Math.round(R(a,bb))}
 const g=new THREE.Group(),p=new THREE.Mesh(postG,mat(0x444440));p.position.y=1.3;const sg=new THREE.Mesh(signG,mat(SITE[t].col));sg.position.y=2.5;g.add(p,sg);g.position.set(c[0],0,c[1]);scene.add(g);
 b.m.userData.site=sites.length;sites.push({id:sites.length,b,x:c[0],z:c[1],t,stock:st,start:wt(st),claim:0,sign:sg,known:Math.hypot(c[0],c[1])<70})}
const siteLeft=s=>wt(s.stock);
function siteUpdate(s){if(siteLeft(s)<.5)s.sign.material=emptyM}

/* ================= navigation grid + A* ================= */
const GS=2,GN=Math.ceil(HALF*2/GS),NG=new Uint8Array(GN*GN);
for(let i=0;i<GN;i++)for(let j=0;j<GN;j++)NG[i*GN+j]=solid(-HALF+(i+.5)*GS,-HALF+(j+.5)*GS,.8)?1:0;
const gS=new Float32Array(GN*GN),came=new Int32Array(GN*GN),seen=new Uint32Array(GN*GN),closed=new Uint32Array(GN*GN);let gen=0;
const cIdx=(x,z)=>clamp(Math.floor((x+HALF)/GS),0,GN-1)*GN+clamp(Math.floor((z+HALF)/GS),0,GN-1);
const cX=k=>-HALF+(Math.floor(k/GN)+.5)*GS,cZ=k=>-HALF+(k%GN+.5)*GS;
function freeCell(k){if(!NG[k])return k;const i0=Math.floor(k/GN),j0=k%GN;for(let r=1;r<8;r++)for(let di=-r;di<=r;di++)for(let dj=-r;dj<=r;dj++){const i=i0+di,j=j0+dj;if(i<0||j<0||i>=GN||j>=GN)continue;if(!NG[i*GN+j])return i*GN+j}return -1}
function gridLos(ax,az,bx,bz){const d=Math.hypot(bx-ax,bz-az),n=Math.ceil(d/.8);for(let i=1;i<n;i++){const t=i/n;if(NG[cIdx(ax+(bx-ax)*t,az+(bz-az)*t)])return false}return true}
const HP=[],HF=[];
function hpush(k,f){HP.push(k);HF.push(f);let i=HP.length-1;while(i>0){const p=(i-1)>>1;if(HF[p]<=HF[i])break;[HP[p],HP[i]]=[HP[i],HP[p]];[HF[p],HF[i]]=[HF[i],HF[p]];i=p}}
function hpop(){const top=HP[0],lk=HP.pop(),lf=HF.pop();if(HP.length){HP[0]=lk;HF[0]=lf;let i=0;for(;;){const l=i*2+1,r=l+1;let m=i;if(l<HP.length&&HF[l]<HF[m])m=l;if(r<HP.length&&HF[r]<HF[m])m=r;if(m===i)break;[HP[m],HP[i]]=[HP[i],HP[m]];[HF[m],HF[i]]=[HF[i],HF[m]];i=m}}return top}
function astar(sx,sz,tx,tz){gen++;HP.length=HF.length=0;const s=freeCell(cIdx(sx,sz)),t=freeCell(cIdx(tx,tz));if(s<0||t<0)return null;
 const ti=Math.floor(t/GN),tj=t%GN;const h=k=>{const di=Math.abs(Math.floor(k/GN)-ti),dj=Math.abs(k%GN-tj);return Math.max(di,dj)+.414*Math.min(di,dj)};
 seen[s]=gen;gS[s]=0;came[s]=-1;hpush(s,h(s));let n=0;
 while(HP.length&&n<30000){const cur=hpop();if(closed[cur]===gen)continue;closed[cur]=gen;if(cur===t)break;n++;
  const ci=Math.floor(cur/GN),cj=cur%GN;
  for(let di=-1;di<=1;di++)for(let dj=-1;dj<=1;dj++){if(!di&&!dj)continue;const ni=ci+di,nj=cj+dj;if(ni<0||nj<0||ni>=GN||nj>=GN)continue;const k=ni*GN+nj;if(NG[k])continue;
   const dg=di&&dj;if(dg&&(NG[ci*GN+nj]||NG[ni*GN+cj]))continue;const ng=gS[cur]+(dg?1.414:1);
   if(seen[k]!==gen||ng<gS[k]){seen[k]=gen;gS[k]=ng;came[k]=cur;hpush(k,ng+h(k))}}}
 if(closed[t]!==gen)return null;
 const cells=[];for(let k=t;k!==-1;k=came[k])cells.push(k);cells.reverse();
 const pts=[];let ax=sx,az=sz,i=0;
 while(i<cells.length-1){let j=cells.length-1;while(j>i+1&&!gridLos(ax,az,cX(cells[j]),cZ(cells[j])))j--;ax=cX(cells[j]);az=cZ(cells[j]);pts.push({x:ax,z:az});i=j}
 if(gridLos(ax,az,tx,tz))pts.push({x:tx,z:tz});return pts.length?pts:[{x:tx,z:tz}]}

/* ================= entities ================= */
const G={body:new THREE.CylinderGeometry(.36,.44,1.3,8),head:new THREE.SphereGeometry(.3,8,6),gun:new THREE.BoxGeometry(.1,.1,.75),arms:new THREE.BoxGeometry(.75,.14,.7),ring:new THREE.RingGeometry(.7,.86,20),pack:new THREE.BoxGeometry(.6,.6,.35)};
const skin=mat(0xd2a483),zskin=mat(0x8aa06a),gunM=mat(0x1e1e1e);
const ZC=[0x4d5a3f,0x5a4b3e,0x3e4650,0x5c5547,0x473c3c];
let ents=[],sel=[],P=null,uid=0;
function mkMesh(col,zed){const g=new THREE.Group(),b=new THREE.Mesh(G.body,mat(col));b.position.y=.85;b.castShadow=true;g.add(b);
 const h=new THREE.Mesh(G.head,zed?zskin:skin);h.position.y=1.75;g.add(h);
 const x=new THREE.Mesh(zed?G.arms:G.gun,zed?zskin:gunM);if(zed)x.position.set(0,1.25,.4);else x.position.set(.34,1.12,.38);g.add(x);scene.add(g);return g}
function spawn(zed,fac,x,z,o){const e={id:uid++,zed,fac:zed?'z':fac,x,z,hp:zed?60:100,max:zed?60:100,spd:zed?R(2.4,3.3):6.2,cd:0,tT:Math.random()*.3,tgt:null,order:o||null,
 name:zed?'':NAMES[uid%NAMES.length]+' '+'ABCDEFGHJKLMNPRSTVW'[Math.floor(Math.random()*19)]+'.',home:{x,z},face:0,trust:R(-8,8),lx:x,lz:z,unst:0,side:1,hit:0,ph:Math.random()*6,alT:0};
 e.m=mkMesh(zed?ZC[uid%5]:FAC[fac].col,zed);e.m.position.set(x,0,z);ents.push(e);return e}
function setFac(e,f){e.fac=f;e.m.children[0].material=mat(FAC[f].col)}
function initCol(e){e.job='follow';e.home=null;e.base=null;e.inv=e.inv||Z();e.ammo=e.ammo??30;e.amax=40;e.hun=R(55,85);e.thi=R(55,85);e.ene=R(60,95);
 e.trait=e.trait||pick(Object.keys(TRAITS));e.sk=e.sk||{shoot:R(0,2),scav:R(0,2),farm:R(0,2),craft:R(0,2)};e.task=null;e.status='';e.order=null;e.facRef=null;e.sleeping=false;
 if(e.trait==='Tough'&&e.max<140){e.max+=40;e.hp+=40}if(e.trait==='Quick')e.spd*=1.15}
const carryCap=e=>e===P?30:e.trait==='Packmule'?22:15;
function ring(e,on){if(!e.ring){if(!on)return;e.ring=new THREE.Mesh(G.ring,new THREE.MeshBasicMaterial({color:0x7cff6a,side:THREE.DoubleSide}));e.ring.rotation.x=-Math.PI/2;e.ring.position.y=.08;e.m.add(e.ring)}e.ring.visible=on;e.sel=on}
function packVis(e){const w=e.inv?wt(e.inv):0;if(!e.pack){if(w<1)return;e.pack=new THREE.Mesh(G.pack,mat(0x777777));e.pack.position.set(0,1.15,-.42);e.m.add(e.pack)}
 e.pack.visible=w>=1;if(w>=1){let br='scrap',bv=0;for(const r of RES){const v=e.inv[r]*RI[r].w;if(v>bv){bv=v;br=r}}e.pack.material=mat(RI[br].c);e.pack.scale.setScalar(.7+Math.min(1,w/15)*.6)}}
// street crates
const crates=[];const crateM=mat(0x7a5a32),bagM=mat(0x4a5a3a);
function addCrate(x,z,inv){if(x===undefined){const p=freePt(R(-HALF+10,HALF-10),R(-HALF+10,HALF-10),3);x=p.x;z=p.z;inv=Z();inv.food=Math.floor(R(0,3));inv.water=Math.floor(R(0,3));inv.scrap=Math.floor(R(1,5));if(Math.random()<.3)inv.ammo=Math.floor(R(8,20));if(Math.random()<.1)inv.meds=1}
 const m=new THREE.Mesh(BOX,inv.drop?bagM:crateM);m.scale.set(1.1,.8,1.1);m.position.set(x,.4,z);m.castShadow=true;scene.add(m);crates.push({x,z,m,inv})}
for(let i=0;i<60;i++)addCrate();
[[6,4],[-7,6],[3,-9]].forEach(([x,z])=>{const v=Z();v.food=3;v.water=3;v.scrap=4;addCrate(x,z,v)});

/* ================= factions ================= */
function hostile(a,b){if(a.zed||b.zed)return a.zed!==b.zed;if(a.fac===b.fac)return false;
 if(a.fac==='you')return FAC[b.fac].rep<-25;if(b.fac==='you')return FAC[a.fac].rep<-25;return frel(a.fac,b.fac)<-25}
const status=f=>{const r=FAC[f].rep;return r<-25?'Hostile':r<FAC[f].need?'Wary':'Will recruit'};
function adjRep(f,v){if(!FAC[f]||f==='you')return;const s0=status(f);FAC[f].rep=clamp(FAC[f].rep+v,-100,100);const s1=status(f);
 if(s0!==s1)log(s1==='Hostile'?`The ${FAC[f].name} now treat you as an enemy.`:s0==='Hostile'?`The ${FAC[f].name} have lowered their guns.`:s1==='Will recruit'?`The ${FAC[f].name} trust you now. Their people will listen.`:`The ${FAC[f].name} are cooling on you.`,FAC[f].css)}

/* ================= audio ================= */
let AC=null,NB=null;
function initAudio(){try{AC=new(window.AudioContext||window.webkitAudioContext)();NB=AC.createBuffer(1,AC.sampleRate*.25,AC.sampleRate);const d=NB.getChannelData(0);for(let i=0;i<d.length;i++)d[i]=(Math.random()*2-1)*Math.pow(1-i/d.length,3)}catch(e){AC=null}}
function bang(vol){if(!AC||vol<.02||S.speed>2)return;const s=AC.createBufferSource(),f=AC.createBiquadFilter(),g=AC.createGain();s.buffer=NB;f.type='lowpass';f.frequency.value=1400+vol*1800;g.gain.value=vol*.5;s.connect(f).connect(g).connect(AC.destination);s.start()}

/* ================= bases ================= */
const bases=[];let bid=0;
const brad=b=>9+b.lvl*2;
const SLOT_R=6.2;
const wallN=b=>10+b.lvl*5,wallMax=b=>60+40*b.lvl;
const segOf=(b,x,z)=>{let a=Math.atan2(z-b.z,x-b.x);if(a<0)a+=6.283;return Math.min(wallN(b)-1,Math.floor(a/6.283*wallN(b)))};
function wallVis(b,i){const m=b.wallM&&b.wallM[i];if(!m)return;const f=b.wall[i]/wallMax(b),wh=1+b.lvl*.35;m.visible=f>0;m.scale.y=wh*Math.max(.15,f);m.position.y=m.scale.y/2}
const slotsOf=b=>2+b.lvl*2;
const built=(b,t)=>b.fac.filter(f=>f.t===t&&f.built);
const bedsOf=b=>3+6*built(b,'beds').length;
const capOf=(b,r)=>(r==='ammo'?300:60)+built(b,'storage').length*(r==='ammo'?800:80);
const residents=b=>ents.filter(e=>!e.dead&&e.fac==='you'&&e.home===b);
const colony=()=>ents.filter(e=>!e.dead&&e.fac==='you');
const totalBeds=()=>bases.reduce((s,b)=>s+bedsOf(b),0);
const recruitCap=()=>4+totalBeds();
function baseAt(e){if(e.home&&dist(e,e.home)<brad(e.home))return e.home;for(const b of bases)if(dist(e,b)<brad(b))return b;return null}
function buildBase(b){if(b.g)scene.remove(b.g);const g=new THREE.Group();b.g=g;g.position.set(b.x,0,b.z);
 const disc=new THREE.Mesh(new THREE.CircleGeometry(brad(b),36),new THREE.MeshBasicMaterial({color:0x6fd36a,transparent:true,opacity:.07,depthWrite:false}));disc.rotation.x=-Math.PI/2;disc.position.y=.15;g.add(disc);
 const pole=new THREE.Mesh(BOX,mat(0x777066));pole.scale.set(.2,6,.2);pole.position.y=3;g.add(pole);
 const fl=new THREE.Mesh(BOX,mat(0x6fd36a));fl.scale.set(.1,1.2,2);fl.position.set(0,5.3,1);g.add(fl);
 const n=wallN(b),r=brad(b),wh=1+b.lvl*.35;if(!b.wall||b.wall.length!==n)b.wall=Array(n).fill(wallMax(b));b.wallM=[];for(let i=0;i<n;i++){const a=(i+.5)/n*6.283,m=new THREE.Mesh(BOX,mat(i%2?0x5b5246:0x6b5f4e));const f=b.wall[i]/wallMax(b);m.visible=f>0;m.scale.set(r*6.283/n*.95,wh*Math.max(.15,f),.5);m.position.set(Math.cos(a)*r,m.scale.y/2,Math.sin(a)*r);m.rotation.y=-a+Math.PI/2;m.castShadow=true;g.add(m);b.wallM.push(m)}
 for(const f of b.fac){const m=new THREE.Mesh(BOX,f.built?mat(FT[f.t].col):new THREE.MeshLambertMaterial({color:FT[f.t].col,transparent:true,opacity:.35}));const h=f.t==='tower'?6:f.t==='beds'?1.8:1.4;
  m.scale.set(2.4,f.built?h:.4+h*(f.prog/FT[f.t].work),2.4);m.position.set(f.x-b.x,m.scale.y/2,f.z-b.z);m.castShadow=true;g.add(m)}
 for(let i=0;i<2;i++){const t=new THREE.Mesh(new THREE.ConeGeometry(1.3,1.9,4),mat(0x5f7a4a));t.position.set(i?-2.4:2.4,.95,-2.2);g.add(t)}
 scene.add(g)}
function newBase(x,z){const b={id:bid++,name:BNAMES[bases.length],x,z,lvl:1,stock:Z(),tgt:Z(),man:Z(),auto:{food:true,water:true,scrap:true,ammo:true,meds:true},lock:{food:false,water:false,scrap:false,ammo:false,meds:false},
 reserved:Z(),inbound:Z(),rate:Z(),prev:Z(),fac:[],pri:1,scavPri:'any',recipe:'ammo',morale:60,deaths:0,alerts:[]};bases.push(b);buildBase(b);return b}
function foundBase(){if(bases.length>=5)return log('Five bases is the most one colony can hold.');if(P.inv.scrap<10)return log('A base needs 10 scrap in your pack. Search crates and buildings.');
 if(bases.some(b=>dist(b,P)<45))return log('Too close to another base. Spread out.');if(solid(P.x,P.z,4)||[0,1,2,3,4,5,6,7].filter(i=>solid(P.x+Math.cos(i*.785)*7,P.z+Math.sin(i*.785)*7,1)).length>3)return log('Too cramped here. Find open ground: an empty lot or a crossroads.');
 P.inv.scrap-=10;const b=newBase(P.x,P.z);log(`Founded the ${b.name}. Your pack gets unloaded into its stockpile when you walk in.`,'#6fd36a');
 colony().forEach(e=>{if(!e.home&&e!==P)e.home=b});if(!P.home)P.home=b;P.inside=null}
function placeFac(b,t){if(b.fac.length>=slotsOf(b))return log(`The ${b.name} has no free building slots. Upgrade its walls.`);
 const used=new Set(b.fac.map(f=>f.slot));let s=0;while(s<12&&(used.has(s)||solid(b.x+Math.cos(s/12*6.283+.26)*SLOT_R,b.z+Math.sin(s/12*6.283+.26)*SLOT_R,1.6)))s++;if(s>=12)return log(`No clear ground left inside the ${b.name}.`);const a=s/12*6.283+.26;
 b.fac.push({t,slot:s,x:b.x+Math.cos(a)*SLOT_R,z:b.z+Math.sin(a)*SLOT_R,built:false,prog:0,paid:0,wk:0});buildBase(b);log(`${FT[t].n} planned at the ${b.name}. Builders need ${FT[t].cost} scrap there.`)}
function computeTargets(b){const res=residents(b),n=res.length,g=res.filter(e=>e.job==='guard').length;
 const site=b.fac.filter(f=>!f.built).reduce((s,f)=>s+facCost(f)-f.paid,0);
 const auto={food:Math.ceil(n*4+4),water:Math.ceil(n*5+4),scrap:Math.ceil(site+(built(b,'workshop').length?20:6)+(b.wall?b.wall.reduce((s,h)=>s+(wallMax(b)-h)/20,0):0)),ammo:20+g*40+n*10,meds:Math.ceil(3+n*.4)};
 for(const r of RES)b.tgt[r]=Math.min(capOf(b,r),b.auto[r]?auto[r]:b.man[r])}
// site cost on placed facility
const facCost=f=>FT[f.t].cost;

/* ================= combat ================= */
const trc=[];const tM={};
function tracer(a,b,col){const g=new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(a.x,1.2,a.z),new THREE.Vector3(b.x,1.15,b.z)]);
 const l=new THREE.Line(g,tM[col]||(tM[col]=new THREE.LineBasicMaterial({color:col})));scene.add(l);trc.push({l,t:.07})}
function alertZ(e){if(S.clock<e.alT)return;e.alT=S.clock+.8;for(const z of ents)if(z.zed&&!z.dead&&!z.tgt&&Math.abs(z.x-e.x)<30&&Math.abs(z.z-e.z)<30)z.raid={x:e.x+R(-4,4),z:e.z+R(-4,4)}}
function fire(a,t,dmg,acc){tracer(a,t,a.fac==='you'?0xfff0b0:0xffb080);bang(Math.max(0,1-dist(a,P)/50)*.5);if(a.fac==='you')alertZ(a);if(Math.random()<acc)hurt(t,dmg,a)}
function hurt(t,dmg,src){if(t.dead)return;t.hp-=dmg;t.hit=.15;if(t===P)S.flash=.5;if(t.sleeping)t.sleeping=false;
 if(src&&src.fac==='you'&&!t.zed&&t.fac!=='you'){adjRep(t.fac,-4);t.trust-=10;t.tgt=src}
 if(t.hp<=0)kill(t,src)}
function cancelTask(e){const t=e.task;if(!t)return;
 if(t.k==='haul'){if(t.st==='to'){t.fr.reserved[t.r]-=t.amt}t.to.inbound[t.r]-=t.amt}
 if(t.k==='scav'&&t.s&&t.st!=='back')t.s.claim=Math.max(0,t.s.claim-1);e.task=null}
function kill(t,src){t.dead=true;scene.remove(t.m);if(t.sel){ring(t,false);sel=sel.filter(x=>x!==t)}
 if(t.zed){S.kills++;if(src&&src.fac==='you'){
   const v=t.tgt;if(v&&!v.dead&&!v.zed&&v.fac!=='you'&&dist(v,t)<5){v.trust+=12;if(Math.random()<.5)log(`${v.name} (${FAC[v.fac].name}) saw you save them.`,FAC[v.fac].css)}
   const seen=new Set();for(const o of ents)if(!o.dead&&!o.zed&&o.fac!=='you'&&dist(o,t)<25)seen.add(o.fac);seen.forEach(f=>adjRep(f,1.2))}}
 else if(t.fac==='you'){cancelTask(t);if(t.home)t.home.deaths++;if(t.inv&&wt(t.inv)>=1){const v={...t.inv,drop:1};addCrate(t.x,t.z,v)}
   if(t!==P)log(`${t.name} was killed${t.home?' ('+t.home.name+')':''}.${t.inv&&wt(t.inv)>=1?' Their pack is on the ground.':''}`,'#e0573f')}
 else if(src&&src.fac==='you'){log(`You killed ${t.name} of the ${FAC[t.fac].name}.`,FAC[t.fac].css);adjRep(t.fac,-20);
   for(const f of FL)if(f!==t.fac){const r=frel(f,t.fac);if(r>0)adjRep(f,-8);else if(r<-25)adjRep(f,6)}}
 if(t===P)playerDown()}
function playerDown(){const col=colony().filter(e=>e!==P);
 if(col.length){col.sort((a,b)=>dist(a,P)-dist(b,P));const n=col[0];log(`You fell. You carry on as ${n.name}.`,'#e0573f');possess(n)}
 else{let p=null;for(let i=0;i<60&&!p;i++){const q=i<20&&bases.length?freePt(pick(bases).x,pick(bases).z,8):freePt(R(-HALF+20,HALF-20),R(-HALF+20,HALF-20),5);if(!ents.some(z=>z.zed&&!z.dead&&dist(z,q)<40))p=q}p=p||{x:0,z:0};P=spawn(false,'you',p.x,p.z);P.name='You';initCol(P);P.trait='Tough';P.home=bases[0]||null;P.inv.food=2;P.inv.water=2;P.ammo=20;P.amax=150;P.hp=P.max;log('You blacked out... and came to somewhere quiet, with nothing but a few rounds.','#e0573f')}}
function possess(n){if(P&&!P.dead){P.m.visible=true;P.order=null;P.sleeping=false}cancelTask(n);n.oq=[];n.crew=true;P=n;P.amax=Math.max(P.amax,150);n.order=S.mode==='rts'?{t:'hold',x:n.x,z:n.z}:null;n.sleeping=false}
function findTgt(e,night){const r=e.zed?(night?32:20):e.rng||RNG+2;let best=null,bd=r*r;
 for(const o of ents){if(o.dead||o===e)continue;const dx=o.x-e.x,dz=o.z-e.z,d=dx*dx+dz*dz;if(d<bd&&hostile(e,o)&&(e.zed||los(e,o))){best=o;bd=d}}return best}

/* ================= UI helpers ================= */
const LOGALL=[];function log(s,c){LOGALL.push(`[${S.day}.${Math.floor(S.time*100)}] ${s}`);const d=document.createElement('div');d.textContent=s;if(c)d.style.color=c;$('log').prepend(d);while($('log').children.length>6)$('log').lastChild.remove();setTimeout(()=>d.classList.add('old'),9000)}
function lockMouse(){try{const p=cvs.requestPointerLock();if(p&&p.catch)p.catch(()=>{S.lockFail=true})}catch(e){S.lockFail=true}}
const locked=()=>document.pointerLockElement===cvs;
const unlock=()=>{if(document.exitPointerLock&&locked())document.exitPointerLock()};
document.addEventListener('pointerlockerror',()=>S.lockFail=true);

/* ================= movement ================= */
let DT=0,NIGHT=false,SLEEPT=false;
function moveTo(e,x,z,sp){let dx=x-e.x,dz=z-e.z;const d=Math.hypot(dx,dz);if(d<.08)return;dx/=d;dz/=d;
 if(e.unst>0){const a=1.2*e.side,c=Math.cos(a),s=Math.sin(a);[dx,dz]=[dx*c-dz*s,dx*s+dz*c]}
 const st=Math.min(d,sp*DT);e.x+=dx*st;e.z+=dz*st;e.face=Math.atan2(dx,dz);e.mv=1;e.want=true}
function nav(e,x,z,sp){const d=Math.hypot(x-e.x,z-e.z);
 if(d<9||(d<30&&los(e,{x,z}))){e.path=null;return moveTo(e,x,z,sp)}
 if(!e.path||Math.hypot(e.pd.x-x,e.pd.z-z)>4||e.repath){if(S.pathBudget>0){S.pathBudget--;e.repath=false;e.path=astar(e.x,e.z,x,z)||[{x,z}];e.pi=0;e.pd={x,z}}else return moveTo(e,x,z,sp)}
 let w=e.path[e.pi];while(w&&e.pi<e.path.length-1&&Math.hypot(w.x-e.x,w.z-e.z)<1.3){e.pi++;w=e.path[e.pi]}
 moveTo(e,w.x,w.z,sp)}
function wgoal(e,cx,cz,rad){if(e.wait>0){e.wait-=DT;return null}
 if(!e.wp||dist(e,e.wp)<1.2){if(e.wp){e.wp=null;e.wait=R(1,5);return null}e.wp=freePt(cx,cz,rad)}return e.wp}

/* ================= colonist economy ================= */
const eff=e=>clamp(Math.min(e.hun,e.thi,e.ene)/35,.3,1)*(.6+.4*((e.home?e.home.morale:60)/100))*(e.hp<e.max*.5?.7:1);
function addStock(b,r,v){const room=capOf(b,r)-b.stock[r];const a=Math.min(v,Math.max(0,room));b.stock[r]+=a;return a}
function deposit(e,b){let moved=0;for(const r of RES){if(e.inv[r]<=0)continue;const a=addStock(b,r,e.inv[r]);e.inv[r]-=a;moved+=a*RI[r].w}return moved}
function takeInto(e,src,order){const cap=carryCap(e);let got=0;
 for(const r of order){if(src[r]<=0)continue;if(e===P&&r==='ammo'){const a=Math.min(src.ammo,P.amax-P.ammo);P.ammo+=a;src.ammo-=a;got+=a*RI.ammo.w}
  const room=(cap-wt(e.inv))/RI[r].w;const a=Math.min(src[r],Math.floor(room+1e-6));if(a<=0)continue;src[r]-=a;e.inv[r]+=a;got+=a*RI[r].w}return got}
function needs(e,dt){const k=dt/DAYLEN;
 e.hun-=70*k*(e.trait==='Light eater'?.6:1)*(e.sleeping?.5:1);e.thi-=100*k*(e.sleeping?.5:1);
 if(e.sleeping)e.ene+=(e.bed?300:150)*k;else e.ene-=75*k*(e.trait==='Insomniac'?.6:1);
 e.hun=clamp(e.hun,0,100);e.thi=clamp(e.thi,0,100);e.ene=clamp(e.ene,0,100);
 const b=baseAt(e);
 if(e.hun<55){if(b&&b.stock.food>=1){b.stock.food--;e.hun+=45;S.today.eaten++}else if(e.inv.food>=1&&!(e.task&&e.task.k==='haul'&&e.task.r==='food')){e.inv.food--;e.hun+=45;S.today.eaten++}}
 if(e.thi<55){if(b&&b.stock.water>=1){b.stock.water--;e.thi+=45;S.today.drunk++}else if(e.inv.water>=1&&!(e.task&&e.task.k==='haul'&&e.task.r==='water')){e.inv.water--;e.thi+=45;S.today.drunk++}}
 if(e.hun<=0||e.thi<=0)hurt(e,dt*.35,null);
 if(e!==P)e.amax=e.order?40:{guard:60,scav:30,haul:30,follow:40}[e.job]||10;
 if(b){if(e.ammo<e.amax&&b.stock.ammo>=1){const a=Math.min(e.amax-e.ammo,Math.floor(b.stock.ammo));e.ammo+=a;b.stock.ammo-=a}
  e.hp=Math.min(e.max,e.hp+dt*(b.medic?6:1));if(b.medic&&e.hp<e.max){b.medUse+=dt*6}
  if(e===P){if(P.inside!==b){P.inside=b;const keep={food:Math.min(P.inv.food,3),water:Math.min(P.inv.water,3),meds:Math.min(P.inv.meds,2)};
    for(const r in keep)P.inv[r]-=keep[r];const m=deposit(P,b);for(const r in keep)P.inv[r]+=keep[r];if(m>=1)log(`Unloaded your pack into the ${b.name} stockpile.`,'#6fd36a')}}
  else if(b===e.home&&!(e.task&&e.task.k==='haul'))deposit(e,b)}
 else{if(e===P)P.inside=null;e.hp=Math.min(e.max,e.hp+dt*.15)}
 if(e===P&&e.hp<e.max*.4&&P.inv.meds>=1&&S.clock>(P.medT||0)){P.inv.meds--;P.hp=Math.min(P.max,P.hp+40);P.medT=S.clock+3;log('You patched yourself up (1 meds).')}}
function assignFac(e,b,type){if(e.facRef&&e.facRef.built&&e.facRef.t===type&&b.fac.includes(e.facRef))return e.facRef;e.facRef=null;
 for(const f of b.fac)if(f.t===type&&f.built&&f.wk<FT[type].slots){f.wk++;e.facRef=f;return f}return null}
function work(e,b,job,dt){const k=dt/DAYLEN*eff(e);
 if(job==='farm'){const m=(1+e.sk.farm*.08)*(e.trait==='Green thumb'?1.4:1),wn=1.5*k;const wet=b.stock.water>=wn;if(wet)b.stock.water-=wn;
  const g=addStock(b,'food',5*k*m*(wet?1:.4));S.today.grown+=g;e.sk.farm+=k*.5;e.status=wet?`Farming the garden`:`Farming, no water: crops wilting`}
 else if(job==='water'){const g=addStock(b,'water',8*k);S.today.water+=g;e.status='Collecting water'}
 else if(job==='craft'){const m=(1+e.sk.craft*.08)*(e.trait==='Tinkerer'?1.4:1);e.sk.craft+=k*.5;
  if(b.recipe==='ammo'){const s=10*k*m;if(b.stock.scrap>=s&&b.stock.ammo<capOf(b,'ammo')){b.stock.scrap-=s;addStock(b,'ammo',s*8);S.today.crafted+=s*8;e.status='Crafting ammo'}else e.status=b.stock.scrap<s?'Crafting: out of scrap':'Crafting: ammo storage full'}
  else{const s=2*k*m;if(b.stock.scrap>=s*2&&b.stock.water>=s){b.stock.scrap-=s*2;b.stock.water-=s;addStock(b,'meds',s);S.today.crafted+=s;e.status='Making meds'}else e.status='Making meds: needs scrap and water'}}
 else if(job==='medic'){b.medic=true;e.status=b.medUse>0?'Treating the wounded':'Medic on call'}}
const bedPos=(e,b)=>{const p={x:b.x+Math.cos(e.id*2.4)*(2+e.id%4),z:b.z+Math.sin(e.id*2.4)*(2+e.id%4)};return solid(p.x,p.z,.6)?freePt(b.x,b.z,6):p};
const busyTrip=e=>e.task&&((e.task.k==='haul'&&e.task.st==='go')||(e.task.k==='scav'&&e.task.st!=='out'));
function pickHaul(e){let best=null,bs=0;const cap=carryCap(e);
 for(const to of bases)for(const r of RES){const need=to.tgt[r]-to.stock[r]-to.inbound[r];if(need<(r==='ammo'?10:1))continue;const urg=(need/(to.tgt[r]+1)+.2)*to.pri;
  for(const fr of bases){if(fr===to||fr.lock[r])continue;const sur=fr.stock[r]-fr.tgt[r]-fr.reserved[r];if(sur<(r==='ammo'?10:1))continue;
   const amt=Math.floor(Math.min(need,sur,cap/RI[r].w));if(amt<Math.min(r==='ammo'?20:4,need))continue;const sc=urg*amt*RI[r].w/(dist(e,fr)+dist(fr,to)+30);if(sc>bs){bs=sc;best={k:'haul',st:'to',fr,to,r,amt}}}}
 if(best){best.fr.reserved[best.r]+=best.amt;best.to.inbound[best.r]+=best.amt}return best}
function pickSite(e,b){let best=null,bs=0;const pri=b.scavPri;
 for(const s of sites){const left=siteLeft(s);if(left<.5)continue;const d=dist(s,b);if(d>170)continue;
  const val=pri==='any'?left:s.stock[pri]*RI[pri].w*3+left*.15;if(val<.5)continue;const sc=Math.min(val,15)/(d+25)/(1+s.claim*.7);if(sc>bs){bs=sc;best=s}}return best}
function endLoot(e){if(e===P)e.order={t:'hold',x:e.x,z:e.z};else e.order=null}
function lootOrder(e,o,Rr){Rr.chase=false;const s=o.s,nm=SITE[s.t].n;
 if(!o.st){if(siteLeft(s)<.5){o.st='next'}else{Rr.g=s;e.status=`Going to loot the ${nm} (your order)`;if(dist(e,s)<1.8){o.st='search';o.tm=4}}}
 if(o.st==='search'){o.tm-=DT*eff(e);e.status=`Searching the ${nm}, room by room`;if(o.tm<=0){const got=takeInto(e,s.stock,['meds','ammo','food','water','scrap']);siteUpdate(s);s.known=true;S.today.looted+=got;e.sk.scav+=.05;
   if(e===P&&S.mode==='rts')log(`${P.name} searched the ${nm}: ${Math.round(got)} worth. Pack ${Math.round(wt(P.inv))}/${carryCap(P)}.`);o.st='next'}}
 if(o.st==='next'){const q=e.oq||[];while(q.length&&siteLeft(q[0])<.5)q.shift();
   if(q.length&&wt(e.inv)<carryCap(e)*.85){e.order={t:'loot',s:q.shift()};return}
   e.oq=[];if(e.home&&wt(e.inv)>=1){o.st='home'}else{endLoot(e);return}}
 if(o.st==='home'){Rr.g=e.home;e.status=`Hauling loot home to ${e.home.name}`;if(dist(e,e.home)<brad(e.home)-1){deposit(e,e.home);endLoot(e)}}}
function colGoal(e){const b=e.home,o=e.order,Rr={g:null,chase:true,anc:b||P,leash:25,spm:1};
 if(o){switch(o.t){
  case'move':Rr.g=o;Rr.chase=false;if(dist(e,o)<1)e.order={t:'hold',x:o.x,z:o.z};e.status='Moving (your order)';break;
  case'hold':if(dist(e,o)>1.5)Rr.g=o;Rr.anc=o;Rr.leash=10;e.status='Holding position (your order)';break;
  case'attack':if(o.tg.dead)e.order={t:'hold',x:e.x,z:e.z};else{e.tgt=o.tg;if(dist(e,o.tg)>RNG*.8||!los(e,o.tg))Rr.g=o.tg}Rr.chase=false;e.status='Attacking (your order)';break;
  case'loot':lootOrder(e,o,Rr);break}
  e.sleeping=false;return Rr}
 const job=e.job;
 if(job==='follow'||!b){e.sleeping=false;const a=(e.slot||0)*2.4,r=2.6+Math.sqrt(e.slot||0)*1.35,gx=P.x+Math.cos(a)*r,gz=P.z+Math.sin(a)*r;
  if(e===P){Rr.g=null;return Rr}
  if(Math.hypot(gx-e.x,gz-e.z)>1.2)Rr.g={x:gx,z:gz};if(dist(e,P)>9)Rr.spm=1.45;Rr.anc=P;Rr.leash=14;e.status=b?'Following you':'Following you (no base yet)';return Rr}
 // sleep
 const night=SLEEPT&&job!=='guard'&&!busyTrip(e),tired=e.ene<10&&!busyTrip(e);
 const threat=e.tgt&&dist(e,e.tgt)<10;
 if(!threat&&(night||tired||(e.sleeping&&e.ene<95&&(SLEEPT||job==='guard')))){if(e.sleeping){Rr.chase=false;e.status=e.bed?'Asleep in a bunk':'Asleep on the floor (no bed)';return Rr}
  if(e.task)cancelTask(e);const p=bedPos(e,b);if(dist(e,p)>1.5){Rr.g=p;Rr.chase=false;e.status='Heading to bed';return Rr}
  e.sleeping=true;return Rr}
 e.sleeping=false;
 const st=STATION[job];
 if(st){Rr.chase=false;Rr.anc=b;const f=assignFac(e,b,st);
  if(!f){e.status=built(b,st).length?`Every ${FT[st].n} at ${b.name} is fully staffed`:`No ${FT[st].n} at ${b.name}: build one`;Rr.g=wgoal(e,b.x,b.z,5);return Rr}
  const p={x:f.x+Math.cos(e.id)*1.6,z:f.z+Math.sin(e.id)*1.6};if(dist(e,p)>1.2){Rr.g=p;e.status=`Walking to the ${FT[st].n}`}else work(e,b,job,DT);return Rr}
 const site=b.fac.find(f=>!f.built);
 const dmg=(job==='build'||job==='idle')&&!site&&b.wall?b.wall.findIndex(h=>h<wallMax(b)):-1;
 if(dmg>=0&&!(e.tgt&&dist(e,e.tgt)<8)){Rr.anc=b;Rr.chase=false;const a=(dmg+.5)/wallN(b)*6.283,r=brad(b)-1.2,p={x:b.x+Math.cos(a)*r,z:b.z+Math.sin(a)*r};
  if(dist(e,p)>1.4){Rr.g=p;e.status='Going to repair the wall';return Rr}
  const amt=Math.min(wallMax(b)-b.wall[dmg],DT*12*eff(e)),cost=amt/20;if(b.stock.scrap>=cost){b.stock.scrap-=cost;b.wall[dmg]+=amt;wallVis(b,dmg);e.status='Repairing the wall'}else e.status='Wall repairs: out of scrap';return Rr}
 if(job==='build'||(job==='idle'&&site)){Rr.anc=b;if(!site){e.status='Builder: nothing to build';Rr.g=wgoal(e,b.x,b.z,5);return Rr}
  Rr.chase=false;const p={x:site.x+Math.cos(e.id)*1.7,z:site.z+Math.sin(e.id)*1.7};if(dist(e,p)>1.2){Rr.g=p;e.status=`Going to build the ${FT[site.t].n}`;return Rr}
  if(site.paid<facCost(site)){const pay=Math.min(b.stock.scrap,facCost(site)-site.paid,DT*4);b.stock.scrap-=pay;site.paid+=pay;e.status=pay>0?`Hauling scrap into the ${FT[site.t].n}`:`Waiting for ${Math.ceil(facCost(site)-site.paid)} scrap`;
   if(pay<=0)return Rr}
  const lim=FT[site.t].work*(site.paid/facCost(site));if(site.prog<lim){site.prog=Math.min(lim,site.prog+DT*eff(e)*(job==='build'?1:.6));e.status=`Building the ${FT[site.t].n} (${Math.round(site.prog/FT[site.t].work*100)}%)`}
  if(site.prog>=FT[site.t].work-1e-6){site.built=true;S.today.built++;buildBase(b);log(`The ${FT[site.t].n} at the ${b.name} is finished.`,'#6fd36a')}else if(Math.random()<DT)buildBase(b);return Rr}
 if(job==='guard'){Rr.g=wgoal(e,b.x,b.z,brad(b)-2);Rr.anc=b;Rr.leash=brad(b)+14;e.status=e.ammo>0?'Guarding the walls':'Guarding with no ammo';return Rr}
 if(job==='scav'){Rr.chase=false;let t=e.task;
  if(t&&t.k!=='scav'){cancelTask(e);t=null}
  if(!t){if(wt(e.inv)>=1){Rr.g=b;e.status='Bringing loot home';if(dist(e,b)<brad(b)-1)deposit(e,b);return Rr}
   if(SLEEPT){Rr.g=wgoal(e,b.x,b.z,5);e.status='Waiting for daylight';return Rr}
   if(b.siege>2){Rr.g=wgoal(e,b.x,b.z,5);Rr.chase=true;e.status=`Staying in: ${b.siege} dead at the gates`;return Rr}
   const s=pickSite(e,b);if(!s){e.status='No loot left within reach';Rr.g=wgoal(e,b.x,b.z,5);return Rr}s.claim++;e.task=t={k:'scav',st:'out',s}}
  if(e.hp<e.max*.35&&t.st==='out'){t.s.claim=Math.max(0,t.s.claim-1);t.st='back'}
  if(t.st==='out'){Rr.g=t.s;e.status=`Heading to a ${SITE[t.s.t].n} to scavenge`;if(dist(e,t.s)<1.8){t.st='loot';t.tm=4}}
  else if(t.st==='loot'){t.tm-=DT*eff(e);e.status=`Searching the ${SITE[t.s.t].n}`;if(t.tm<=0){t.s.claim=Math.max(0,t.s.claim-1);
    const pri=b.scavPri,ord=pri==='any'?['meds','ammo','food','water','scrap']:[pri,'meds','ammo','food','water','scrap'];const got=takeInto(e,t.s.stock,ord);
    if(e.trait==='Hoarder')for(const r of RES)e.inv[r]=Math.floor(e.inv[r]*1.3);S.today.looted+=got;siteUpdate(t.s);t.s.known=true;e.sk.scav+=.05;t.st='back'}}
  else{Rr.g=b;e.status='Carrying loot home';if(dist(e,b)<brad(b)-1){deposit(e,b);e.task=null}}
  return Rr}
 if(job==='haul'){Rr.chase=false;let t=e.task;
  if(t&&t.k!=='haul'){cancelTask(e);t=null}
  if(!t){if(SLEEPT){Rr.g=wgoal(e,b.x,b.z,5);e.status='Off shift for the night';return Rr}
   if(b.siege>2){Rr.g=wgoal(e,b.x,b.z,5);Rr.chase=true;e.status=`Staying in: ${b.siege} dead at the gates`;return Rr}
   if(S.clock>(e.hT||0)){e.hT=S.clock+R(1.5,3);e.task=t=pickHaul(e)}
   if(!t){Rr.g=wgoal(e,b.x,b.z,6);e.status='Waiting for supply orders';return Rr}}
  if(t.st==='to'){Rr.g=t.fr;e.status=`Going to ${t.fr.name} to pick up ${t.amt} ${RI[t.r].n.toLowerCase()}`;
   if(dist(e,t.fr)<3){const a=Math.min(t.amt,Math.floor(t.fr.stock[t.r]));t.fr.reserved[t.r]-=t.amt;t.fr.stock[t.r]-=a;e.inv[t.r]+=a;t.got=a;t.st='go';if(a<=0){t.to.inbound[t.r]-=t.amt;e.task=null}}}
  else{Rr.g=t.to;e.status=`Hauling ${t.got} ${RI[t.r].n.toLowerCase()} to ${t.to.name}`;
   if(dist(e,t.to)<3){const a=addStock(t.to,t.r,Math.min(t.got,e.inv[t.r]));e.inv[t.r]-=a;t.to.inbound[t.r]-=t.amt;S.today.hauled+=a*RI[t.r].w;e.task=null}}
  return Rr}
 // idle
 Rr.g=wgoal(e,b.x,b.z,6);Rr.anc=b;e.status='Idle';return Rr}

/* ================= AI ================= */
function zAI(e){const t=e.tgt,sp=e.spd*(NIGHT?1.3:1);
 if(e.blk&&(t||e.raid)&&e.cd<=0){const {b,i}=e.blk;e.cd=1.1;b.wall[i]-=9;wallVis(b,i);e.face=Math.atan2(b.x-e.x,b.z-e.z);if(b.wall[i]<=0){b.wall[i]=0;wallVis(b,i);if(S.clock>(b.brT||0)){b.brT=S.clock+20;log(`The ${b.name} wall has been breached!`,'#e0573f')}}return}
 if(t){const d=dist(e,t);if(d<1.5){e.face=Math.atan2(t.x-e.x,t.z-e.z);if(e.cd<=0){e.cd=1.1;hurt(t,9,e)}}else moveTo(e,t.x,t.z,sp)}
 else if(e.raid){if(e.horde)nav(e,e.raid.x,e.raid.z,sp);else moveTo(e,e.raid.x,e.raid.z,sp);if(dist(e,e.raid)<5)e.raid=null}
 else{const g=wgoal(e,e.home.x,e.home.z,35);if(g)moveTo(e,g.x,g.z,sp*.45)}}
function hAI(e){const t=e.tgt,d=t?dist(e,t):0,you=e.fac==='you';
 if(you){const b=baseAt(e);e.rng=RNG+(b&&built(b,'tower').length?7:0)}
 if(t&&!e.sleeping&&e.cd<=0){
  const crowd=you&&t.zed&&d<1.9?ents.filter(z=>z.zed&&!z.dead&&Math.abs(z.x-e.x)<4&&Math.abs(z.z-e.z)<4).length:9;
  if(you&&(e.ammo<=0||crowd<=1)){if(d<1.9){e.cd=.9;hurt(t,22,e)}}
  else if(d<(you&&e.job!=='guard'&&!e.order?Math.min(14,e.rng||RNG):(e.rng||RNG))){e.cd=R(.75,1.15);if(you){e.ammo--;e.sk.shoot+=.01}const acc=you?.6+Math.min(e.sk.shoot,5)*.04+(e.trait==='Sharpshooter'?.15:0):e.fac==='reavers'?.5:.62;fire(e,t,you?24:e.fac==='reavers'?12:16,acc)}}
 let g=null,sp=e.spd,chase=true,anc=e.home,leash=30,o=e.order;
 if(you){const r=colGoal(e);g=r.g;chase=r.chase;anc=r.anc;leash=r.leash;sp*=r.spm}
 else{if(o&&o.until&&S.clock>o.until)o=e.order=null;
  switch(o&&o.t){
   case'raid':g=o;leash=99;anc=e;if(dist(e,o)<4){if(o.b&&!e.stole){e.stole=1;const df=colony().some(c=>dist(c,o.b)<brad(o.b)+4);
     if(!df){const take=Z();for(const r of RES){take[r]=Math.floor(o.b.stock[r]*.3);o.b.stock[r]-=take[r]}log(`Reavers looted the undefended ${o.b.name}: ${RES.filter(r=>take[r]).map(r=>take[r]+' '+r).join(', ')||'nothing worth taking'}.`,'#e0573f')}}
    e.order={t:'hold',x:o.x,z:o.z,until:S.clock+45}}break;
   case'hold':if(dist(e,o)>1.5)g=o;anc=o;leash=12;break;
   case'wander':g=wgoal(e,e.home.x,e.home.z,o.r);break;
   default:g=wgoal(e,e.home.x,e.home.z,14)}}
 if(t&&chase&&anc&&dist(t,anc)<leash+RNG){if(d>RNG*.8&&!(you&&e.ammo<=0&&d>12))g={x:t.x,z:t.z};if(t.zed&&d<2.6&&!(you&&(e.ammo<=0||ents.filter(z=>z.zed&&!z.dead&&Math.abs(z.x-e.x)<4&&Math.abs(z.z-e.z)<4).length<=1)))g={x:e.x+(e.x-t.x)/d*3,z:e.z+(e.z-t.z)/d*3}}
 if(g&&!e.sleeping)nav(e,g.x,g.z,sp);if(t&&!e.sleeping)e.face=Math.atan2(t.x-e.x,t.z-e.z)}

/* ================= world sim ================= */
function spawnZ(cx,cz,minR,maxR){const p=freePt(cx,cz,maxR,minR);if(Math.hypot(p.x-cx,p.z-cz)<minR*.8)return null;return spawn(true,'z',p.x,p.z)}
function spawner(dt,cnt){S.spT-=dt;if(S.spT>0)return;S.spT=1;
 const want=Math.min(170,45+S.day*10+cnt.you);for(let i=0;i<3&&cnt.z<want;i++,cnt.z++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(dist(p,P)>60&&!bases.some(b=>dist(b,p)<40))spawn(true,'z',p.x,p.z)}
 if((cnt.drifters||0)<Math.min(40,8+S.day*2)){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(dist(p,P)>30)spawn(false,'drifters',p.x,p.z,{t:'wander',r:30})}
 S.facT-=1;if(S.facT<=0){S.facT=25;for(const f of FL.slice(0,3))if((cnt[f]||0)<Math.min(14,6+S.day)){const h=FAC[f].home,p=freePt(h.x,h.z,8);spawn(false,f,p.x,p.z)}}
 if(crates.length<50)addCrate();
 if(NIGHT&&S.time>.75&&S.hordeDay!==S.day){S.hordeDay=S.day;const tg=bases.length?pick(bases):P,n=Math.min(60,6+S.day*3+Math.floor(cnt.you*.3));
  for(let i=0;i<n;i++){const z=spawnZ(tg.x,tg.z,65,85);if(z){z.raid={x:tg.x,z:tg.z};z.horde=1}}log(`Night falls. A horde of ${n} is moving on ${tg===P?'your position':'the '+tg.name}!`,'#e0573f')}}
function dawn(){const t=S.today;S.yday=t;S.today={looted:0,hauled:0,grown:0,water:0,crafted:0,eaten:0,drunk:0,built:0};S.day++;
 log(`Day ${S.day}. Yesterday: looted ${Math.round(t.looted)}, hauled ${Math.round(t.hauled)}, grew ${Math.round(t.grown)} food, collected ${Math.round(t.water)} water, crafted ${Math.round(t.crafted)}. Ate ${t.eaten}, drank ${t.drunk}.`);
 if(FAC.reavers.rep<-25&&S.day>=3&&bases.length&&Math.random()<.7){const tg=pick(bases),h=FAC.reavers.home,n=Math.min(12,1+Math.floor(S.day/2));for(let i=0;i<n;i++){const p=freePt(h.x,h.z,10);spawn(false,'reavers',p.x,p.z,{t:'raid',x:tg.x,z:tg.z,b:tg})}log(`Reaver raiders (${n}) are heading for the ${tg.name}. Leave it unguarded and they'll take a cut of the stockpile.`,FAC.reavers.css)}
 if(Math.random()<.5){const h=FAC.reavers.home,w=FAC.wardens.home;for(let i=0;i<4;i++){const p=freePt(h.x,h.z,10);spawn(false,'reavers',p.x,p.z,{t:'raid',x:w.x,z:w.z})}log('Radio chatter: Reavers are hitting the Warden camp.',FAC.wardens.css)}}
let secT=0,rateT=0;
function baseTick(dt){secT-=dt;rateT-=dt;
 for(const b of bases){for(const f of b.fac)f.wk=0;b.medic=false}
 for(const e of ents)if(!e.dead&&e.fac==='you'&&e.facRef&&e.home&&STATION[e.job]===e.facRef.t&&e.home.fac.includes(e.facRef)){if(e.facRef.wk<FT[e.facRef.t].slots)e.facRef.wk++;else e.facRef=null}else if(!e.dead&&e.facRef&&STATION[e.job]!==e.facRef.t)e.facRef=null;
 for(const b of bases){const k=dt/DAYLEN;for(const f of built(b,'well')){const g=addStock(b,'water',4*k);S.today.water+=g}
  if(b.medUse>0){const need=b.medUse/80;if(b.stock.meds>=need){b.stock.meds-=need}else b.medic=false;b.medUse=0}}
 if(rateT<=0){rateT=5;for(const b of bases)for(const r of RES){const d=(b.stock[r]-b.prev[r])/5*DAYLEN;b.rate[r]=b.rate[r]*.7+d*.3;b.prev[r]=b.stock[r]}}
 if(secT>0)return;secT=1;
 for(const b of bases){b.siege=ents.filter(z=>z.zed&&!z.dead&&dist(z,b)<brad(b)+14).length;computeTargets(b);const res=residents(b),n=res.length;b.deaths=Math.max(0,b.deaths-1/120);
  const beds=bedsOf(b);res.sort((a,c)=>a.id-c.id).forEach((e,i)=>e.bed=i<beds);
  const avg=k=>n?res.reduce((s,e)=>s+e[k],0)/n:70;
  const tgt=clamp(25+avg('hun')*.18+avg('thi')*.18+avg('ene')*.12+built(b,'tower').length*6+b.lvl*2-b.deaths*10-(n>beds?Math.min(20,(n-beds)*3):0),0,100);
  b.morale+=(tgt-b.morale)*.05;
  const A=[];if(n){for(const r of['food','water']){if(b.stock[r]<1)A.push(`${b.name}: out of ${r}!`);else if(b.stock[r]<n*1.5&&b.rate[r]<0)A.push(`${b.name}: ${r} running low`)}
   if(b.stock.ammo<5&&res.some(e=>e.job==='guard'))A.push(`${b.name}: guards out of ammo`);if(b.siege>2)A.push(`${b.name}: under siege (${b.siege})`);if(n>beds)A.push(`${b.name}: ${n-beds} without beds`);const br=b.wall?b.wall.filter(h=>h<=0).length:0;if(br)A.push(`${b.name}: ${br} wall section${br>1?'s':''} broken`);if(b.morale<30)A.push(`${b.name}: morale is cracking`)}
  const s=b.fac.find(f=>!f.built&&f.paid<facCost(f)&&b.stock.scrap<1);if(s)A.push(`${b.name}: ${FT[s.t].n} waiting for scrap`);
  if(b.fac.some(f=>!f.built)&&!res.some(e=>e.job==='build'||e.job==='idle'))A.push(`${b.name}: no builders`);
  b.alerts=A;
  b.desT=(b.desT||0)-1;if(b.morale<20&&b.desT<=0&&n){b.desT=30;const e=pick(res.filter(x=>x!==P));if(e){cancelTask(e);setFac(e,'drifters');e.order={t:'wander',r:30};e.home={x:e.x,z:e.z};e.trust=-20;ring(e,false);sel=sel.filter(x=>x!==e);log(`${e.name} lost faith in the ${b.name} and walked out.`,'#e0573f')}}}}

function update(dt){DT=dt;S.clock+=dt;S.time+=dt/DAYLEN;if(S.time>=1){S.time-=1;dawn()}NIGHT=S.time<.22||S.time>.76;SLEEPT=S.time<.22||S.time>.86;
 S.pathBudget=4;
 const cnt={z:0,you:0};let slot=0;for(const e of ents)if(!e.dead){cnt[e.fac]=(cnt[e.fac]||0)+1;if(e.fac==='you'&&e!==P&&!e.order&&(e.job==='follow'||!e.home))e.slot=slot++}
 baseTick(dt);spawner(dt,cnt);
 if(S.mode==='tps')player(dt);
 for(const e of ents){if(e.dead)continue;e.cd-=dt;e.tT-=dt;e.unst-=dt;e.mv=0;if(e.tgt&&e.tgt.dead)e.tgt=null;
  if(e.fac==='you')needs(e,dt);if(e.dead)continue;
  if(e.tT<=0){e.tT=R(.25,.45);if(e!==P||S.mode==='rts')e.tgt=findTgt(e,NIGHT);if(e.want&&Math.hypot(e.x-e.lx,e.z-e.lz)<.35){e.unst=.7;e.side=Math.random()<.5?1:-1;e.repath=true}e.lx=e.x;e.lz=e.z;e.want=false}
  if(e===P&&S.mode==='tps')continue;if(e.zed)zAI(e);else hAI(e)}
 const L=ents.filter(e=>!e.dead);for(let i=0;i<L.length;i++){const a=L[i];for(let j=i+1;j<L.length;j++){const b=L[j],dx=b.x-a.x;if(dx>.9||dx<-.9)continue;const dz=b.z-a.z;if(dz>.9||dz<-.9)continue;const q=dx*dx+dz*dz;if(q<.81&&q>1e-5){const d=Math.sqrt(q),p=(.9-d)*.5/d;a.x-=dx*p;a.z-=dz*p;b.x+=dx*p;b.z+=dz*p}}}
 for(const e of L){for(const b of near(e.x,e.z)){const r=.45,ox=b.hw+r-Math.abs(e.x-b.x),oz=b.hd+r-Math.abs(e.z-b.z);if(ox>0&&oz>0){if(ox<oz)e.x+=Math.sign(e.x-b.x||1)*ox;else e.z+=Math.sign(e.z-b.z||1)*oz}}
  e.x=clamp(e.x,-HALF+1,HALF-1);e.z=clamp(e.z,-HALF+1,HALF-1);
  if(e.zed){e.blk=null;for(const b of bases){const r=brad(b),dx=e.x-b.x,dz=e.z-b.z,d=Math.hypot(dx,dz);if(d<r+.6&&d>r-1.4){const i=segOf(b,e.x,e.z);if(b.wall[i]>0){e.x=b.x+dx/d*(r+.6);e.z=b.z+dz/d*(r+.6);e.blk={b,i}}}}}
  if(!e.zed&&e.fac!=='you')e.hp=Math.min(e.max,e.hp+dt*.4)}
 for(let i=crates.length-1;i>=0;i--){const c=crates[i];if(Math.abs(c.x-P.x)<1.8&&Math.abs(c.z-P.z)<1.8){const before=wt(c.inv);const got=takeInto(P,c.inv,['meds','ammo','food','water','scrap']);
  if(got>0)log(`Picked up ${Math.round(got*10)/10} worth of supplies${wt(c.inv)>=.5?' (pack full, some left behind)':''}.`);if(wt(c.inv)<.05||before-wt(c.inv)>0&&wt(c.inv)<.05){scene.remove(c.m);crates.splice(i,1)}}}
 if(S.search){const s=S.search;if(dist(P,s.s)>3.5){S.search=null}else{s.t-=dt;if(s.t<=0){const got=takeInto(P,s.s.stock,['meds','ammo','food','water','scrap']);siteUpdate(s.s);s.s.known=true;S.today.looted+=got;log(got>0?`Searched the ${SITE[s.s.t].n}: took ${Math.round(got)} worth. ${siteLeft(s.s)>=.5?Math.round(siteLeft(s.s))+' left inside.':'Picked clean.'}`:`Your pack is full.`);S.search=null}}}
 if(S.sleepFF&&!SLEEPT){S.sleepFF=false;S.speed=1;P.sleeping=false;log('Morning. You wake up stiff but rested.')}
 if(S.clock%10<dt)ents=ents.filter(e=>!e.dead)}

function player(dt){if(P.order)P.order=null;if(P.sleeping){P.mv=0;return}const fx=-Math.sin(yaw),fz=-Math.cos(yaw),rx=Math.cos(yaw),rz=-Math.sin(yaw);
 const f=(keys.KeyW?1:0)-(keys.KeyS?1:0),s=(keys.KeyD?1:0)-(keys.KeyA?1:0),tired=P.ene<15?.7:1,over=wt(P.inv)>carryCap(P)*.85?.85:1,sp=(keys.ShiftLeft||keys.ShiftRight?10:6.4)*tired*over;
 let mx=f*fx+s*rx,mz=f*fz+s*rz;const l=Math.hypot(mx,mz);if(l>0){P.x+=mx/l*sp*dt;P.z+=mz/l*sp*dt;P.mv=1;if(S.search)S.search=null}
 P.face=yaw+Math.PI;
 if(lmb&&P.cd<=0){
  if(P.ammo<=0){P.cd=.6;let best=null,bd=2.4;for(const e of ents){if(e.dead||e===P||e.fac==='you')continue;const d=dist(e,P);if(d<bd&&((e.x-P.x)*fx+(e.z-P.z)*fz)>0){bd=d;best=e}}if(best)hurt(best,28,P);return}
  P.cd=.2;P.ammo--;let best=null,ba=46;for(const e of ents){if(e.dead||e===P||e.fac==='you')continue;const dx=e.x-P.x,dz=e.z-P.z,al=dx*fx+dz*fz;if(al<=0||al>ba)continue;if(Math.abs(dx*fz-dz*fx)<.9+al*.025&&los(P,e)){ba=al;best=e}}
  bang(.9);alertZ(P);if(best){tracer(P,best,0xfff0b0);if(Math.random()<.9)hurt(best,34,P)}else tracer(P,{x:P.x+fx*40,z:P.z+fz*40},0xfff0b0)}}

/* ================= input ================= */
const keys={};let yaw=Math.PI,pitch=.12,rmb=false,lmb=false,drag=null;
const RC={x:0,z:0,h:58};
const anyUI=()=>S.talk||!$('win').hidden;
addEventListener('keydown',ev=>{if(S.menu)return;
 if(['Space','Tab'].includes(ev.code)&&!(ev.target&&ev.target.tagName==='SELECT'))ev.preventDefault();
 keys[ev.code]=true;
 if(ev.code==='Escape'){if(S.talk)closeTalk();closeWin();return}
 if(ev.code==='Space'){S.pausedU=!S.pausedU;return}
 if(ev.code==='Digit1')S.speed=1;if(ev.code==='Digit2')S.speed=2;if(ev.code==='Digit3')S.speed=4;
 if(ev.code==='KeyM'){if($('win').hidden)openWin(nearestBase(),'stock');else closeWin();return}
 if(ev.code==='KeyL'){if($('win').hidden||W.tab!=='net')openWin(null,'net');else closeWin();return}
 if(S.talk)return;
 if(ev.code==='Tab'){toggleMode();return}
 if(ev.code==='KeyG'){cycleCrew();return}
 if(S.mode==='tps'){if(ev.code==='KeyE')interact();if(ev.code==='KeyB')foundBase();if(ev.code==='KeyV')S.fp=!S.fp;if(ev.code==='KeyT')rally()}
 else{if(ev.code==='KeyQ'){sel.forEach(e=>ring(e,false));sel=colony();sel.forEach(e=>ring(e,true))}
  if(ev.code==='KeyF')sel.forEach(e=>{if(e!==P){e.order=null;cancelTask(e);e.job='follow'}});if(ev.code==='KeyH')sel.forEach(e=>e.order={t:'hold',x:e.x,z:e.z});
  if(ev.code==='KeyJ')sel.forEach(e=>{if(e!==P)e.order=null});
  if(ev.code==='KeyK'){const on=!sel.every(e=>e.crew);sel.forEach(e=>{if(e!==P)e.crew=on&&crew().length<6||!on?on:e.crew})}
  if(ev.code==='KeyC'&&sel.length===1){const n=sel[0];if(n!==P)possess(n);toggleMode()}}});
addEventListener('keyup',ev=>keys[ev.code]=false);
const crew=()=>colony().filter(e=>e.crew||e===P).sort((a,b)=>a.id-b.id);
function cycleCrew(){const c=crew();if(c.length<2)return log('Your crew is just you. Mark people as crew in the ledger or with K in the command view.');const n=c[(c.indexOf(P)+1)%c.length];possess(n);log(`You are now ${n.name}.`,'#6fd36a')}
const nearestBase=()=>bases.length?bases.slice().sort((a,b)=>dist(a,P)-dist(b,P))[0]:null;
function toggleMode(){if(S.mode==='tps'){S.mode='rts';RC.x=P.x;RC.z=P.z+10;P.order={t:'hold',x:P.x,z:P.z};unlock();P.m.visible=true}
 else{S.mode='tps';P.order=null;sel.forEach(e=>ring(e,false));sel=[]}}
function rally(){const g=colony().filter(e=>e!==P&&(e.job==='follow'||e.order)&&dist(e,P)<45);if(!g.length)return log('Nobody nearby to rally. Recruit survivors with E.');
 if(g.some(e=>!e.order)){g.forEach(e=>e.order={t:'hold',x:e.x,z:e.z});log(`${g.length} holding position.`)}else{g.forEach(e=>e.order=null);log(`${g.length} following you.`)}}
function nearSite(){let best=null,bd=3;for(const s of sites){const d=dist(s,P);if(d<bd){bd=d;best=s}}return best}
function interact(){const n=nearestTalk();if(n)return openTalk(n);const s=nearSite();if(s){if(siteLeft(s)<.5)return log(`This ${SITE[s.t].n} has been picked clean.`);S.search={s,t:2.2};return}
 const b=bases.find(b=>dist(b,P)<brad(b));if(b)openWin(b,'stock')}
function nearestTalk(){let best=null,bd=3.2;for(const e of ents)if(!e.dead&&!e.zed&&e.fac!=='you'&&!hostile(e,P)){const d=dist(e,P);if(d<bd){bd=d;best=e}}return best}
function groundAt(cx,cy){const v=new THREE.Vector3(cx/innerWidth*2-1,-cy/innerHeight*2+1,.5).unproject(cam).sub(cam.position).normalize();const t=-cam.position.y/v.y;return{x:cam.position.x+v.x*t,z:cam.position.z+v.z*t}}
cvs.addEventListener('contextmenu',e=>e.preventDefault());
cvs.addEventListener('mousedown',ev=>{if(S.menu)return;
 if(S.mode==='tps'){if(anyUI())return;if(ev.button===2)rmb=true;if(ev.button===0){if(!locked()&&!S.lockFail){lockMouse();return}lmb=true}}
 else{if(ev.button===0)drag={x:ev.clientX,y:ev.clientY,x2:ev.clientX,y2:ev.clientY};if(ev.button===2)command(groundAt(ev.clientX,ev.clientY),ev)}});
addEventListener('mouseup',ev=>{if(ev.button===2)rmb=false;if(ev.button===0)lmb=false;
 if(drag&&ev.button===0){const d=drag;drag=null;$('box').style.display='none';if(!ev.shiftKey){sel.forEach(e=>ring(e,false));sel=[]}
  if(Math.abs(d.x2-d.x)+Math.abs(d.y2-d.y)<6){const p=groundAt(d.x,d.y);let best=null,bd=2.5;for(const e of colony()){const k=dist(e,p);if(k<bd){bd=k;best=e}}
   if(best){if(!sel.includes(best))sel.push(best)}else{const b=bases.find(b=>dist(b,p)<6);if(b)openWin(b,'stock')}}
  else{const x1=Math.min(d.x,d.x2),x2=Math.max(d.x,d.x2),y1=Math.min(d.y,d.y2),y2=Math.max(d.y,d.y2),v=new THREE.Vector3();
   for(const e of colony()){v.set(e.x,1,e.z).project(cam);const sx=(v.x+1)/2*innerWidth,sy=(1-v.y)/2*innerHeight;if(sx>=x1&&sx<=x2&&sy>=y1&&sy<=y2&&!sel.includes(e))sel.push(e)}}
  sel.forEach(e=>ring(e,true))}});
addEventListener('mousemove',ev=>{if(S.mode==='tps'&&(locked()||rmb)&&!anyUI()){yaw-=ev.movementX*.0026;pitch=clamp(pitch+ev.movementY*.002,-.5,.7)}
 if(drag){drag.x2=ev.clientX;drag.y2=ev.clientY;const b=$('box').style;b.display='block';b.left=Math.min(drag.x,drag.x2)+'px';b.top=Math.min(drag.y,drag.y2)+'px';b.width=Math.abs(drag.x2-drag.x)+'px';b.height=Math.abs(drag.y2-drag.y)+'px'}});
cvs.addEventListener('wheel',ev=>{if(S.mode==='rts'){RC.h=clamp(RC.h*(ev.deltaY>0?1.12:.89),20,260);ev.preventDefault()}},{passive:false});
$('mm').addEventListener('mousedown',ev=>{const r=ev.target.getBoundingClientRect(),x=((ev.clientX-r.left)/r.width-.5)*HALF*2,z=((ev.clientY-r.top)/r.height-.5)*HALF*2;
 if(S.mode==='rts'){if(ev.button===2&&sel.length)command({x,z});else{RC.x=x;RC.z=z}}});
$('mm').addEventListener('contextmenu',e=>e.preventDefault());
const marks=[];
function marker(p,col){const m=new THREE.Mesh(G.ring,new THREE.MeshBasicMaterial({color:col,side:THREE.DoubleSide,transparent:true}));m.rotation.x=-Math.PI/2;m.position.set(p.x,.12,p.z);m.scale.setScalar(1.6);scene.add(m);marks.push({m,t:.8})}
const ray=new THREE.Raycaster(),siteMeshes=()=>sites.map(s=>s.b.m);
function siteAtScreen(cx,cy){ray.setFromCamera({x:cx/innerWidth*2-1,y:-cy/innerHeight*2+1},cam);const h=ray.intersectObjects(siteMeshes())[0];if(h)return sites[h.object.userData.site];
 const p=groundAt(cx,cy);return sites.find(s=>dist(s,p)<3)}
function command(p,ev){if(!sel.length)return;
 const st=ev&&siteAtScreen(ev.clientX,ev.clientY);
 if(st&&!(ev.shiftKey&&false)){if(siteLeft(st)<.5)return log(`That ${SITE[st.t].n} is picked clean.`);
  sel.forEach(e=>{cancelTask(e);if(ev.shiftKey&&e.order&&e.order.t==='loot'){(e.oq=e.oq||[]).push(st)}else{e.oq=[];e.order={t:'loot',s:st}}});
  log(`${sel.length===1?sel[0].name:sel.length+' survivors'} ${ev.shiftKey?'queued':'sent to loot'} the ${SITE[st.t].n}.`);marker(st,0xd8b25a);return}let tg=null,bd=3;for(const e of ents)if(!e.dead&&e.fac!=='you'){const d=dist(e,p);if(d<bd&&(e.zed||hostile(e,P)))bd=d,tg=e}
 if(tg){sel.forEach(e=>e.order={t:'attack',tg});marker(tg,0xe0573f);return}
 const b=bases.find(b=>dist(b,p)<brad(b));if(b){const m=sel.filter(e=>e!==P);m.forEach(e=>{e.order=null;if(e.home!==b){cancelTask(e);e.facRef=null;e.home=b}if(e.job==='follow')e.job='idle'});log(`${m.length} moved into the ${b.name}. Set their jobs in the ledger (M).`,'#6fd36a');marker(b,0x6fd36a);return}
 const c=Math.ceil(Math.sqrt(sel.length));sel.forEach((e,i)=>e.order={t:'move',x:p.x+(i%c-(c-1)/2)*1.9,z:p.z+(Math.floor(i/c)-(c-1)/2)*1.9});marker(p,0x6fd36a)}

/* ================= talk ================= */
function openTalk(e){S.talk=e;unlock();renderTalk();$('dlg').hidden=false}
function renderTalk(){const e=S.talk,F=FAC[e.fac],sc=Math.round(F.rep+e.trust),ok=sc>=F.need,full=colony().length>=recruitCap(),I=P.inv;
 const line=e.fac==='drifters'?(I.food>=2?'Been days since I ate. You feed me, I\'ll watch your back.':'Got nothing to eat, have you? Thought not.')
  :!ok&&sc<F.need-30?'Keep walking, stranger. We don\'t know you.':!ok?'Maybe. Show us what you\'re worth out there.':'You\'ve done right by us. I\'d walk with you.';
 const costOk=e.fac==='drifters'?I.food>=2:e.fac==='scrappers'?I.scrap>=4:true;
 const trade=e.fac==='scrappers'&&F.rep>=0?`<div class="sub" style="margin-top:10px">Scrapper trades (from your pack)</div><div class="acts"><button data-a="t1" ${I.scrap>=6?'':'disabled'}>6 scrap → 40 ammo</button><button data-a="t2" ${I.scrap>=8?'':'disabled'}>8 scrap → 2 meds</button><button data-a="t3" ${I.food>=4?'':'disabled'}>4 food → 5 water</button></div>`:'';
 $('dlg').innerHTML=`<h2 style="color:${F.css}">${e.name}</h2><div class="sub">${F.name} · standing ${Math.round(F.rep)} · personal trust ${Math.round(e.trust)}</div>
 <q>${line}</q><div class="row"><span>Willingness to join</span><b>${sc} / ${F.need}</b></div><div class="bar"><i style="width:${clamp((sc+50)/(F.need+50)*100,0,100)}%;background:${ok?'#6fd36a':F.css}"></i></div>
 <div class="acts"><button data-a="food" ${I.food<2?'disabled':''}>Give 2 food</button><button data-a="scrap" ${I.scrap<5?'disabled':''}>Give 5 scrap</button>
 <button class="go" data-a="rec" ${ok&&costOk&&!full?'':'disabled'}>Recruit${F.cost?' ('+F.cost+')':''}</button><button data-a="bye">Leave</button></div>${trade}
 ${full?'<div class="sub" style="margin-top:8px">No room: you need more beds. Build a bunkhouse or found a base.</div>':''}`}
$('dlg').addEventListener('click',ev=>{const a=ev.target.dataset.a,e=S.talk,I=P.inv;if(!a||!e)return;
 if(a==='food'){I.food-=2;e.trust+=10;adjRep(e.fac,e.fac==='scrappers'?2:4)}
 if(a==='scrap'){I.scrap-=5;e.trust+=e.fac==='scrappers'?14:5;adjRep(e.fac,e.fac==='scrappers'?7:2)}
 if(a==='t1'){I.scrap-=6;P.ammo+=40}if(a==='t2'){I.scrap-=8;I.meds+=2}if(a==='t3'){I.food-=4;I.water+=5}
 if(a==='rec'){if(e.fac==='drifters')I.food-=2;if(e.fac==='scrappers')I.scrap-=4;const f=e.fac;if(f!=='drifters')adjRep(f,-3);setFac(e,'you');e.order=null;e.tgt=null;
  e.inv=Z();e.inv.food=Math.floor(R(0,3));e.inv.water=Math.floor(R(0,3));e.ammo=Math.floor(R(15,40));initCol(e);
  log(`${e.name} joined you. Trait: ${e.trait} (${TRAITS[e.trait]}).`,'#6fd36a');closeTalk();return}
 if(a==='bye')return closeTalk();renderTalk()});
function closeTalk(){$('dlg').hidden=true;S.talk=null}

/* ================= colony ledger ================= */
const W={base:null,tab:'stock'};
function openWin(b,tab){W.base=b||W.base||nearestBase();W.tab=tab||'stock';if(!W.base&&W.tab!=='net')W.tab='net';$('win').hidden=false;unlock();renderWin(true)}
function closeWin(){$('win').hidden=true}
const nbar=(v,c)=>`<span class="nb"><i style="width:${clamp(v,0,100)}%;background:${c}"></i></span>`;
const ncol=v=>v<25?'#e0573f':v<50?'#d8b25a':'#6fd36a';
const f0=v=>Math.floor(v+1e-6),sgn=v=>(v>=0?'+':'')+Math.round(v);
function renderWin(force){if($('win').hidden)return;const ae=document.activeElement;if(!force&&ae&&ae.tagName==='SELECT'&&$('win').contains(ae))return;
 const old=$('win').querySelector('.wbody'),sc=old?old.scrollTop:0,b=W.base;
 const chips=bases.map(x=>`<button class="mini ${x===b&&W.tab!=='net'?'on':''}" data-k="base:${x.id}">${x.name} (${residents(x).length})</button>`).join('');
 const spd=S.pausedU?'Paused':S.speed+'x';
 let h=`<div class="whead"><h2>${W.tab==='net'?'Supply network':b?'The '+b.name:'Colony'}</h2>${chips}<button class="mini ${W.tab==='net'?'on':''}" data-k="tab:net">Network</button><span class="sp"></span><span class="sm">Day ${S.day} · ${spd}</span><button class="mini" data-k="pause">${S.pausedU?'Resume':'Pause'}</button><button class="mini" data-k="close">Close (Esc)</button></div>`;
 if(W.tab!=='net'&&b)h+=`<div class="tabs">${['stock','people','build'].map(t=>`<button class="mini ${W.tab===t?'on':''}" data-k="tab:${t}">${{stock:'Stockpile',people:'People',build:'Build'}[t]}</button>`).join('')}</div>`;
 h+=`<div class="wbody">${W.tab==='net'?netView():!b?'<p>No bases yet. Walk somewhere defensible and press B with 10 scrap in your pack.</p>':W.tab==='stock'?stockView(b):W.tab==='people'?peopleView(b):buildView(b)}</div>`;
 if(!force&&h===W.last)return;W.last=h;$('win').innerHTML=h;const nb=$('win').querySelector('.wbody');if(nb)nb.scrollTop=sc}
function stockView(b){const res=residents(b),n=res.length,near=dist(P,b)<brad(b)+2;
 let h=`<div class="grid2"><div class="card"><h3>Status</h3><div class="row"><span>Residents</span><b>${n}</b></div><div class="row"><span>Beds</span><b>${bedsOf(b)}</b></div><div class="row"><span>Morale</span><b>${Math.round(b.morale)}</b></div>${nbar(b.morale,ncol(b.morale))}
 <div class="row"><span>Wall level</span><b>${b.lvl} / 5</b></div><div class="row"><span>Wall integrity</span><b>${Math.round(b.wall.reduce((s,h)=>s+h,0)/(wallMax(b)*b.wall.length)*100)}%</b></div>${b.alerts.map(a=>`<div class="alert sm">${a}</div>`).join('')}</div>
 <div class="card"><h3>Orders</h3><div class="row"><span>Supply priority</span><span>${['Low','Normal','High'].map((t,i)=>`<button class="mini ${b.pri===[.5,1,2][i]?'on':''}" data-k="pri:${i}">${t}</button>`).join(' ')}</span></div>
 <div class="row"><span>Scavengers look for</span><select data-s="scav">${['any',...RES].map(r=>`<option value="${r}" ${b.scavPri===r?'selected':''}>${r==='any'?'Anything':RI[r].n}</option>`).join('')}</select></div>
 <div class="row"><span>Workshop makes</span><select data-s="recipe"><option value="ammo" ${b.recipe==='ammo'?'selected':''}>Ammo (1 scrap → 8)</option><option value="meds" ${b.recipe==='meds'?'selected':''}>Meds (2 scrap + 1 water → 1)</option></select></div>
 ${near?`<div class="acts"><button class="mini" data-k="dep">Unload my pack here</button><button class="mini" data-k="take">Take 4 food, 4 water, 2 meds</button>${SLEEPT?'<button class="mini" data-k="sleep">Sleep until morning</button>':''}</div>`:'<div class="sm" style="margin-top:6px">Walk into this base to unload or take supplies.</div>'}</div></div>
 <table><tr><th>Resource</th><th class="n">In stock</th><th class="n">Trend / day</th><th>Target</th><th>Sharing</th><th class="n">Incoming</th><th class="n">Promised out</th></tr>`;
 for(const r of RES){const c=capOf(b,r),s=b.stock[r],rt=b.rate[r];
  h+=`<tr><td><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n}</td><td class="n">${f0(s)} / ${c}<div class="bar"><i style="width:${s/c*100}%;background:${RI[r].css}"></i></div></td>
  <td class="n ${rt<-.5?'neg':rt>.5?'pos':''}">${sgn(rt)}</td>
  <td><button class="mini" data-k="tgt:${r}:-1" ${b.auto[r]?'disabled':''}>−</button> <b>${Math.round(b.tgt[r])}</b> <button class="mini" data-k="tgt:${r}:1" ${b.auto[r]?'disabled':''}>+</button> <button class="mini ${b.auto[r]?'on':''}" data-k="auto:${r}">Auto</button></td>
  <td><button class="mini ${b.lock[r]?'':'on'}" data-k="lock:${r}">${b.lock[r]?'Keeps it all':'Shares surplus'}</button></td><td class="n">${f0(b.inbound[r])}</td><td class="n">${f0(b.reserved[r])}</td></tr>`}
 return h+`</table><p class="sm">Haulers fill any base below its target from bases holding more than theirs. Auto targets grow with residents, guards and construction. High priority bases get served first.</p>`}
function peopleView(b){const res=residents(b),fol=colony().filter(e=>e!==P&&(!e.home||e.job==='follow')&&dist(e,P)<60),sl=sel.filter(e=>e!==P);
 const jobBtns=pre=>Object.keys(JOBS).filter(j=>j!=='follow').map(j=>`<button class="mini" data-k="${pre}:${j}">${JOBS[j]}</button>`).join(' ');
 let h=`<div class="grid2">${fol.length?`<div class="card"><h3>Your followers (${fol.length}): move in as</h3><div class="acts">${jobBtns('fol')}</div></div>`:''}${sl.length?`<div class="card"><h3>Selected units (${sl.length}): move in as</h3><div class="acts">${jobBtns('sel')}</div></div>`:''}</div>`;
 if(!res.length)return h+'<p>Nobody lives here yet. Bring followers in and assign them above, or right-click this base in the command view.</p>';
 const jc={};res.forEach(e=>jc[e.job]=(jc[e.job]||0)+1);
 h+=`<p class="sm">${Object.keys(jc).map(j=>JOBS[j]+' '+jc[j]).join(' · ')}</p><table><tr><th>Name</th><th>Job</th><th>Doing</th><th>Food · water · sleep</th><th class="n">Health</th><th class="n">Ammo</th><th>Carrying</th><th>Skills</th><th>Home</th></tr>`;
 for(const e of res){const inv=RES.filter(r=>e.inv[r]>=1).map(r=>f0(e.inv[r])+' '+r).join(', ')||'·';
  h+=`<tr><td><b>${e.name}</b>${e===P?' (you)':''}<div class="sm">${e.trait}</div><button class="mini ${e.crew?'on':''}" data-k="crew:${e.id}">${e.crew?'Crew':'+ Crew'}</button></td><td><select data-s="job:${e.id}">${Object.keys(JOBS).map(j=>`<option value="${j}" ${e.job===j?'selected':''}>${JOBS[j]}</option>`).join('')}</select></td>
  <td class="sm" style="max-width:220px">${e.status||''}</td><td>${nbar(e.hun,ncol(e.hun))}${nbar(e.thi,ncol(e.thi))}${nbar(e.ene,ncol(e.ene))}</td><td class="n">${Math.round(e.hp)}/${e.max}</td><td class="n">${e.ammo}</td><td class="sm">${inv}</td>
  <td class="sm">Shoot ${e.sk.shoot.toFixed(1)} · Scav ${e.sk.scav.toFixed(1)}<br>Farm ${e.sk.farm.toFixed(1)} · Craft ${e.sk.craft.toFixed(1)}</td>
  <td><select data-s="home:${e.id}">${bases.map(x=>`<option value="${x.id}" ${x===b?'selected':''}>${x.name}</option>`).join('')}</select></td></tr>`}
 return h+'</table>'}
function buildView(b){const sl=slotsOf(b);let h=`<p class="sm">${b.fac.length} of ${sl} building slots used. Builders (and idle residents) spend scrap from this base's stockpile as they work. Missing scrap becomes a supply request the haulers fill.</p><div class="slots">`;
 for(const f of b.fac){const w=f.wk,cap=FT[f.t].slots;h+=`<div class="slot b"><b>${FT[f.t].n}</b>${f.built?(cap?`${w} / ${cap} workers`:'Running'):`Under construction ${Math.round(f.prog/FT[f.t].work*100)}%<br>Scrap ${f0(f.paid)} / ${facCost(f)}`}</div>`}
 for(let i=b.fac.length;i<sl;i++)h+=`<div class="slot sm">Empty slot</div>`;
 h+=`</div><h3 style="margin:16px 0 6px">Plan a building</h3><div class="slots">`;
 for(const k in FT)h+=`<div class="slot b"><b>${FT[k].n}</b>${FT[k].d}<div class="acts"><button class="mini go" data-k="build:${k}" ${b.fac.length<sl?'':'disabled'}>Plan (${FT[k].cost} scrap)</button></div></div>`;
 const uc=20*b.lvl;h+=`</div><h3 style="margin:16px 0 6px">Walls</h3><p class="sm">Level ${b.lvl}, ${wallMax(b)} health per section. Zombies have to break through; your people pass freely. Builders and idle residents repair damage with scrap (1 scrap per 20 health). Each level adds 2 building slots, widens the walls and fully repairs them.</p><button class="go" data-k="upw" ${b.lvl<5&&b.stock.scrap>=uc?'':'disabled'}>${b.lvl<5?`Upgrade walls (${uc} scrap from this base)`:'Max level'}</button>`;
 return h}
function netView(){const c=colony(),hl=c.filter(e=>e.job==='haul'),sv=c.filter(e=>e.job==='scav');
 let h=`<div class="grid2"><div class="card"><h3>Colony</h3><div class="row"><span>Survivors</span><b>${c.length} / ${recruitCap()} beds+</b></div><div class="row"><span>Haulers</span><b>${hl.length}</b></div><div class="row"><span>Scavengers</span><b>${sv.length}</b></div><div class="row"><span>Zombies killed</span><b>${S.kills}</b></div></div>
 <div class="card"><h3>Yesterday</h3>${S.yday?Object.entries({Looted:S.yday.looted,Hauled:S.yday.hauled,'Food grown':S.yday.grown,'Water collected':S.yday.water,Crafted:S.yday.crafted,'Meals eaten':S.yday.eaten,'Water drunk':S.yday.drunk}).map(([k,v])=>`<div class="row"><span>${k}</span><b>${Math.round(v)}</b></div>`).join(''):'<p class="sm">The first report comes at dawn.</p>'}</div>
 <div class="card"><h3>Today so far</h3>${Object.entries({Looted:S.today.looted,Hauled:S.today.hauled,'Food grown':S.today.grown,'Water collected':S.today.water,Crafted:S.today.crafted}).map(([k,v])=>`<div class="row"><span>${k}</span><b>${Math.round(v)}</b></div>`).join('')}</div></div>`;
 if(bases.length){h+=`<table><tr><th>Base</th><th class="n">People</th>${RES.map(r=>`<th class="n"><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n}</th>`).join('')}<th class="n">Morale</th></tr>`;
  for(const b of bases)h+=`<tr><td><button class="mini" data-k="base:${b.id}">${b.name}</button></td><td class="n">${residents(b).length}</td>${RES.map(r=>{const s=b.stock[r],t=b.tgt[r];return`<td class="n ${s<t*.5?'neg':''}">${f0(s)} / ${Math.round(t)}<div class="sm ${b.rate[r]<-.5?'neg':b.rate[r]>.5?'pos':''}">${sgn(b.rate[r])}/day</div></td>`}).join('')}<td class="n">${Math.round(b.morale)}</td></tr>`;
  h+='</table>'}
 const tr=c.filter(e=>e.task&&e.task.k==='haul');h+=`<h3 style="margin:14px 0 6px">Shipments in progress (${tr.length})</h3>`;
 h+=tr.length?`<table><tr><th>Hauler</th><th>Cargo</th><th>Route</th><th>Stage</th></tr>${tr.map(e=>`<tr><td>${e.name}</td><td><i class="dot" style="background:${RI[e.task.r].css}"></i>${e.task.st==='go'?e.task.got:e.task.amt} ${RI[e.task.r].n.toLowerCase()}</td><td>${e.task.fr.name} → ${e.task.to.name}</td><td class="sm">${e.task.st==='to'?'Going to pick up':'Delivering'}</td></tr>`).join('')}</table>`:'<p class="sm">None. Assign haulers in a base\'s People tab once you have two or more bases.</p>';
 const kn=sites.filter(s=>s.known),tot=Z();kn.forEach(s=>RES.forEach(r=>tot[r]+=s.stock[r]));const dry=kn.filter(s=>siteLeft(s)<.5).length;
 h+=`<h3 style="margin:14px 0 6px">Known loot in the city</h3><p class="sm">${kn.length} buildings scouted (${dry} picked clean) out of roughly ${sites.length}. Scouting happens when anyone searches a building. Signs show the type: gold grocery, white pharmacy, orange gun shop, grey hardware, tan house, brown warehouse.</p><div class="row">${RES.map(r=>`<span><i class="dot" style="background:${RI[r].css}"></i>${RI[r].n} ${f0(tot[r])}</span>`).join('')}</div>`;
 return h}
$('win').addEventListener('pointerdown',ev=>{const el=ev.target.closest('[data-k]');if(!el||el.disabled)return;const [k,a,c]=el.dataset.k.split(':'),b=W.base;
 if(k==='close')return closeWin();if(k==='pause')S.pausedU=!S.pausedU;
 if(k==='base'){W.base=bases.find(x=>x.id==a);if(W.tab==='net')W.tab='stock'}
 if(k==='tab')W.tab=a;
 if(k==='pri')b.pri=[.5,1,2][a];
 if(k==='crew'){const e=ents.find(x=>x.id==a);if(e&&e!==P){if(!e.crew&&crew().length>=6)log('Your crew is full (6). Remove someone first.');else e.crew=!e.crew}}
 if(k==='auto'){b.auto[a]=!b.auto[a];if(!b.auto[a])b.man[a]=Math.round(b.tgt[a])}
 if(k==='tgt'){const st=a==='ammo'?20:5;b.man[a]=clamp(b.man[a]+st*c,0,capOf(b,a));computeTargets(b)}
 if(k==='lock')b.lock[a]=!b.lock[a];
 if(k==='build')placeFac(b,a);
 if(k==='upw'){const uc=20*b.lvl;if(b.stock.scrap>=uc&&b.lvl<5){b.stock.scrap-=uc;b.lvl++;b.wall=null;buildBase(b);log(`The ${b.name} walls are now level ${b.lvl}.`,'#6fd36a')}}
 if(k==='dep'){const m=deposit(P,b);log(m>=1?`Unloaded ${Math.round(m)} into the ${b.name}.`:'Nothing to unload.')}
 if(k==='take'){for(const[r,v]of[['food',4],['water',4],['meds',2]]){const a2=Math.min(v,Math.floor(b.stock[r]),Math.floor((carryCap(P)-wt(P.inv))/RI[r].w));if(a2>0){b.stock[r]-=a2;P.inv[r]+=a2}}}
 if(k==='sleep'){P.sleeping=true;S.sleepFF=true;S.speed=4;S.pausedU=false;closeWin();log('You bed down. Time passes quickly until morning.');return}
 if(k==='fol'||k==='sel'){const g=k==='fol'?colony().filter(e=>e!==P&&(!e.home||e.job==='follow')&&dist(e,P)<60):sel.filter(e=>e!==P);
  g.forEach(e=>{cancelTask(e);e.order=null;e.facRef=null;e.home=b;e.job=a});log(`${g.length} now live at the ${b.name} as ${JOBS[a].toLowerCase()}s.`,'#6fd36a')}
 renderWin(true);ev.preventDefault()});
$('win').addEventListener('change',ev=>{const s=ev.target.dataset.s;if(!s)return;const [k,id]=s.split(':'),b=W.base,v=ev.target.value;
 if(k==='scav')b.scavPri=v;if(k==='recipe')b.recipe=v;
 if(k==='job'||k==='home'){const e=ents.find(x=>x.id==id);if(e){cancelTask(e);e.facRef=null;e.order=null;if(k==='job')e.job=v;else e.home=bases.find(x=>x.id==v)}}
 ev.target.blur();renderWin(true)});

/* ================= camera, light, hud ================= */
const dayC=new THREE.Color(0x9a9483),duskC=new THREE.Color(0x8a5a3e),nightC=new THREE.Color(0x0c1118),tc=new THREE.Color();
const haulGeo=new THREE.BufferGeometry();haulGeo.setAttribute('position',new THREE.BufferAttribute(new Float32Array(600*6),3));haulGeo.setAttribute('color',new THREE.BufferAttribute(new Float32Array(600*6),3));
const haulLines=new THREE.LineSegments(haulGeo,new THREE.LineBasicMaterial({vertexColors:true,transparent:true,opacity:.8}));haulLines.frustumCulled=false;scene.add(haulLines);
function camUpdate(dt){
 if(S.mode==='tps'){const fx=-Math.sin(yaw),fz=-Math.cos(yaw),rx=Math.cos(yaw),rz=-Math.sin(yaw);P.m.visible=!S.fp;
  if(S.fp){cam.position.set(P.x+fx*.3,1.7,P.z+fz*.3);cam.lookAt(P.x+fx*10,1.7-pitch*10,P.z+fz*10)}
  else{let k=6.8;while(k>1.5&&solid(P.x-fx*k+rx*1.2,P.z-fz*k+rz*1.2))k-=.5;cam.position.set(P.x-fx*k+rx*1.2,2.9+pitch*4,P.z-fz*k+rz*1.2);cam.lookAt(P.x+fx*10+rx*1.1,1.6-pitch*7,P.z+fz*10+rz*1.1)}}
 else{const sp=RC.h*1.1*dt;if(!anyUI()){if(keys.KeyW)RC.z-=sp;if(keys.KeyS)RC.z+=sp;if(keys.KeyA)RC.x-=sp;if(keys.KeyD)RC.x+=sp}RC.x=clamp(RC.x,-HALF,HALF);RC.z=clamp(RC.z,-HALF,HALF+60);
  cam.position.set(RC.x,RC.h,RC.z+RC.h*.55);cam.lookAt(RC.x,0,RC.z)}
 const t=S.time,k=clamp(Math.sin((t-.25)*6.283)*1.5+.3,0,1),dusk=clamp(1-Math.abs(Math.sin((t-.25)*6.283))*3,0,1)*(k>0?1:0);
 tc.copy(nightC).lerp(dayC,k).lerp(duskC,dusk*.5);scene.background.copy(tc);scene.fog.color.copy(tc);scene.fog.far=S.mode==='rts'?RC.h*4+120:120+k*140;
 sun.intensity=.08+.85*k;hemi.intensity=.3+.6*k;
 const cx=S.mode==='rts'?RC.x:P.x,cz=S.mode==='rts'?RC.z:P.z,sa=t*6.283;sun.position.set(cx+Math.cos(sa)*60,90,cz+Math.sin(sa)*40+30);sun.target.position.set(cx,0,cz);
 const fx=-Math.sin(yaw),fz=-Math.cos(yaw);flash.intensity=(1-k)*2.2;flash.position.set(P.x,1.8,P.z);flash.target.position.set(P.x+fx*12,0,P.z+fz*12);
 for(let i=trc.length-1;i>=0;i--){trc[i].t-=dt;if(trc[i].t<=0){scene.remove(trc[i].l);trc[i].l.geometry.dispose();trc.splice(i,1)}}
 for(let i=marks.length-1;i>=0;i--){const m=marks[i];m.t-=dt;m.m.material.opacity=m.t;m.m.scale.setScalar(1.6-m.t*.6);if(m.t<=0){scene.remove(m.m);marks.splice(i,1)}}
 for(const e of ents){if(e.dead)continue;e.hit-=dt;e.ph+=dt*(e.mv?(e.zed?6:11):1.5);const m=e.m;
  if(e.sleeping){m.position.set(e.x,.35,e.z);m.rotation.x=-Math.PI/2}else{m.rotation.x=0;m.position.set(e.x,e.mv?Math.abs(Math.sin(e.ph))*.12:0,e.z)}
  let dr=e.face-m.rotation.y;dr=Math.atan2(Math.sin(dr),Math.cos(dr));m.rotation.y+=dr*Math.min(1,dt*12);
  if(e.zed)m.rotation.z=Math.sin(e.ph*.5)*.12;const s=e.hit>0?1.15:1;m.scale.set(s,e.hit>0?.88:1,s);
  if(e.sel&&e.ring)e.ring.material.color.setHSL(clamp(e.hp/e.max,0,1)*.33,.8,.55)}}
const mm=$('mm').getContext('2d'),mmBg=document.createElement('canvas');mmBg.width=mmBg.height=380;
{const c=mmBg.getContext('2d'),k=380/(HALF*2);c.fillStyle='#2a2a26';c.fillRect(0,0,380,380);c.fillStyle='#55554d';for(const b of blds)c.fillRect((b.x-b.hw+HALF)*k,(b.z-b.hd+HALF)*k,b.hw*2*k,b.hd*2*k);
 for(const f of FL.slice(0,3)){const h=FAC[f].home;c.strokeStyle=FAC[f].css;c.lineWidth=2;c.beginPath();c.arc((h.x+HALF)*k,(h.z+HALF)*k,9,0,7);c.stroke()}}
let hudT=0,lineT=0;const labels={};
const MS=[[3,1,'Recruit 3 survivors and found a base'],[8,2,'8 survivors, 2 bases, a hauler between them'],[20,3,'20 survivors, 3 bases, grow your own food'],[50,4,'50 survivors, 4 bases'],[100,5,'100 survivors, 5 bases: you run this city']];
const tCol=new THREE.Color();
function hud(dt){S.flash=Math.max(0,S.flash-dt);$('vig').style.opacity=S.flash;
 $('cross').style.display=S.mode==='tps'&&!S.menu&&!anyUI()?'block':'none';
 let pr='';if(S.mode==='tps'&&!S.menu&&!anyUI()){if(S.search)pr=`Searching the ${SITE[S.search.s.t].n}… ${Math.ceil(S.search.t)}s`;else{const n=nearestTalk();if(n)pr=`E · Talk to ${n.name} (${FAC[n.fac].name})`;else{const s=nearSite();if(s)pr=siteLeft(s)>=.5?`E · Search ${SITE[s.t].n}${s.known?' ('+Math.round(siteLeft(s))+' left)':''}`:`${SITE[s.t].n} · picked clean`;else{const b=bases.find(b=>dist(b,P)<brad(b));if(b)pr=`E · Open the ${b.name} ledger`;else if(!S.lockFail&&!locked())pr='Click to aim'}}}}
 const pe=$('prompt');pe.style.display=pr?'block':'none';pe.textContent=pr;
 // base labels in command view
 const v=new THREE.Vector3();for(const b of bases){let el=labels[b.id];if(!el){el=labels[b.id]=document.createElement('div');el.className='blabel';$('labels').appendChild(el)}
  v.set(b.x,6.5,b.z).project(cam);const on=S.mode==='rts'&&v.z<1&&!S.menu;el.style.display=on?'block':'none';if(on){el.style.left=(v.x+1)/2*innerWidth+'px';el.style.top=(1-v.y)/2*innerHeight+'px'}}
 lineT-=dt;if(lineT<=0){lineT=.25;const pa=haulGeo.attributes.position.array,ca=haulGeo.attributes.color.array;let n=0;
  if(S.mode==='rts')for(const e of ents){if(n>=600)break;if(e.dead||e.fac!=='you'||!e.task)continue;const t=e.task,d=t.k==='haul'?(t.st==='to'?t.fr:t.to):(t.st==='back'?e.home:t.s);if(!d)continue;
   tCol.setHex(t.k==='haul'?RI[t.r].c:0xb8a27a);pa.set([e.x,.4,e.z,d.x,.4,d.z],n*6);ca.set([tCol.r,tCol.g,tCol.b,tCol.r*.4,tCol.g*.4,tCol.b*.4],n*6);n++}
  haulGeo.setDrawRange(0,n*2);haulGeo.attributes.position.needsUpdate=true;haulGeo.attributes.color.needsUpdate=true}
 hudT-=dt;if(hudT>0)return;hudT=.25;const c=colony(),k=380/(HALF*2);
 for(const b of bases){const el=labels[b.id];if(el)el.innerHTML=`<b>${b.name}</b> · ${residents(b).length} people<br>${RES.map(r=>`<span style="color:${RI[r].css}">${f0(b.stock[r])}</span>`).join(' · ')}`}
 const tot=Z();bases.forEach(b=>RES.forEach(r=>tot[r]+=b.stock[r]));
 const I=P.inv;
 $('res').innerHTML=`<div class="day"><span>Day ${S.day}</span><small>${NIGHT?'Night':S.time<.35?'Morning':S.time<.62?'Afternoon':'Evening'} · ${S.pausedU?'PAUSED':S.speed+'x'}</small></div>
 <div class="row"><span>Survivors</span><b>${c.length} / ${recruitCap()}</b></div><div class="row"><span>Bases</span><b>${bases.length} / 5</b></div>
 ${bases.length?`<div class="sm" style="margin:4px 0 2px">All stockpiles</div><div class="row">${RES.map(r=>`<span style="color:${RI[r].css}">${f0(tot[r])}</span>`).join('')}</div>`:''}
 <div class="sm" style="margin:6px 0 2px">${P.name==='You'?'Your':P.name+'\'s'} pack ${Math.round(wt(I))}/${carryCap(P)} · ammo ${P.ammo}</div><div class="row">${RES.filter(r=>r!=='ammo').map(r=>`<span style="color:${RI[r].css}">${RI[r].n} ${f0(I[r])}</span>`).join('')}</div>
 <div class="needs"><span>Food ${nbar(P.hun,ncol(P.hun))}</span><span>Water ${nbar(P.thi,ncol(P.thi))}</span><span>Sleep ${nbar(P.ene,ncol(P.ene))}</span></div>
 <div class="sm" style="margin-top:6px">${(()=>{const m=MS.find(m=>c.length<m[0]||bases.length<m[1]);return m?'Next: '+m[2]:'You run this city. Keep it fed.'})()}</div>`;
 const al=bases.flatMap(b=>b.alerts);if(P.hun<20)al.unshift('You are starving. Eat (food in your pack is eaten automatically).');if(P.thi<20)al.unshift('You are parched. Find water.');
 $('alerts').innerHTML=al.slice(0,6).map(a=>`<div>${a}</div>`).join('');
 $('fac').innerHTML='<h2 style="margin:0 0 4px;font-size:16px">Factions</h2>'+FL.map(f=>{const r=FAC[f].rep,w=Math.abs(r)/2;return`<div class="f"><div><b style="color:${FAC[f].css}">${FAC[f].name}</b><span class="s">${status(f)}</span></div><div class="rep"><i style="${r<0?'right:50%':'left:50%'};width:${w}%;background:${r<-25?'#e0573f':FAC[f].css}"></i></div></div>`}).join('');
 $('hpb').style.width=clamp(P.hp/P.max*100,0,100)+'%';$('hpn').textContent=`${P.name} · ${Math.round(P.hp)} hp${P.ammo<=0?' · OUT OF AMMO: melee':''}`;
 $('mode').textContent=(S.pausedU?'PAUSED · ':'')+(S.mode==='rts'?`COMMAND · ${sel.length} selected`:S.fp?'ON FOOT · FIRST PERSON':'ON FOOT')+(S.speed>1?` · ${S.speed}x`:'');
 $('hint').textContent=S.mode==='rts'?'Drag select · Right-click: move / attack / loot a building (Shift queues) / move into base · Q all · F follow · H hold · J back to job · C or crew bar take control · K crew · M ledger · L network · Tab back':`WASD move · Click shoot${S.lockFail?' · right-drag to look':''} · E talk/search/base · B base · T rally · G next crew · M ledger · L network · Space pause · 1-3 speed · Tab command`;
 if(!$('win').hidden&&(S.winT=(S.winT||0)+1)%3===0)renderWin(false);
 mm.drawImage(mmBg,0,0);for(const s of sites){if(!s.known)continue;mm.fillStyle=siteLeft(s)<.5?'#444':'#'+SITE[s.t].col.toString(16).padStart(6,'0');mm.fillRect((s.x+HALF)*k-2,(s.z+HALF)*k-2,4,4)}
 for(const b of bases){mm.fillStyle='#6fd36a';mm.fillRect((b.x+HALF)*k-6,(b.z+HALF)*k-6,12,12)}
 for(const e of ents){if(e.dead)continue;mm.fillStyle=e.zed?'#9b3a30':e.fac==='you'?(e.task&&e.task.k==='haul'?RI[e.task.r].css:'#8ff07f'):FAC[e.fac].css;const s=e.zed?2:3;mm.fillRect((e.x+HALF)*k-s/2,(e.z+HALF)*k-s/2,s,s)}
 mm.fillStyle='#fff';mm.beginPath();mm.arc((P.x+HALF)*k,(P.z+HALF)*k,4,0,7);mm.fill();
 if(S.mode==='rts'){mm.strokeStyle='#fff';const w=RC.h*1.2*k,h=RC.h*.9*k;mm.strokeRect((RC.x+HALF)*k-w/2,(RC.z+HALF)*k-h/2,w,h)}
 else{mm.strokeStyle='#fff';mm.beginPath();mm.moveTo((P.x+HALF)*k,(P.z+HALF)*k);mm.lineTo((P.x-Math.sin(yaw)*20+HALF)*k,(P.z-Math.cos(yaw)*20+HALF)*k);mm.stroke()}
 for(const e of ents)if(!e.dead&&e.fac==='you')packVis(e);crewBar()}

function crewBar(){const c=crew();$('crew').innerHTML=c.map(e=>`<button data-c="${e.id}" class="${e===P?'on':''}"><b>${e.name}</b><span class="nb"><i style="width:${e.hp/e.max*100}%;background:${ncol(e.hp/e.max*100)}"></i></span><small>${e===P?'You are here':(e.order&&e.order.t==='loot'?'Looting':e.status||JOBS[e.job])}</small></button>`).join('')}
$('crew').addEventListener('pointerdown',ev=>{const el=ev.target.closest('[data-c]');if(!el)return;const e=ents.find(x=>x.id==el.dataset.c);if(!e||e.dead)return;ev.preventDefault();
 if(S.mode==='rts'){RC.x=e.x;RC.z=e.z;if(S.lastCrew===e&&S.clock-S.lastCrewT<.6&&e!==P){possess(e);toggleMode();return}S.lastCrew=e;S.lastCrewT=S.clock;sel.forEach(x=>ring(x,false));sel=[e];ring(e,true)}
 else if(e!==P){possess(e);log(`You are now ${e.name}.`,'#6fd36a')}});
/* ================= start ================= */
P=spawn(false,'you',0,0);P.name='You';initCol(P);P.crew=true;P.trait='Tough';P.max=P.hp=120;P.ammo=60;P.amax=150;P.hun=P.thi=80;P.ene=90;P.inv.food=4;P.inv.water=4;P.inv.scrap=12;P.inv.meds=1;
[[8,6],[-9,4],[4,-12]].forEach(([x,z])=>spawn(false,'drifters',x,z,{t:'wander',r:8}));
for(const f of FL.slice(0,3)){const h=FAC[f].home;for(let i=0;i<7;i++){const p=freePt(h.x,h.z,10);spawn(false,f,p.x,p.z)}}
for(let i=0;i<10;i++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);spawn(false,'drifters',p.x,p.z,{t:'wander',r:30})}
for(let i=0;i<55;i++){const p=freePt(R(-HALF,HALF),R(-HALF,HALF),5);if(Math.hypot(p.x,p.z)>45)spawn(true,'z',p.x,p.z)}
log('Signposts mark buildings worth searching. Walk up to one and press E.');log('Three drifters are camped nearby. Recruit them with E.');log('You have 12 scrap. Press B to found your first base.');
$('go').addEventListener('click',()=>{$('start').style.display='none';S.menu=false;initAudio();lockMouse()});
function clearSpot(x,z){return !solid(x,z,4)&&[0,1,2,3,4,5,6,7].filter(i=>solid(x+Math.cos(i*.785)*7,z+Math.sin(i*.785)*7,1)).length<=2}
function lateGame(){
 const cand=[];for(let i=1;i<10;i++)for(let j=1;j<10;j++){const x=-HALF+i*CELL,z=-HALF+j*CELL;if(Math.hypot(x,z)<150&&!blocked(x,z,12)&&clearSpot(x,z))cand.push({x,z})}
 cand.sort((a,b)=>Math.hypot(a.x,a.z)-Math.hypot(b.x,b.z));const spots=[];for(const c of cand)if(spots.length<4&&spots.every(s=>dist(s,c)>=60))spots.push(c);
 const PLAN=[['storage','beds','beds','workshop','infirmary','tower','storage','beds'],['garden','garden','well','well','beds','storage','beds','tower'],['garden','well','beds','beds','tower','garden','well','storage'],['workshop','storage','beds','beds','well','garden','tower','infirmary']];
 const JOBS4=[{guard:3,craft:2,medic:1,haul:3,build:1},{farm:5,water:3,guard:2,haul:1,build:1},{farm:3,water:2,guard:2,scav:2,build:1},{scav:4,craft:2,guard:2,haul:2,farm:1}];
 const STOCK=[{food:70,water:60,scrap:90,ammo:600,meds:14},{food:110,water:90,scrap:25,ammo:150,meds:4},{food:60,water:70,scrap:30,ammo:160,meds:4},{food:40,water:40,scrap:120,ammo:400,meds:8}];
 const bs=spots.map((sp,i)=>{const b=newBase(sp.x,sp.z);b.lvl=3;b.wall=null;for(const t of PLAN[i]){placeFac(b,t);const f=b.fac[b.fac.length-1];if(f&&f.t===t){f.built=true;f.prog=FT[t].work;f.paid=FT[t].cost}}
  Object.assign(b.stock,STOCK[i]);b.morale=70;buildBase(b);return b});
 bs[3].recipe='ammo';bs[2].scavPri='scrap';bs[1].pri=1;
 // drifters near start become colonists too
 for(const e of ents)if(!e.dead&&e.fac==='drifters'&&Math.hypot(e.x,e.z)<20){e.dead=true;scene.remove(e.m)}
 let crewN=0;
 bs.forEach((b,i)=>{for(const [job,n] of Object.entries(JOBS4[i]))for(let k=0;k<n;k++){const p=freePt(b.x,b.z,6);const e=spawn(false,'you',p.x,p.z);initCol(e);e.home=b;e.job=job;e.ammo=40;e.hun=R(60,90);e.thi=R(60,90);e.ene=R(60,90);
  for(const sk in e.sk)e.sk[sk]+=R(0,2);if(crewN<5&&(job==='guard'||job==='scav')&&i<3){e.crew=true;e.job='follow';crewN++}}});
 P.x=bs[0].x+3;P.z=bs[0].z+3;P.home=bs[0];P.ammo=150;P.inv={food:4,water:4,scrap:10,ammo:0,meds:3};
 colony().filter(e=>e.crew&&e!==P).forEach(e=>{const p=freePt(P.x,P.z,5);e.x=p.x;e.z=p.z;e.home=bs[0]});
 // the city near the colony is picked over; scouted
 for(const s of sites){const d=Math.min(...bs.map(b=>dist(b,s)));if(d<90){s.known=true;if(Math.random()<.6)for(const r of RES)s.stock[r]=Math.floor(s.stock[r]*R(0,.35));siteUpdate(s)}}
 S.day=8;S.time=.3;S.hordeDay=0;FAC.wardens.rep=45;FAC.scrappers.rep=30;FAC.drifters.rep=10;S.kills=412;
 for(const b of bs)computeTargets(b);
 $('log').innerHTML='';LOGALL.length=0;
 log('Day 8. Four walls, forty mouths. Press M for the ledger, L for the supply network, Tab to command.','#6fd36a');
 log('Your crew of five is with you at the Rooftop. Click them in the crew bar to swap in, G to cycle.');
}
$('late').addEventListener('click',()=>{lateGame();$('start').style.display='none';S.menu=false;initAudio();lockMouse()});

addEventListener('resize',()=>{ren.setSize(innerWidth,innerHeight);cam.aspect=innerWidth/innerHeight;cam.updateProjectionMatrix()});
let last=performance.now();
function step(dt){if(S.menu||S.pausedU||S.talk)return;const n=S.speed;for(let i=0;i<n;i++)update(dt)}
function loop(now){requestAnimationFrame(loop);const dt=Math.min(.05,(now-last)/1000);last=now;step(dt);camUpdate(dt);ren.render(scene,cam);hud(dt)}
requestAnimationFrame(loop);
if(location.hash==='#debug')window.__H={LOGALL,S,get P(){return P},get ents(){return ents},bases,sites,FAC,newBase,placeFac,update,colony,residents,initCol,setFac,openWin,computeTargets,astar,toggleMode,setSel:a=>{sel=a}};
}
