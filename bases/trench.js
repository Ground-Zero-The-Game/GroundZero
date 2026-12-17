'use strict';
/* ================= trenches dug into the ground =================
 A dug trench cuts a real hole in the land: the land material skips every pixel inside the trench
 outline (a mask texture painted from the dug pieces; world/terrain.js exposes the material as TER.mat).
 Below it sit the trench walls, floor and ramps, drawn in fort.js's shared prop batch.
 The look follows field trenches as dug in Ukraine: narrow and about 1.8 m deep, plank-and-post
 revetment, a mud floor with duckboards, low rounded spoil banks, sandbags at the firing spots.
 Pits (mortar, MG) are round holes lined with boards; a bunker is a boarded pit under a log roof
 buried in earth (its roof and contents are models in buildings.js).
 groundY(x,z) is wrapped so that it gives the trench floor inside a dug trench: people and zombies
 walk down into it. GY0 is the bare land, for anything that sits on the surface.
 TRL (bases.js) lists the dug shapes: {x0,z0,x1,z1,w,dep} runs, {...,ramp:true} ramps (depth fades
 to 0 at x1), {c:true,x,z,r,dep} round pits, {...,box:true} rectangular pits (bunkers). */
const GY0=groundY;
const TRENCH=(()=>{
 const BLEND=0x8a8450,MUD=0x3a3024,DUCK=0x7a6a50,PLANK=0x6b5a44,PLANK2=0x56493a,POST=0x4a3c2e,SOIL=0x5e5038,SOIL2=0x6a5c40,GRASSY=0x66603c,BAGY=0xa8946a;
 const segT=(s,x,z)=>{const vx=s.x1-s.x0,vz=s.z1-s.z0,L2=vx*vx+vz*vz||1,t=clamp(((x-s.x0)*vx+(z-s.z0)*vz)/L2,0,1);return{t,d:Math.hypot(x-s.x0-vx*t,z-s.z0-vz*t)}};
 // how deep the ground is dug at (x,z)
 function depth(x,z){let best=0;for(const s of TRL){
   if(s.c){if(Math.abs(x-s.x)<s.r&&Math.abs(z-s.z)<s.r&&Math.hypot(x-s.x,z-s.z)<s.r)best=Math.max(best,s.dep);continue}
   if((x<s.x0-3&&x<s.x1-3)||(x>s.x0+3&&x>s.x1+3)||(z<s.z0-3&&z<s.z1-3)||(z>s.z0+3&&z>s.z1+3))continue;
   const q=segT(s,x,z);if(q.d<s.w/2){const d=s.ramp?s.dep*(1-q.t):s.dep;if(d>best)best=d}}return best}
 groundY=function(x,z){const h=GY0(x,z);return TRL.length?h-depth(x,z):h};

 /* ---- the hole in the land ---- */
 const N=1024,CV=document.createElement('canvas');CV.width=CV.height=N;const CX=CV.getContext('2d');
 const TEX=new THREE.CanvasTexture(CV);TEX.minFilter=TEX.magFilter=THREE.LinearFilter;TEX.generateMipmaps=false;
 const U={uHole:{value:TEX},uHoleR:{value:new THREE.Vector4(0,0,1,0)}};
 function patch(){const m=TER.mat;if(!m||m._hole)return;m._hole=1;const ob=m.onBeforeCompile;
  m.onBeforeCompile=sh=>{ob(sh);Object.assign(sh.uniforms,U);sh.fragmentShader='uniform sampler2D uHole;uniform vec4 uHoleR;\n'+sh.fragmentShader.replace('#include <clipping_planes_fragment>',
   'if(uHoleR.w>0.){vec2 hu=vec2((vWP.x-uHoleR.x)/uHoleR.z,1.-(vWP.z-uHoleR.y)/uHoleR.z);if(hu.x>0.&&hu.x<1.&&hu.y>0.&&hu.y<1.&&texture2D(uHole,hu).r>.5)discard;}\n#include <clipping_planes_fragment>')};m.needsUpdate=true}
 function paint(){patch();if(!TRL.length){U.uHoleR.value.w=0;return}
  let x0=1e9,z0=1e9,x1=-1e9,z1=-1e9;const grow=(x,z,r)=>{x0=Math.min(x0,x-r);z0=Math.min(z0,z-r);x1=Math.max(x1,x+r);z1=Math.max(z1,z+r)};
  for(const s of TRL){if(s.c)grow(s.x,s.z,s.r);else{grow(s.x0,s.z0,s.w);grow(s.x1,s.z1,s.w)}}
  const size=Math.max(40,x1-x0+8,z1-z0+8),ox=(x0+x1)/2-size/2,oz=(z0+z1)/2-size/2,k=N/size;
  CX.fillStyle='#000';CX.fillRect(0,0,N,N);CX.fillStyle=CX.strokeStyle='#fff';CX.lineCap='butt';
  for(const s of TRL){CX.beginPath();if(s.c){CX.arc((s.x-ox)*k,(s.z-oz)*k,s.r*k,0,Math.PI*2);CX.fill()}else{CX.lineWidth=s.w*k;CX.moveTo((s.x0-ox)*k,(s.z0-oz)*k);CX.lineTo((s.x1-ox)*k,(s.z1-oz)*k);CX.stroke()}}
  TEX.needsUpdate=true;U.uHoleR.value.set(ox,oz,size,1)}

 /* ---- which shapes are dug: rebuilt from the bases each tick, repainted when they change ---- */
 let key='';
 function rebuild(){TRL.length=0;
  for(const b of bases)for(const f of b.fac){if(!f.built)continue;
   if(f.t==='trench'){const s=f.seg;TRL.push(s);const L=Math.hypot(s.x1-s.x0,s.z1-s.z0)||1,ux=(s.x1-s.x0)/L,uz=(s.z1-s.z0)/L;
    if(s.c0==='ramp')TRL.push({x0:s.x0,z0:s.z0,x1:s.x0-ux*1.8,z1:s.z0-uz*1.8,w:s.w,dep:s.dep,ramp:true});
    if(s.c1==='ramp')TRL.push({x0:s.x1,z0:s.z1,x1:s.x1+ux*1.8,z1:s.z1+uz*1.8,w:s.w,dep:s.dep,ramp:true})}
   else if(f.emp&&f.pit)TRL.push(f.pit)}
  let h=TRL.length;for(const s of TRL)h+=(s.c?s.x*3.1+s.z:s.x0*1.7+s.z1*2.3+(s.ramp?5:0));const k=h.toFixed(2);
  if(k!==key){key=k;paint();wallDirty=true}}

 /* ---- drawing, into fort.js's batch K ---- */
 // a run piece: built = the dug trench; not yet = a marked-out strip with spoil heaps growing
 function piece(K,s,k,seed,gaps){const L=Math.hypot(s.x1-s.x0,s.z1-s.z0);if(L<.05)return;const ux=(s.x1-s.x0)/L,uz=(s.z1-s.z0)/L,fs=s.fs||1,w=s.w,D=s.dep||1.8;
  const y=GY0((s.x0+s.x1)/2,(s.z0+s.z1)/2);K.frame(s.x0,s.z0,Math.atan2(-uz,ux),y);const B=K.box;
  if(k<1){B(L/2,.01,0,L+.1,.04,w,0x6a5a40);if(s.par)B(L/2,0,fs*(w/2+.45),L,s.par*k,.9,SOIL);if(s.pad)B(L/2,0,-fs*(w/2+.4),L,s.pad*k,.7,SOIL);return}
  const ex=w/2+.2,ex0=s.link?0:ex;
  // stretches of a wall or bank along x from a to c, leaving gaps where link trenches join on side sd
  const runs=(a,c,sd)=>{let out=[[a,c]];for(const g of gaps||[])if(g.sd===sd){const o=[];for(const[p,q]of out){if(g.x-g.hw>p)o.push([p,Math.min(q,g.x-g.hw)]);if(g.x+g.hw<q)o.push([Math.max(p,g.x+g.hw),q])}out=o}return out};
  // floor: mud, duckboard rails and slats
  B((L+ex-ex0)/2,-D-.06,0,L+ex+ex0,.06,w+.1,MUD);for(const r of[-.2,.2])B(L/2,-D,r,L+.1,.06,.07,PLANK2);for(let x=.12;x<L;x+=.32)B(x,-D+.06,0,.13,.03,.6,DUCK);
  // revetment: boards on both walls, posts every metre, two walers
  for(const sd of[-1,1]){for(const[a,c]of runs(-ex0,L+ex,sd)){B((a+c)/2,-D-.05,sd*(w/2+.03),c-a,D+.08,.06,PLANK);for(const yy of[.45,1.25])if(yy<D)B((a+c)/2,-D+yy,sd*(w/2-.02),c-a,.12,.04,PLANK2)}
   for(let x=.5;x<L;x+=1)if(runs(x,x,sd).length&&runs(x-.1,x+.1,sd).every(([a,c])=>c-a>.15))B(x,-D-.05,sd*(w/2-.03),.1,D+.15,.1,POST)}
  // spoil banks: a rounded parapet in front, a lower parados behind; sandbags at firing spots
  // a bank: two sloped slabs meeting at a crest (side sd, height p, inner run ri, outer run ro)
  const bank=(a,c,sd,p,ri,ro,top)=>{const m=(a+c)/2,l=c-a,e=w/2,li=Math.hypot(ri,p),lo=Math.hypot(ro,p),ai=Math.atan2(p,ri),ao=Math.atan2(p,ro);
   B(m,p/2-.1,sd*(e+ri/2),l,.2,li,SOIL2,-sd*ai);B(m,p/2-.1,sd*(e+ri+ro/2),l,.2,lo,top,sd*ao)};
  if(s.par){const p=s.par;for(const[a,c]of runs(-.15,L+.15,fs))bank(a,c,fs,p*.75,.45,1.2,BLEND);
   if(bhash(seed,3)<.4&&!s.c0&&!s.c1)K.bags(L/2,fs*(w/2+.32),1.6,2,p*.55,seed)}
  if(s.pad)for(const[a,c]of runs(-.15,L+.15,-fs))bank(a,c,-fs,s.pad*.8,.3,.7,BLEND);
  // ends: a boarded end wall with sandbags over it where the run is closed; a ramp out where it is open
  for(const[c,x,d]of[[s.c0,0,1],[s.c1,L,-1]]){
   if(c==='bags'){B(x+d*.02,-D-.05,0,.06,D+.08,w+.1,PLANK);for(let r=0;r<3;r++)B(x-d*.25,-.05+r*.15,0,.5,.15,w+.7,r%2?BAGY:0xb09a70)}
   else if(c==='ramp'){const a=Math.atan2(D,1.8),Lr=Math.hypot(D,1.8);B(x-d*.9,-D/2-.05-.03,0,Lr+.05,.06,w+.1,MUD,0,0,-d*a);
    for(const sd of[-1,1])B(x-d*.95,-D-.05,sd*(w/2+.03),1.9,D+.08,.06,PLANK);for(let i=1;i<5;i++)B(x-d*i*.36,-D+D*i*.36/1.8-.04,0,.1,.06,w-.1,DUCK)}}}
 // a round pit lined with boards (gap: angle where the link trench comes in)
 function roundPit(K,p){const y=GY0(p.x,p.z),D=p.dep,r=p.r,n=12,B=K.box;K.frame(p.x,p.z,0,y);B(0,-D-.06,0,2*r+.3,.06,2*r+.3,MUD);
  for(let i=0;i<n;i++){const a=(i+.5)/n*Math.PI*2;if(p.ga!=null&&Math.abs(Math.atan2(Math.sin(a-p.ga),Math.cos(a-p.ga)))<Math.PI/n+.05)continue;
   B(Math.cos(a)*(r+.03),-D-.05,Math.sin(a)*(r+.03),2*Math.PI*r/n+.12,D+.08,.06,PLANK,0,-a-Math.PI/2,0);B(Math.cos(a)*(r-.03),-D-.05,Math.sin(a)*(r-.03),.1,D+.12,.1,POST)}
  for(let i=0;i<12;i++){const a=i/12*Math.PI*2;B(Math.cos(a)*(r+.75),-.12,Math.sin(a)*(r+.75),2*Math.PI*(r+.75)/12+.2,.28,.9,GRASSY,-.25,-a-Math.PI/2,0)}}
 // a rectangular pit (bunker): seg runs back to front, w across; door gap at the back for the link trench
 function boxPit(K,p){const L=Math.hypot(p.x1-p.x0,p.z1-p.z0),ux=(p.x1-p.x0)/L,uz=(p.z1-p.z0)/L,D=p.dep,w=p.w,B=K.box;K.frame(p.x0,p.z0,Math.atan2(-uz,ux),GY0((p.x0+p.x1)/2,(p.z0+p.z1)/2));
  B(L/2,-D-.06,0,L+.3,.06,w+.3,MUD);for(let x=.15;x<L;x+=.32)B(x,-D,0,.13,.04,w-.4,DUCK);
  for(const sd of[-1,1]){B(L/2,-D-.05,sd*(w/2+.03),L+.2,D+.08,.06,PLANK);for(let x=.3;x<L;x+=.8)B(x,-D-.05,sd*(w/2-.03),.12,D+.1,.12,POST)}
  B(L+.03,-D-.05,0,.06,D+.08,w+.1,PLANK);for(const sd of[-1,1])B(-.03,-D-.05,sd*(w/4+.225),.06,D+.08,w/2-.45,PLANK)}
 // openings in a run's walls where a link trench (to a pit or bunker) joins it
 function gapsOf(b,s){const out=[];const L=Math.hypot(s.x1-s.x0,s.z1-s.z0)||1,ux=(s.x1-s.x0)/L,uz=(s.z1-s.z0)/L;
  for(const f of b.fac){const l=f.seg;if(f.t!=='trench'||!f.built||!l.link||l===s)continue;const q=segT(s,l.x0,l.z0);if(q.d>s.w/2+.3)continue;
   out.push({x:q.t*L,hw:l.w/2+.05,sd:Math.sign((l.x0-s.x0)*(-uz)+(l.z0-s.z0)*ux)||1})}return out}
 function draw(K,b,seedBase){for(const f of b.fac){if(f.t==='trench')piece(K,f.seg,f.built?1:Math.max(.05,f.prog/FT.trench.work),seedBase+b.fac.indexOf(f),f.built&&!f.seg.link?gapsOf(b,f.seg):null);
   else if(f.emp&&f.built&&f.pit)(f.pit.c?roundPit:boxPit)(K,f.pit)}}
 return{depth,rebuild,draw,paint,get key(){return key}}})();
