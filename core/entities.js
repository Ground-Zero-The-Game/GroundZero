'use strict';
/* ================= spatial hash: every "who is near me" question is local ================= */
const HC=8,HN=Math.ceil(HALF*2/HC)+2,HGRID=Array.from({length:HN*HN},()=>[]),HUSED=[];
const hix=x=>clamp(Math.floor((x+HALF)/HC),0,HN-1);
function hBuild(){for(const c of HUSED)c.length=0;HUSED.length=0;for(const e of ents){if(e.dead)continue;const c=HGRID[hix(e.x)*HN+hix(e.z)];if(!c.length)HUSED.push(c);c.push(e)}}
function hQuery(x,z,r){const out=[];const i0=hix(x-r),i1=hix(x+r),j0=hix(z-r),j1=hix(z+r);for(let i=i0;i<=i1;i++)for(let j=j0;j<=j1;j++){const c=HGRID[i*HN+j];for(let k=0;k<c.length;k++)out.push(c[k])}return out}

/* ================= entities (drawn instanced) ================= */
let ents=[],sel=[],P=null,uid=0;const COL=[];
const ZC=[0x4d5a3f,0x5a4b3e,0x3e4650,0x5c5547,0x473c3c];
function spawn(zed,fac,x,z,o){const e={id:uid++,zed,fac:zed?'z':fac,x,z,lv:0,y:0,B:null,hp:zed?60:100,max:zed?60:100,spd:zed?R(1.1,1.7):2.8,cd:0,tT:Math.random()*.3,tgt:null,order:o||null,
 name:zed?'':NAMES[uid%NAMES.length]+' '+'ABCDEFGHJKLMNPRSTVW'[Math.floor(Math.random()*19)]+'.',home:{x,z},face:0,ry:0,trust:R(-8,8),lx:x,lz:z,unst:0,side:1,hit:0,ph:Math.random()*6,alT:0,
 col:zed?ZC[uid%5]:FAC[fac].col};ents.push(e);return e}
function setFac(e,f){e.fac=f;e.col=FAC[f].col}
function initCol(e){e.job='follow';e.home=null;e.inv=e.inv||Z();e.ammo=e.ammo??30;e.amax=40;e.hun=R(55,85);e.thi=R(55,85);e.ene=R(60,95);
 e.trait=e.trait||pick(Object.keys(TRAITS));e.sk=e.sk||{shoot:R(0,2),scav:R(0,2),farm:R(0,2),craft:R(0,2)};e.task=null;e.status='';e.order=null;e.facRef=null;e.sleeping=false;e.team=null;e.route=null;e.oq=[];
 if(e.trait==='Tough'&&e.max<140){e.max+=40;e.hp+=40}if(e.trait==='Quick')e.spd*=1.15}
const first=e=>e.name.split(' ')[0];
const carryCap=e=>e===P?30:e.trait==='Packmule'?22:15;
const IR=instanced(new THREE.RingGeometry(.7,.86,20),900,false,true);
const RINGM=new THREE.Matrix4().makeRotationX(-Math.PI/2).setPosition(0,.08,0);
const M4=new THREE.Matrix4(),T4=new THREE.Matrix4(),QQ=new THREE.Quaternion(),EE=new THREE.Euler(),VV=new THREE.Vector3(),SV=new THREE.Vector3(),RC2=new THREE.Color();
const SKIN=ccol(0xd2a483),ZSKIN=ccol(0x8aa06a),GUN=ccol(0x1e1e1e);const PANTS=[0x2e3440,0x3a3a30,0x4a4038,0x2a2a2a,0x3c4a5a,0x5a4a3a].map(ccol),HAIR=[0x2a2018,0x4a3020,0x1a1a1a,0x8a6a40,0x6a6a6a,0x5a2a1a].map(ccol),LM=new THREE.Matrix4();
function packCalc(e){const w=wt(e.inv);e.packW=w;if(w<1)return;let br='scrap',bv=0;for(const r of RES){const v=e.inv[r]*RI[r].w;if(v>bv){bv=v;br=r}}e.packC=RI[br].c}
const MAXE=900;
