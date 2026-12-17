'use strict';
/* ================= fortifications: the HQ's armour and the wall pieces you build =================
 harden(b) makes the HQ tougher in play (stronger doors and windows) and lists the props that
 fortify it, fitted to that building's own doors, windows and roof. draw() lays out those props
 plus every wall section, whose look depends on its tier (b.wb, TIER in bases.js) and whose
 height and missing pieces follow its health. Everything shares two instanced meshes. */
const FORT=(()=>{
 const K=KIT(14000,600),{box,cyl,frame}=K,bags=K.bags;
 const WDD=0x5a4230,WD=0x7a5a3a,WDL=0x9a7a52,RUST=0x7c5038,TIN=0x7e7f76,DARK=0x2a2622,STEEL=0x454a46,CONC=0xa8a296,BLOCK=0x9a968c,
  BAGS=BAGC,SHEETS=[0x7c5038,0x7e7f76,0x5e3c2a,0x4f6a66,0x8a7a5a,0x6e706a],GREEN=0x3f6a3a,HESCO=[0xb4a27a,0xae9c74,0xb9a780];
 const yawOut=(nx,nz)=>Math.atan2(nx,nz),hs=bhash;
 // razor wire: crossed loops along local x at height y
 function razor(x0,x1,y,z){for(let x=x0+.18;x<x1;x+=.36){box(x,y,z,.02,.42,.42,0x55524c,.785);box(x+.18,y,z,.02,.42,.42,0x6a665e,0,0,0)}
  box((x0+x1)/2,y+.2,z,x1-x0,.02,.02,0x55524c)}

 /* ---- the HQ ---- */
 function harden(b){const H=b.hq;if(!H)return;const t=b.lvl;
  for(const w of wins)if(w.B===H)w.hp=Math.max(w.hp,w.lv===0?30+25*t:15+10*t);
  for(const d of doors)if(d.B===H&&d.ext){const m=150+120*t;if(!d.broken){d.max=m;d.hp=Math.max(d.hp,m)}}}
 const outN=(H,o)=>o.horiz?[0,Math.sign(o.z-H.z)||1]:[Math.sign(o.x-H.x)||1,0];
 function hq(b){const H=b.hq,t=b.lvl;if(!H)return;const M=MODELS.find(m=>m.name===H.model)||{},top=H.nf*FH;
  // windows: boards or steel plates below; sandbags on upper sills
  for(const w of wins){if(w.B!==H)continue;const[nx,nz]=outN(H,w);frame(w.x+nx*.15,w.z+nz*.15,yawOut(nx,nz),w.lv*FH);const k=w.id*7;
   if(w.lv===0){if(t<3){for(let i=0;i<3;i++)box((hs(k,i)-.5)*.1,1.12+i*.36,.05,w.w+.3,.14,.04,[WD,WDL,WDD][(i+k)%3],0,0,(hs(k,i+4)-.5)*.16)}
     else{box(0,.9,.04,w.w+.24,1.3,.05,STEEL);box(0,1.55,.075,w.w*.6,.07,.02,DARK);for(const s of[-1,1])box(s*(w.w/2+.05),.95,.08,.05,1.2,.03,0x5a5e58)}
    if(t>=2)bags(0,.5,w.w+.7,t>=4?7:5,0,k)}
   else if(t>=5){box(0,.9,.04,w.w+.2,1.2,.05,STEEL);box(0,1.5,.075,w.w*.5,.06,.02,DARK)}
   else if(t>=2){box(0,.88,.3,w.w+.3,.07,.55,WDD);bags(0,.32,w.w+.1,2,.95,k)}}
  // outside doors: a sandbag chicane, a banner and a lamp
  for(const d of doors){if(d.B!==H||!d.ext||d.lv!==0)continue;const[nx,nz]=outN(H,d);frame(d.x+nx*.15,d.z+nz*.15,yawOut(nx,nz));const k=d.id*13,rows=t>=6?8:t>=2?6:4,L=d.w+2;
   bags(.7,2.1,L,rows,0,k);
   const ex=.7+L/2-.17;for(let r=0;r<rows;r++)for(let i=0;i<3;i++)box(ex,r*.15,2.1-.3-.56*i-(r%2?.28:0),.34,.15,.53,BAGS[(r+i+k)%4]);
   box(0,2.42,.04,.95,.55,.03,GREEN);box(0,2.56,.06,.3,.26,.02,0xd8d0b0);box(d.w/2+.45,2.35,.1,.22,.16,.22,0xffe2a0);
   if(t>=3){box(-d.w/2-.9,0,.6,.9,.7,.7,0x6a6a5e);box(-d.w/2-.9,.7,.75,.12,.5,.12,DARK)}}
  // roof: a flag on the ridge; sandbag nests on a flat roof
  frame(H.x,H.z,0,top);const gab=M.roof==='gable',rise=gab?Math.min(2.4,Math.min(H.hw,H.hd)*.5):0;
  box(0,0,0,.1,rise+3.2,.1,0x6a665e);box(.75,rise+2.3,0,1.4,.8,.03,GREEN);box(.75,rise+2.6,.02,.4,.3,.01,0xd8d0b0);
  if(!gab&&t>=2)for(const[sx,sz]of[[1,1],[-1,-1]]){frame(H.x+sx*(H.hw-1.6),H.z+sz*(H.hd-.6),sz>0?0:Math.PI,top);bags(0,0,2.6,4,0,H.id+sx);
    frame(H.x+sx*(H.hw-.6),H.z+sz*(H.hd-1.6),sx>0?Math.PI/2:-Math.PI/2,top);bags(-.2,0,2.2,4,0,H.id+5)}
  // floodlights at two corners, a generator and stores by the HQ
  if(t>=2)for(const[sx,sz]of[[1,-1],[-1,1]]){frame(H.x+sx*(H.hw+1.6),H.z+sz*(H.hd+1.6),0);box(0,0,0,.14,4.6,.14,0x5a5a54);box(0,4.6,0,.7,.08,.12,0x5a5a54);
    for(const s of[-1,1])box(s*.25,4.45,0,.24,.2,.2,0xfff0c0)}
  frame(H.x+H.hw+1.2,H.z+H.hd*.3,Math.PI/2);box(0,0,0,1.2,.12,1.0,WDL);box(-.25,.12,0,.5,.5,.5,0x6a5a3a);box(.3,.12,0,.45,.6,.45,0x5a6a3a);box(.3,.72,0,.3,.3,.3,0x7a6a4a);
  cyl(-.3,.55,-.7,.28,.9,0x3a5a6a);if(t>=2){box(0,0,-1.6,1.1,.75,.7,0x4a5a3e);box(.35,.75,-1.6,.08,.4,.08,DARK)}
  // levels 7-10: HESCO blocks at the corners, a roof watch post, razor wire round the footprint, more lights
  if(t>=7)for(const[sx,sz]of[[1,1],[-1,-1]]){frame(H.x+sx*(H.hw+1.1),H.z+sz*(H.hd+1.1),0);for(const[ox,oz]of[[0,0],[-1.1*sx,0],[0,-1.1*sz]]){box(ox,0,oz,1.05,1.4,1.05,HESCO[(ox?1:0)+(oz?1:0)]);box(ox,1.4,oz,.95,.04,.95,0x6a5a40)}}
  if(t>=8){frame(H.x-H.hw*.4,H.z,0,top+rise*.6);for(const[sx,sz]of[[-1,-1],[1,-1],[-1,1],[1,1]])box(sx*.9,0,sz*.9,.12,2.4,.12,WDD);box(0,.9,0,2,.08,2,WD);
   for(const r of[0,Math.PI/2,Math.PI,-Math.PI/2]){frame(H.x-H.hw*.4+Math.sin(r)*.95,H.z+Math.cos(r)*.95,r,top+rise*.6+.98);bags(0,0,1.9,3,0,H.id+r*9)}
   frame(H.x-H.hw*.4,H.z,0,top+rise*.6);box(0,2.4,0,2.3,.06,2.3,RUST,.06)}
  if(t>=9){const g=2.6;for(const[x0,z0,x1,z1]of[[-1,-1,1,-1],[1,-1,1,1],[1,1,-1,1],[-1,1,-1,-1]]){const ax=H.x+x0*(H.hw+g),az=H.z+z0*(H.hd+g),bx=H.x+x1*(H.hw+g),bz=H.z+z1*(H.hd+g),L=Math.hypot(bx-ax,bz-az);
    frame(ax,az,Math.atan2(-(bz-az)/L,(bx-ax)/L));K.ground(true);const ux=(bx-ax)/L,uz=(bz-az)/L;for(let x=0;x<L-.5;x+=3){const x2=Math.min(L,x+3),mx=ax+ux*(x+x2)/2,mz=az+uz*(x+x2)/2;if(doors.some(d=>d.B===H&&d.ext&&d.lv===0&&Math.hypot(d.x-mx,d.z-mz)<4))continue;box(x,0,0,.06,.9,.06,0x4a4a44);razor(x,x2,.25,0)}K.ground(false)}}
  if(t>=10)for(const[sx,sz]of[[1,1],[-1,-1]]){frame(H.x+sx*(H.hw+1.6),H.z-sz*(H.hd+1.6),0);box(0,0,0,.14,5.2,.14,0x5a5a54);box(0,5.2,0,.7,.08,.12,0x5a5a54);for(const v of[-1,1])box(v*.25,5.05,0,.24,.2,.2,0xfff0c0)}}

 /* ---- wall sections by tier ---- */
 function section(s,i,t,hp){if(!t)return;const L=Math.hypot(s.x1-s.x0,s.z1-s.z0),ux=(s.x1-s.x0)/L,uz=(s.z1-s.z0)/L;
  frame(s.x0,s.z0,Math.atan2(-uz,ux));const f=Math.max(.18,hp),gone=k=>hs(i*97+k,9)<(1-hp)*.65,k0=i*131;
  if(hp<=0){for(let j=0;j<4;j++)box(L*(j+.5)/4,0,(hs(k0,j)-.5)*.6,.7,.25,.5,[WDD,BLOCK,RUST,CONC][t%4],0,hs(k0,j+5)*3,0);return}
  // sandbags (tier 6): a placeholder box until the sandbag asset arrives
  if(t===6){box(L/2,0,0,L+.05,(s.h||.85)*f,s.th||.6,BAGS[i%4]);return}
  if(s.gate){const post=[WDD,WDD,STEEL,BLOCK,BAGS[0],CONC][t];for(const x of[0,L])box(x,0,0,t>=3?.6:.28,t>=3?3.1:2.6,t>=3?.6:.28,post);
   const lc=t===1?WD:t===2?RUST:0x3f4a3a;for(const sd of[0,1]){const x0=sd?L/2+.04:.2,x1=sd?L-.2:L/2-.04,w=x1-x0;box((x0+x1)/2,.08,0,w,2.2*f,.08,lc);
    if(t===1){box((x0+x1)/2,.3,.06,Math.hypot(w,1.6),.12,.04,WDD,0,0,Math.atan2(1.6,w)*(sd?1:-1));box((x0+x1)/2,1.9*f,.06,w,.12,.05,WDD)}
    else for(let y=.5;y<2.2*f;y+=.55)box((x0+x1)/2,y,.06,w,.07,.03,t===2?0x5e3c2a:0x2f3a2c)}
   if(t>=3)razor(0,L,3.1,0);return}
  if(t===1){const np=Math.max(1,Math.ceil(L/2));for(let j=0;j<=np;j++)box(L*j/np,0,-.12,.2,2.4*f,.2,WDD);
   box(L/2,.45*f,-.24,L,.1,.08,WD);box(L/2,1.6*f,-.24,L,.1,.08,WD);
   for(let x=.16,j=0;x<L;x+=.32,j++){if(gone(j))continue;const h=(2.05+hs(k0,j)*.3)*f,c=[WD,WDL,WDD,0x8a6a46][Math.floor(hs(k0,j+40)*4)];
    box(x,0,0,.3,h,.1,c,0,0,(hs(k0,j+80)-.5)*.04);box(x,h-.1,0,.2,.2,.08,c,0,0,.785)}}
  else if(t===2){const np=Math.max(1,Math.ceil(L/2.2));for(let j=0;j<=np;j++)box(L*j/np,0,-.1,.1,2.6*f,.1,0x4a4a44);
   for(let x=0,j=0;x<L-.1;j++){const w=Math.min(L-x,1.0+hs(k0,j)*.4);if(!gone(j))box(x+w/2,.05,(j%2)*.03,w+.08,(2.1+hs(k0,j+20)*.35)*f,.04,SHEETS[Math.floor(hs(k0,j+60)*6)],0,0,(hs(k0,j+30)-.5)*.05);x+=w}
   if(hp>.5){box(L/2,2.55,-.08,L,.015,.015,0x3a3834);box(L/2,2.42,-.08,L,.015,.015,0x3a3834)}}
  else if(t===3){box(L/2,0,0,L+.02,2.7*f,.32,BLOCK);box(L/2,0,.17,L,.28,.02,0x7a7468);if(hp>.4)box(L/2,2.7*f,0,L+.05,.08,.4,0x86827a);
   for(const x of[0,L])box(x,0,0,.46,2.85*f,.46,0x8e8a80);for(let j=0;j<4;j++)if(gone(j))box(L*(j+.5)/4,2.2*f-.6,.17,.6,.5,.02,DARK);if(hp>.6)razor(.25,L-.25,2.8,0)}
  else if(t===4){const n=Math.max(1,Math.round(L/1.1)),w=L/n;for(let j=0;j<n;j++)for(let l=0;l<2;l++){if(l&&gone(j))continue;const h=1.4*(l?Math.min(1,f*1.3):Math.max(.6,f));
    box(w*(j+.5),l*1.4,l*-.1,w-.03,h,1.1,HESCO[Math.floor(hs(k0,j*3+l)*3)]);box(w*(j+.5),l*1.4+h,l*-.1,w-.12,.04,1.0,0x6a5a40);box(w*j+.03,l*1.4,.56-l*.1,.04,h,.02,0x5a5a50)}
   if(hp>.6)razor(.25,L-.25,2.9,-.2)}
  else{const n=Math.max(1,Math.round(L/1.5)),w=L/n,fac=FAC.you.col;for(let j=0;j<n;j++){if(gone(j)&&hp<.7)continue;const h=3.6*f,c=hs(k0,j)<.5?CONC:0x9e988a;
    box(w*(j+.5),0,0,w-.05,.5,.9,c);box(w*(j+.5),0,0,w-.05,h,.3,c);if(hp>.5)box(w*(j+.5),2.3,.16,w-.05,.28,.01,fac);if(hs(k0,j+9)<.3)box(w*(j+.5),.5,.16,w*.5,.9,.01,0x6e685c)}
   if(hp>.6)razor(.25,L-.25,3.7,0)}}

 // a trench piece (placeholder): the dark cut, spoil in front (parapet) and behind (parados), rising as it is dug
 function trench(s,k){const L=Math.hypot(s.x1-s.x0,s.z1-s.z0);if(L<.05)return;const ux=(s.x1-s.x0)/L,uz=(s.z1-s.z0)/L,fs=s.fs||1,w=s.w;frame(s.x0,s.z0,Math.atan2(-uz,ux));
  box(L/2,.01,0,L+.1,.05,w,k>=1?0x2a2218:0x8a7a58);if(s.par)box(L/2,0,fs*(w/2+.4),L+.1,s.par*k,.8,0x6a5a3e);if(s.pad)box(L/2,0,-fs*(w/2+.35),L+.1,s.pad*k,.7,0x6a5a3e);
  // ends: a sandbag wall across a closed end, a dirt ramp at an open one
  for(const[c,x,d]of[[s.c0,0,1],[s.c1,L,-1]]){if(c==='bags')box(x+d*.3,0,0,.6,.75*k,w+.5,BAGS[1]);else if(c==='ramp')box(x+d*.7,-.12,0,1.5,.08,w*.9,0x9a8a62,0,0,-d*.22)}}
 function draw(){K.begin();for(const b of bases){if(!b.secs)continue;K.ground(false);hq(b);K.ground(true);b.secs.forEach((s,i)=>section(s,i,b.wb[i],b.wall[i]/wallMax(b)));
  for(const f of b.fac)if(f.t==='trench')trench(f.seg,f.built?1:Math.max(.05,f.prog/FT.trench.work));
  // pieces still being built rise with their progress (seeded apart from built sections)
  for(const f of b.fac)if(f.seg&&!f.built&&f.t!=='trench'){const s={...f.seg,gate:f.t==='gate'};section(s,1000+b.fac.indexOf(f),f.t==='bags'?6:f.tier||1,Math.max(.05,f.prog/FT[f.t].work)*.999)}}K.end()}
 return{draw,harden,outN,get parts(){return K.n}}})();
