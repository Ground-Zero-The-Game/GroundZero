'use strict';
/* ================= base buildings: models, construction stages, drawing =================
 Each building type in FT has a model: a list of parts (boxes and cylinders) in the building's
 own frame. Local +z is the front (door, open side, workbench), and it faces the base's flag.
 All buildings of every base share two instanced meshes, so this costs two draw calls in total.
 A building under construction rises from its pad, clipped at a height that follows its progress,
 inside a wooden scaffold. */
const BLD=(()=>{
 // palette: warm, hand-painted
 const WD=0x8a6a46,WD2=0x7a5a3a,WDD=0x5a4230,WDL=0xa8885a,RUST=0x7c5038,RUST2=0x5e3c2a,TIN=0x7e7f76,TIN2=0x6e706a,
  CAN=0xd8ccb0,RED=0xb0382e,SOIL=0x4a3624,LEAF=0x5f8a3a,LEAF2=0x7aa04a,CONC=0x8c867a,TARP=0x4a6a7a,WATER=0x3a7aa0,DIRT=0x6a5a44,DARK=0x2a2420;
 // B: box with its BOTTOM at y (rotated parts: y is centre minus h/2). C: upright cylinder.
 const B=(x,y,z,w,h,d,c,rx=0,ry=0,rz=0)=>({g:0,x,y,z,w,h,d,c,rx,ry,rz});
 const C=(x,y,z,r,h,c)=>({g:1,x,y,z,w:r*2,h,d:r*2,c,rx:0,ry:0,rz:0});
 const PAD=(w,d)=>B(0,0,0,w,.12,d,DIRT);

 const M={};
 M.storage=()=>{const p=[PAD(4.2,3.8),B(0,.12,0,3.6,.1,3.2,CONC),
   B(0,.22,-1.55,3.6,2.4,.1,RUST),B(-1.75,.22,0,.1,2.4,3.2,TIN2),B(1.75,.22,0,.1,2.4,3.2,TIN2),
   B(-1.45,.22,1.55,.7,2.4,.1,RUST),B(1.45,.22,1.55,.7,2.4,.1,RUST),B(0,1.92,1.55,2.2,.7,.1,RUST),
   B(0,.22,1.45,2.0,1.7,.04,DARK),B(0,1.22,1.53,2.0,.7,.06,TIN),B(0,1.18,1.56,2.0,.06,.06,TIN2),
   B(0,2.5,0,3.95,.08,3.7,TIN,.1),
   B(1.35,.12,2.15,.6,.6,.6,WDL),B(1.4,.72,2.15,.45,.45,.45,WD),B(.75,.12,2.2,.5,.45,.5,WD2),
   C(-1.5,.12,2.15,.28,.85,RUST),C(-.92,.12,2.2,.28,.85,TARP)];
  for(let z=-1.3;z<=1.31;z+=.43)for(const s of[-1,1])p.push(B(s*1.81,.22,z,.03,2.4,.1,RUST2));
  return p};
 M.beds=()=>{const p=[PAD(4.2,3.8),B(0,.12,0,3.6,.25,3.0,WDD),
   B(0,.37,-1.45,3.6,2.0,.12,WD),B(-1.74,.37,0,.12,2.0,3.0,WD2),B(1.74,.37,0,.12,2.0,3.0,WD2),B(0,.37,1.45,3.6,2.0,.12,WD),
   B(-.8,.37,1.52,.9,1.75,.04,WDD),B(-.48,1.2,1.55,.08,.08,.04,0xc8a060),
   B(.85,1.05,1.52,1.0,.65,.04,DARK),B(.85,1.0,1.55,1.15,.07,.06,WDL),B(.85,1.72,1.55,1.15,.07,.06,WDL),B(.85,1.05,1.55,.06,.65,.04,WDL),
   B(-1.81,1.05,0,.04,.65,1.0,DARK),B(1.81,1.05,0,.04,.65,1.0,DARK),
   B(0,2.37,1.45,3.1,.35,.12,WD2),B(0,2.72,1.45,2.0,.35,.12,WD2),B(0,3.07,1.45,.9,.3,.12,WD2),
   B(0,2.37,-1.45,3.1,.35,.12,WD2),B(0,2.72,-1.45,2.0,.35,.12,WD2),B(0,3.07,-1.45,.9,.3,.12,WD2),
   B(0,2.83,.83,4.0,.1,1.95,RUST,.55),B(0,2.83,-.83,4.0,.1,1.95,RUST,-.55),B(0,3.36,0,4.0,.1,.18,RUST2),
   C(1.2,2.7,-.7,.12,1.3,TIN2),B(1.0,.12,2.0,1.2,.42,.35,WDL)];
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*1.74,.37,sz*1.45,.18,2.0,.18,WDD));
  return p};
 M.garden=()=>{const p=[PAD(4.2,4.0)];
  [-1.15,0,1.15].forEach((z,j)=>{p.push(B(0,.12,z,3.2,.35,.75,WD2),B(0,.47,z,3.0,.04,.6,SOIL));
   for(let i=0;i<6;i++){const x=-1.25+i*.5,tall=(i+j)%3===0;p.push(B(x,.51,z,tall?.22:.32,tall?.7:.3+((i*7+j)%3)*.06,tall?.22:.32,(i+j)%2?LEAF:LEAF2));
    if(tall)p.push(B(x,1.0,z,.12,.14,.12,0xd8b25a))}});
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*1.85,.12,sz*1.8,.12,.9,.12,WDD));
  p.push(B(0,.68,-1.8,3.7,.06,.06,WDL),B(-1.85,.68,0,.06,.06,3.6,WDL),B(1.85,.68,0,.06,.06,3.6,WDL),
   C(1.65,.12,2.0,.28,.85,TARP),C(1.65,.97,2.0,.29,.05,TIN2),
   B(-1.55,.12,-1.75,.08,1.8,.08,WDD),B(-1.55,1.35,-1.75,.9,.06,.06,WDD),B(-1.55,1.1,-1.75,.32,.5,.18,0x8a5a3a),
   B(-1.55,1.62,-1.75,.24,.24,.24,CAN),B(-1.55,1.86,-1.75,.42,.05,.42,0x6a5a3a),B(-1.55,1.91,-1.75,.24,.14,.24,0x6a5a3a));
  return p};
 M.well=()=>{const p=[PAD(3.4,3.6)];
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*.8,.12,sz*.8,.14,2.0,.14,WDD));
  for(const s of[-1,1]){p.push(B(0,1.06,s*.8,2.0,.08,.08,WD,0,0,s*.75),B(s*.8,1.06,0,.08,.08,2.0,WD,s*.75))}
  p.push(B(0,2.12,0,1.9,.12,1.9,WD),C(0,2.24,0,.75,1.3,0x5a7a8a),C(0,2.45,0,.77,.07,TIN2),C(0,3.25,0,.77,.07,TIN2),C(0,3.54,0,.5,.06,TIN2));
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*1.15,2.24,sz*1.15,.07,1.75,.07,WDD));
  p.push(B(0,3.68,.75,2.5,.05,1.1,TARP,-.45),B(0,3.68,-.75,2.5,.05,1.1,TARP,.45),B(.75,3.68,0,1.1,.05,2.5,TARP,0,0,.45),B(-.75,3.68,0,1.1,.05,2.5,TARP,0,0,-.45),
   B(.55,.5,.55,.09,1.75,.09,TIN2),B(.55,.5,1.05,.09,.09,1.0,TIN2),
   B(0,.12,1.45,1.6,.4,.5,WD2),B(0,.5,1.45,1.45,.03,.38,WATER),
   B(-1.15,.12,1.3,.32,.45,.2,0x8a3a2a),B(-1.15,.57,1.3,.1,.08,.05,0x8a3a2a),B(-.72,.12,1.35,.32,.45,.2,0x5a6a3a));
  return p};
 M.workshop=()=>{const p=[PAD(4.4,3.8),B(0,.12,0,3.8,.08,3.2,CONC),
   B(0,.2,-1.55,3.8,2.5,.1,WD),B(-1.85,.2,-.3,.1,2.35,2.6,WD2),B(1.85,.2,-.3,.1,2.35,2.6,WD2),
   B(-1.85,.2,1.5,.15,2.25,.15,WDD),B(1.85,.2,1.5,.15,2.25,.15,WDD),B(0,2.3,1.5,3.85,.15,.15,WDD),
   B(0,2.5,0,4.3,.08,3.8,RUST,.08),
   B(0,.95,-1.1,2.6,.1,.7,WDL),B(0,.25,-1.1,2.4,.06,.6,WD2),
   B(.9,1.05,-.85,.2,.18,.25,TIN2),B(-.5,1.05,-1.2,.5,.12,.3,0x7a6a4a),
   B(0,1.3,-1.48,2.2,.9,.04,0xa08860),B(-.7,1.45,-1.45,.06,.5,.03,TIN2),B(-.45,1.65,-1.45,.35,.06,.03,TIN2),
   B(.1,1.4,-1.45,.55,.2,.02,0xb0b0a8),B(.6,1.45,-1.45,.08,.45,.03,RED),
   B(-1.45,.2,0,.4,1.15,.4,0x5a6a5a),B(-1.45,1.35,.08,.25,.2,.45,0x5a6a5a),
   B(0,2.08,0,.2,.14,.2,0xffd890),B(0,2.22,0,.02,.26,.02,DARK),
   B(1.35,.2,1.15,.8,.35,.6,TIN2,0,.4),B(1.3,.55,1.05,.55,.22,.4,RUST,0,-.3),C(1.55,.2,.25,.28,.8,RUST2)];
  for(const sx of[-1,1])for(const sz of[-1.4,-.8])p.push(B(sx*1.2,.2,sz,.1,.75,.1,WDD));
  return p};
 // blacksmith: the workshop shed with a brick forge and chimney, an anvil and a coal heap
 M.blacksmith=()=>{const p=M.workshop().filter(q=>!(q.c===0x5a6a5a));
  p.push(B(-1.25,.2,-.9,1.1,.85,1.0,0x6a3e32),B(-1.25,1.05,-.9,.8,.05,.6,0xff8a3a),B(-1.25,1.6,-.95,1.0,.5,.9,TIN2),
   B(-1.25,.2,-1.95,.7,3.6,.7,0x6a3e32),B(-1.25,3.8,-1.95,.85,.15,.85,0x523026),
   C(.2,.2,.6,.26,.6,WDD),B(.2,.8,.6,.6,.18,.22,0x454a46),B(.58,.86,.6,.28,.08,.12,0x454a46),C(1.0,.2,1.5,.3,.75,WDD),
   B(-1.5,.12,2.05,.9,.35,.7,0x222220,0,.3,0));return p};
 // barracks: a big squad tent with cots, footlockers and a rifle rack at the door
 M.barracks=()=>{const p=[PAD(4.4,4.6),B(0,.12,0,4.0,.05,4.2,0x5a5a48)],G=0x4e5638,G2=0x5a6240;
  p.push(B(-.95,1.38-.03,0,2.6,.06,4.3,G,0,0,.72),B(.95,1.38-.03,0,2.6,.06,4.3,G,0,0,-.72),B(0,.12,-2.1,3.6,1.0,.05,G2),B(0,1.12,-2.1,2.4,.7,.05,G2),B(0,1.82,-2.1,1.0,.5,.05,G2),
   B(-1.6,.12,2.1,.6,1.2,.05,G2),B(1.6,.12,2.1,.6,1.2,.05,G2),B(0,1.6,2.1,1.6,.6,.05,G2),B(0,2.38,0,.08,.08,4.5,WDD));
  for(const sx of[-1,1])for(let i=0;i<2;i++){const z=-1.2+i*1.5;p.push(B(sx*1.05,.17,z,.7,.4,1.3,0x6a6450),B(sx*1.05,.17,z-.85,.55,.3,.3,G2))}
  p.push(B(1.9,.12,2.5,1.0,.1,.3,WDD),B(1.6,.12,2.5,.06,1.1,.06,WDD),B(2.2,.12,2.5,.06,1.1,.06,WDD));for(let i=0;i<3;i++)p.push(B(1.65+i*.27,.22,2.45,.05,.95,.07,0x2a2a28,-.15));
  return p};
 M.infirmary=()=>{const p=[PAD(4.2,4.2),B(0,.12,0,3.6,.06,3.6,0xb8b0a0),
   B(-.87,1.27-.03,0,2.8,.06,3.5,CAN,0,0,.9),B(.87,1.27-.03,0,2.8,.06,3.5,CAN,0,0,-.9),B(0,2.33,0,.1,.1,3.8,WDD),
   B(0,.18,-1.72,3.2,.7,.05,CAN),B(0,.88,-1.72,2.2,.7,.05,CAN),B(0,1.58,-1.72,1.1,.65,.05,CAN),
   B(0,1.45,1.72,1.4,.45,.05,CAN),B(0,1.9,1.72,.7,.4,.05,CAN),
   B(-1.3,.18,1.72,.7,.9,.05,0xc8bc9c),B(1.3,.18,1.72,.7,.9,.05,0xc8bc9c),
   B(0,1.62,1.75,.42,.12,.03,RED),B(0,1.47,1.75,.12,.42,.03,RED),B(0,1.62,-1.75,.42,.12,.03,RED),B(0,1.47,-1.75,.12,.42,.03,RED),
   B(-1.0,.18,-.3,.65,.4,1.8,0x6a7a5a),B(-1.0,.58,-1.0,.5,.08,.3,0xf0ece0),
   B(1.0,.18,-.3,.65,.4,1.8,0x6a7a5a),B(1.0,.58,-1.0,.5,.08,.3,0xf0ece0),
   B(0,.18,-1.3,.6,.5,.4,0xe8e4d8),B(0,.42,-1.09,.24,.07,.02,RED),B(0,.355,-1.09,.07,.24,.02,RED),
   B(1.75,.12,2.0,.08,1.4,.08,WDD),B(1.75,1.52,2.0,.02,.02,.02,WDD)];
  for(const s of[-1,1])p.push(B(s*1.9,.12,1.9,.06,.06,.06,WDD),B(s*1.9,.12,-1.9,.06,.06,.06,WDD));
  return p};
 // research bench: a plank desk under a tin lean-to, a chalkboard, a radio set, books and a microscope
 // trench emplacement centre pieces (placeholders: the asset pass replaces these keys)
 // (emplacement models stand on their pit floor, local +z toward the enemy; trench.js digs and lines the pit)
 M.mortar=()=>[B(0,0,.1,.55,.07,.55,TIN2),B(0,.07,.32,.13,1.15,.13,0x2e322e,-.62),B(0,.07,.32,.16,.1,.16,0x2e322e,-.62),B(.14,0,-.2,.045,.62,.045,DARK,.35,0,-.2),B(-.14,0,-.2,.045,.62,.045,DARK,.35,0,.2),
   B(0,.55,-.12,.22,.08,.08,DARK),B(.85,0,-.55,.55,.3,.35,0x4a5236),B(.85,.3,-.55,.55,.3,.35,0x535c3c),B(-.8,0,-.6,.5,.28,.34,0x4a5236),B(-.6,0,.8,.18,.45,.18,0x6a6a5a)];
 M.mgpit=()=>[B(0,1.0,.85,1.2,.15,.42,0xb09a70),B(0,1.15,.85,1.0,.15,.4,0xa08a62),B(0,1.3,.75,.12,.14,1.15,0x26282a),B(0,1.34,1.25,.05,.05,.5,0x1e1e1e),B(.08,1.15,1.1,.03,.18,.03,DARK,.3),B(-.08,1.15,1.1,.03,.18,.03,DARK,.3),
   B(.12,1.34,.55,.14,.16,.18,0x3a3e36),B(0,1.32,.25,.1,.1,.3,0x3a2a1a),B(.55,0,-.3,.36,.24,.26,0x4a5236),B(-.5,0,.2,.4,.6,.4,0x5e5038)];
 // bunker: posts, a log roof at ground level with a firing slit at the front, earth heaped over it
 M.bunker=()=>{const p=[];for(const sx of[-1.3,1.3])for(const sz of[-1.0,1.0])p.push(B(sx,0,sz,.18,2.3,.18,0x4a3c2e));
  p.push(B(0,2.12,1.05,2.9,.18,.18,0x4a3c2e),B(0,2.12,-1.05,2.9,.18,.18,0x4a3c2e));
  for(let x=-1.6;x<=1.61;x+=.27)p.push(B(x,2.3,0,.26,.24,3.3,[0x5a4a38,0x6a5642,0x4e4032][Math.round((x+2)*3.7)%3]));
  p.push(B(0,2.0,1.3,3.0,.3,.06,0x1a1612),B(0,2.0,1.55,3.4,.3,.5,0x5e5038));
  // earth heaped on the roof: a flat top and four sloped sides
  const E1=0x5e5038,E2=0x66603c,Hm=.75,tw=1.5,td=1.3,ow=2.1,od=1.95,yb=2.5;
  p.push(B(0,yb,-.15,ow*2,.18,od*2,E1),B(0,yb+Hm-.1,-.15,tw*2,.2,td*2,E2));
  const sl=(run,ang)=>Math.hypot(run,Hm);
  p.push(B(0,yb+Hm/2-.15,-.15+(td+od)/2,ow*2-.2,.3,sl(od-td),E2,Math.atan2(Hm,od-td)),B(0,yb+Hm/2-.15,-.15-(td+od)/2,ow*2-.2,.3,sl(od-td),E2,-Math.atan2(Hm,od-td)));
  p.push(B((tw+ow)/2,yb+Hm/2-.15,-.15,sl(ow-tw),.3,od*2-.2,E1,0,0,-Math.atan2(Hm,ow-tw)),B(-(tw+ow)/2,yb+Hm/2-.15,-.15,sl(ow-tw),.3,od*2-.2,E1,0,0,Math.atan2(Hm,ow-tw)));
  p.push(B(0,.3,-.8,1.6,.08,.5,0x7a6a50),B(-.9,0,.6,.5,.35,.35,0x4a5236),B(.95,.5,.85,.6,.04,.3,0x7a6a50));
  return p};
 M.lab=()=>{const p=[PAD(4.4,3.8),B(0,.12,0,4.0,.08,3.4,WDD),
   B(-1.9,.2,-1.5,.14,2.6,.14,WDD),B(1.9,.2,-1.5,.14,2.6,.14,WDD),B(-1.9,.2,1.4,.14,2.0,.14,WDD),B(1.9,.2,1.4,.14,2.0,.14,WDD),
   B(0,2.45,-.05,4.3,.06,3.4,TIN,-.18),B(0,.2,-1.6,3.8,2.3,.06,TIN2),
   B(0,.95,-1.1,3.2,.08,.9,WDL),B(-1.4,.2,-1.1,.08,.75,.8,WD2),B(1.4,.2,-1.1,.08,.75,.8,WD2),
   B(0,1.25,-1.55,1.8,1.0,.04,0x2e3a32),B(0,1.2,-1.53,1.9,.06,.06,WD),B(-.3,1.55,-1.52,.6,.02,.01,0xd8d0b0),B(.35,1.4,-1.52,.4,.02,.01,0xd8d0b0),
   B(-1.0,1.03,-1.15,.5,.3,.32,0x4a5236),B(-1.05,1.1,-.98,.3,.1,.01,0x2a2420),B(-1.18,1.33,-1.2,.02,.6,.02,DARK),
   B(.2,1.03,-1.0,.4,.06,.3,0xe8e0c8),B(.25,1.09,-1.0,.36,.05,.26,0xd8d0b0),B(.9,1.03,-1.2,.12,.3,.12,0x3a3e44),B(.9,1.33,-1.15,.05,.18,.05,0x3a3e44),
   B(1.2,1.03,-.95,.08,.22,.08,0x6aa0b0),B(1.32,1.03,-.95,.08,.16,.08,0x8ab070),
   B(-1.1,.2,.3,.5,.45,.5,WD),B(.9,.2,.3,.5,.45,.5,WD),B(1.6,.2,1.0,.6,1.2,.4,WD2),B(1.6,.6,1.2,.5,.04,.02,RED),B(1.6,.9,1.2,.5,.04,.02,TARP)];
  return p};
 // radio tower: a lattice mast with guy wires, a dish and a red beacon, beside an equipment shed
 M.radio=()=>{const p=[PAD(5.0,4.4),B(1.4,.12,.6,1.8,2.0,1.6,TIN2),B(1.4,2.12,.6,2.0,.08,1.8,TIN),B(1.4,.12,1.41,.7,1.7,.04,DARK),
   B(.6,.12,1.2,.5,.8,.4,0x4a5236),B(.6,.92,1.2,.04,.5,.04,DARK),B(2.4,.12,-.2,.4,.6,.4,0x3a5a6a)];
  const X=-.9,Z=-.6,H=11,w=.55;
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(X+sx*w/2,.12,Z+sz*w/2,.07,H,.07,0x9a9a94));
  for(let y=.6;y<H;y+=.9)for(const s of[-1,1]){p.push(B(X,.12+y,Z+s*w/2,w,.04,.04,0x8a8a84),B(X+s*w/2,.12+y,Z,.04,.04,w,0x8a8a84),
   B(X,.12+y-.42,Z+s*w/2,Math.hypot(w,.9),.03,.03,0x8a8a84,0,0,.9),B(X+s*w/2,.12+y-.42,Z,.03,.03,Math.hypot(w,.9),0x8a8a84,-.9))}
  p.push(B(X,.12+H,Z,.05,1.6,.05,DARK),B(X,.12+H+1.6,Z,.16,.16,.16,RED),B(X,.12+H*.55,Z,.3,.3,.3,DARK));
  // the dish: a shallow cone of panels on a yoke, tilted to the sky
  const dy=.12+H*.72,dx=X+.55;p.push(B(dx-.15,dy,Z,.3,.08,.08,DARK));
  for(let i=0;i<8;i++){const a=i/8*Math.PI*2;p.push(B(dx+.25,dy+Math.sin(a)*.45,Z+Math.cos(a)*.45,.05,.5,.36,0xd8d4c8,a,0,-.5))}
  p.push(B(dx+.2,dy-.05,Z,.12,.1,.12,0xd8d4c8),B(dx+.55,dy+.1,Z,.6,.03,.03,DARK,0,0,-.2));
  // guy wires to three anchors
  for(const a of[0,2.1,4.2]){const ax=X+Math.cos(a)*2.3,az=Z+Math.sin(a)*2.3,top=.12+H*.8,L=Math.hypot(2.3,top);
   p.push(B((X+ax)/2,.12+top/2-L/2,(Z+az)/2,.02,L,.02,0x3a3834,0,-a,Math.atan2(2.3,top)),B(ax,.12,az,.25,.15,.25,CONC))}
  return p};
 M.tower=()=>{const p=[PAD(3.0,3.0)];
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*1.0,.12,sz*1.0,.2,4.5,.2,WDD));
  for(const yc of[1.3,3.3])for(const s of[-1,1])for(const a of[-1,1])p.push(B(0,yc-.04,s*1.0,2.8,.08,.08,WD,0,0,a*.785),B(s*1.0,yc-.04,0,.08,.08,2.8,WD,a*.785));
  p.push(B(0,4.6,0,2.8,.15,2.8,WD),
   B(0,4.75,-1.35,2.8,.8,.08,WD2),B(-1.35,4.75,0,.08,.8,2.8,WD2),B(1.35,4.75,0,.08,.8,2.8,WD2),B(-.85,4.75,1.35,1.1,.8,.08,WD2),B(.85,4.75,1.35,1.1,.8,.08,WD2),
   B(.6,5.55,1.35,.5,.22,.3,0x8a7a5a),B(-.6,5.55,1.35,.5,.22,.3,0x7a6a4a),
   B(0,6.3,0,3.2,.1,3.2,RUST),B(0,6.4,0,2.2,.25,2.2,RUST2),B(0,6.65,0,1.0,.2,1.0,RUST),
   B(.85,5.55,-.85,.3,.25,.4,TIN2),B(.85,5.6,-.62,.24,.18,.04,0xfff0c0));
  for(const sx of[-1,1])for(const sz of[-1,1])p.push(B(sx*1.3,4.75,sz*1.3,.1,1.55,.1,WDD));
  for(const s of[-1,1])p.push(B(s*.25,.12,1.2,.06,4.6,.06,WDL));
  for(let y=.45;y<4.6;y+=.4)p.push(B(0,y,1.2,.5,.04,.05,WDL));
  return p};

 // compile each model once: part matrices in the building's frame, plus its height and footprint
 const D=new THREE.Object3D(),MB=new THREE.Matrix4(),MP=new THREE.Matrix4();
 const MODEL={};
 function compile(t){const parts=(M[t]||M.storage)();let top=0,fw=0,fd=0;
  for(const q of parts){q.m=new THREE.Matrix4();D.position.set(q.x,q.y+q.h/2,q.z);D.rotation.set(q.rx,q.ry,q.rz);D.scale.set(q.w,q.h,q.d);D.updateMatrix();q.m.copy(D.matrix);
   q.top=q.y+q.h;q.flat=!q.rx&&!q.rz;q.col=ccol(q.c);top=Math.max(top,q.top);fw=Math.max(fw,Math.abs(q.x)+q.w/2);fd=Math.max(fd,Math.abs(q.z)+q.d/2)}
  return MODEL[t]={parts,top,fw,fd}}
 const model=t=>MODEL[t]||compile(t);

 const IB=instanced(BOX,4000,true),IC=instanced(CYL,400,true);
 let nb=0,nc=0;
 function put(q,col){const I=q.g?IC:IB,n=q.g?nc++:nb++;if(n>=I.count0)return;MP.multiplyMatrices(MB,q.m);I.setMatrixAt(n,MP);I.setColorAt(n,col)}
 IB.count0=4000;IC.count0=400;
 const SCAF=ccol(0xc8a870);
 // angle that turns local +z (the front) toward the base's flag
 const facing=(b,f)=>f.ry!=null?f.ry:Math.atan2(b.x-f.x,b.z-f.z);
 function drawOne(b,f){if(f.conv||f.seg||f.wt||f.br||(f.emp&&!f.built))return;const md=model(f.t);MB.makeRotationY(facing(b,f));MB.setPosition(f.x,f.emp?GY0(f.x,f.z)-(f.pit?f.pit.dep:0):groundY(f.x,f.z),f.z);
  if(f.built){for(const q of md.parts)put(q,q.col);return}
  const k=clamp(f.prog/FT[f.t].work,0,1),cut=.12+k*(md.top-.12);
  for(const q of md.parts){if(q.y>=cut&&q.y>.01)continue;
   if(q.top<=cut||!q.flat){if(!q.flat&&q.y+q.h/2>cut)continue;put(q,q.col);continue}
   // part crosses the cut: show the part of it that is built so far
   const h=cut-q.y;D.position.set(q.x,q.y+h/2,q.z);D.rotation.set(0,q.ry,0);D.scale.set(q.w,h,q.d);D.updateMatrix();
   const I=q.g?IC:IB,n=q.g?nc++:nb++;if(n>=I.count0)continue;MP.multiplyMatrices(MB,D.matrix);I.setMatrixAt(n,MP);I.setColorAt(n,q.col)}
  // scaffold: corner poles and ledgers up to just above the work
  const sh=Math.min(md.top+.3,cut+1.4),w=md.fw+.15,d=md.fd+.15;
  const sc=(x,y,z,sw,shh,sd)=>{D.position.set(x,y+shh/2,z);D.rotation.set(0,0,0);D.scale.set(sw,shh,sd);D.updateMatrix();if(nb>=IB.count0)return;MP.multiplyMatrices(MB,D.matrix);IB.setMatrixAt(nb++,MP);IB.setColorAt(nb-1,SCAF)};
  for(const sx of[-1,1])for(const sz of[-1,1])sc(sx*w,.12,sz*d,.08,sh,.08);
  for(let y=1.1;y<sh;y+=1.2)for(const s of[-1,1]){sc(0,y,s*d,2*w,.06,.06);sc(s*w,y,0,.06,.06,2*d)}}
 function draw(){nb=nc=0;for(const b of bases)for(const f of b.fac)drawOne(b,f);
  IB.count=nb;IC.count=nc;for(const I of[IB,IC]){I.instanceMatrix.needsUpdate=true;if(I.instanceColor)I.instanceColor.needsUpdate=true}}
 // a building under construction redraws each time its progress moves by 5%
 function stale(){let s=false;for(const b of bases)for(const f of b.fac)if(!f.built){const q=Math.floor(f.prog/FT[f.t].work*20);if(q!==f._q){f._q=q;s=true}}return s}
 // where a worker stands to use a building: in front of it, spread out by id (a hook for colony.js)
 function spot(b,f,e){const a=facing(b,f),md=model(f.t),i=(e&&e.id||0)%3-1,fx=Math.sin(a),fz=Math.cos(a),
   r=f.t==='garden'||f.t==='infirmary'?0:md.fd*.55;
  return{x:f.x+fx*r+fz*i*.9,z:f.z+fz*r-fx*i*.9}}
 return{draw,stale,spot,model,facing,M}})();
