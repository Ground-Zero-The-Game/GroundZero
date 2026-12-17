'use strict';
/* ================= converting houses into base buildings =================
 Any building within reach of one of your HQs can be converted: stand at it and press B.
 A conversion is an ordinary facility in b.fac (so builders, workers and the colony screen treat it
 like any other) with f.conv = the house. It costs half again a new building's scrap and counts double, because the
 walls and roof are already there. As builders work, the house changes piece by piece: a blacksmith
 grows a brick chimney and a forge under a lean-to, barracks get a rifle rack, cots under camo
 netting and a training yard, and so on. Each house picks its own sides: the props go on the side
 with the most open ground and no door, and the sign goes by the front door. */
const CONV=(()=>{
 const CNAME={infirmary:'Hospital'},cn=t=>CNAME[t]||FT[t].n;
 const REACH=55,TYPES=['beds','storage','workshop','blacksmith','barracks','infirmary'];
 const K=KIT(9000,900);
 const WDD=0x5a4230,WD=0x7a5a3a,WDL=0x9a7a52,RUST=0x7c5038,TIN=0x7e7f76,DARK=0x2a2622,STEEL=0x454a46,BLACK=0x1e1e1c,
  BRICK=0x6a3e32,BRICK2=0x523026,OLIVE=0x4a5236,OLIVE2=0x5a6240,NET=[0x4e5638,0x5e5a3a,0x3e4a30],CANW=0xe4ded0,CAN=0xcfc4a8,RED=0xb0382e,TARP=0x3e5a6a;
 // reveal: while a conversion is being built only the first share of its parts is drawn
 let cnt=0,lim=1e9;const box=(...a)=>{if(cnt++<lim)K.box(...a)},cyl=(...a)=>{if(cnt++<lim)K.cyl(...a)},bags=(cx,cz,L,rows,y0,seed)=>{if(cnt++<lim)K.bags(cx,cz,L,rows,y0,seed)};

 const baseOf=H=>bases.some(b=>b.hq===H)?null:bases.find(b=>insideRect(b,H.x,H.z))||null;
 const convOf=H=>{for(const b of bases)for(const f of b.fac)if(f.conv===H)return{b,f};return null};
 const roofOf=H=>{const M=MODELS.find(m=>m.name===H.model)||{},gab=M.roof==='gable';return{top:H.nf*FH,gab,rise:gab?Math.min(2.4,Math.min(H.hw,H.hd)*.5):0}};
 // the house's four sides: the front has an outside door; the annex side has no door and the most open ground
 function sides(H){if(H._sides)return H._sides;
  const S=[[1,0],[-1,0],[0,1],[0,-1]].map(([nx,nz])=>{const L=nx?2*H.hd:2*H.hw,cx=H.x+nx*H.hw,cz=H.z+nz*H.hd,door=doors.find(d=>d.B===H&&d.ext&&d.lv===0&&FORT.outN(H,d)[0]===nx&&FORT.outN(H,d)[1]===nz);
   let open=0;for(const u of[-.35,0,.35])for(const o of[2,4,6]){const x=cx+nx*o+(nz?u*L:0),z=cz+nz*o+(nx?u*L:0);if(!solid(x,z,.5)&&!TER.wet(x,z)&&!bases.some(b=>b.fac.some(f=>!f.conv&&Math.abs(f.x-x)<3&&Math.abs(f.z-z)<3)))open++}
   return{nx,nz,L,cx,cz,door,open}});
  const front=S.find(s=>s.door)||S[2],annex=S.filter(s=>s!==front).sort((a,b)=>(a.door?1:0)-(b.door?1:0)||b.open-a.open||b.L-a.L)[0];
  return H._sides={front,annex}}
 const at=s=>K.frame(s.cx,s.cz,Math.atan2(s.nx,s.nz));
 function leanTo(x0,w,dp,col){for(const sx of[-1,1])box(x0+sx*(w/2-.1),0,dp,.18,2.4,.18,WDD);
  box(x0,2.95,.1,w,.18,.15,WDD);box(x0,2.4,dp,w,.15,.15,WDD);box(x0,2.68-.035,dp/2,w+.3,.07,dp+.4,col,Math.atan2(.55,dp))}

 const MOD={
  blacksmith(H,s,r){at(s.annex);const L=s.annex.L,x0=.4,cx=-L/2+1.0,ch=r.top+r.rise+1.1;
   box(cx,0,.5,1.1,ch,.9,BRICK);box(cx,ch,.5,1.25,.15,1.05,BRICK2);box(cx,ch+.15,.5,.6,.25,.5,BRICK2);
   leanTo(x0,4.8,3.4,RUST);
   box(x0-1.3,0,1.3,1.3,.85,1.1,BRICK);box(x0-1.3,.85,1.3,.9,.06,.7,0xff8a3a);box(x0-1.3,.91,1.3,.5,.04,.4,0xffd070);
   box(x0-1.3,1.65,1.3,1.2,.45,1.0,STEEL);box(x0-1.3,2.1,1.2,.28,1.2,.28,STEEL);box(x0-2.15,.5,1.3,.4,.28,.65,0x6a4a30);
   cyl(x0+.3,.32,1.9,.28,.64,WDD);box(x0+.3,.64,1.9,.62,.2,.24,STEEL);box(x0+.7,.71,1.9,.32,.09,.13,STEEL);box(x0+.3,.84,1.9,.5,.04,.2,0x5a5e5a);
   cyl(x0+1.35,.4,1.2,.32,.8,WDD);cyl(x0+1.35,.81,1.2,.29,.02,0x2a3a40);
   for(const dx of[-.3,.3])box(x0+2.0+dx,0,.35,.1,1.6,.1,WDD);box(x0+2.0,1.0,.35,.8,.08,.12,WDD);for(let i=0;i<4;i++)box(x0+1.75+i*.17,0,.55,.04,1.4,.04,0x6a6e6a,-.2);
   box(x0-2.4,0,2.9,1.1,.4,.9,0x222220,0,.3,0);box(x0-2.2,.3,2.8,.6,.25,.5,0x2a2826,0,-.4,0);
   box(x0+1.5,.85,2.8,1.4,.08,.6,WDL);for(const dx of[-.6,.6])box(x0+1.5+dx,0,2.8,.08,.85,.5,WDD);box(x0+1.3,.93,2.8,.45,.04,.06,STEEL);box(x0+1.75,.93,2.75,.3,.08,.08,0x4a3a2a)},
  barracks(H,s,r){at(s.front);const dx=(s.front.door?s.front.door.w/2:.6)+1.2;
   box(dx,0,.5,1.4,.12,.35,WDD);for(const sx of[-1,1])box(dx+sx*.65,0,.5,.08,1.3,.08,WDD);box(dx,1.15,.5,1.4,.08,.2,WDD);
   for(let i=0;i<5;i++)box(dx-.5+i*.25,.12,.45,.06,1.05,.08,0x2a2a28,-.15);
   for(let i=0;i<4;i++)box(-dx-.75-i*.52,0,.4,.5,1.85,.45,i%2?OLIVE:OLIVE2);
   for(let i=0;i<4;i++){box(dx+.2+(i%2)*.95,(i>>1)*.36,1.6,.9,.35,.45,OLIVE);box(dx+.2+(i%2)*.95,(i>>1)*.36+.35,1.6,.92,.02,.47,OLIVE2)}
   at(s.annex);for(const sx of[-1,1])for(const z of[.3,4.2])box(sx*2.7,0,z,.12,2.5,.12,WDD);
   box(0,2.5,2.25,5.8,.05,4.4,NET[0]);for(let i=0;i<8;i++)box(-2.6+i*.75,2.05+bhash(i,1)*.2,4.45,.7,.45,.03,NET[i%3],.1);for(let i=0;i<5;i++)box(2.9,1.9+bhash(i,2)*.3,.6+i*.85,.03,.6,.8,NET[(i+1)%3]);
   for(let i=0;i<3;i++){const x=-1.7+i*1.7;box(x,0,2.4,.78,.42,1.95,OLIVE);box(x,.42,2.5,.62,.12,1.55,0x6a6450);box(x,.42,1.6,.5,.1,.28,0xd8d0b8);box(x,0,1.15,.6,.35,.38,OLIVE2)}
   for(let i=0;i<2;i++){const x=-1.4+i*2.8;box(x,0,6.4,.12,1.75,.12,WDD);box(x,.85,6.4,.5,.8,.38,CAN);box(x,1.68,6.4,.27,.27,.27,CAN)}
   for(const sx of[-1,1])box(3.6+sx*.7,0,6.2,.1,2.3,.1,STEEL);box(3.6,2.2,6.2,1.5,.06,.06,STEEL);bags(0,5.2,4.6,3,0,H.id);
   box(-3.8,0,5,.1,6,.1,0x6a665e);box(-3.1,5.0,5,1.4,.8,.03,0x3f6a3a)},
  workshop(H,s,r){at(s.annex);const x0=0;leanTo(x0,5.4,3.6,TIN);
   box(x0,.9,.6,3.8,.08,.75,WDL);for(const dx of[-1.7,1.7])box(x0+dx,0,.6,.08,.9,.65,WDD);box(x0,.3,.6,3.6,.05,.6,WD);
   box(x0,1.3,.04,3.0,1.0,.04,0xa08860);for(let i=0;i<7;i++)box(x0-1.2+i*.4,1.45+bhash(i,4)*.3,.08,.05+bhash(i,5)*.25,.25+bhash(i,6)*.35,.03,i%3?STEEL:RED);
   box(x0+1.2,1.0,.45,.22,.2,.25,STEEL);
   const hx=x0+1.6,hz=2.6;box(hx-.55,1.1,hz,.1,2.3,.1,0xb0402a,0,0,.25);box(hx+.55,1.1,hz,.1,2.3,.1,0xb0402a,0,0,-.25);box(hx,2.2,hz,1.4,.1,.1,0xb0402a);box(hx,1.5,hz,.03,.7,.03,DARK);
   box(hx,.95,hz,.65,.55,.5,0x4a4e4a);box(hx,.75,hz,.45,.2,.35,0x3a3e3a);
   for(let i=0;i<4;i++)cyl(x0-3.3,.16+i*.29,2.0,.36,.27,BLACK);cyl(x0-3.3,.16,2.0,.18,.28,0x5a5a54);
   cyl(x0-1.7,.65,.45,.12,1.3,0x3a6a3a);cyl(x0-1.4,.65,.45,.12,1.3,0x8a2a22);
   for(let i=0;i<3;i++)cyl(x0+3.2+(i%2)*.65,.45,1.0+(i>>1)*.65,.3,.9,[0x2e4a6a,0x8a3a2a,0x3e5a3a][i]);
   for(let i=0;i<8;i++)box(x0-1.5+bhash(i,7)*3,bhash(i,8)*.25,4.6+bhash(i,9)*.8,.4+bhash(i,1)*.6,.15+bhash(i,2)*.25,.3+bhash(i,3)*.5,i%2?RUST:TIN,0,bhash(i,4)*3,(bhash(i,5)-.5)*.4)},
  storage(H,s,r){at(s.annex);const len=Math.min(6.06,s.annex.L-1),cc=[0x8a3a2a,0x2e4a6a,0x3e5a3a,0x9a7a3a][H.id%4],dk=0x2a2622,z=1.5;
   box(0,0,z,len,2.59,2.44,cc);for(let x=-len/2+.2;x<len/2;x+=.35)box(x,.05,z+1.23,.07,2.5,.04,cc,0,0,0);box(0,2.53,z,len+.04,.08,2.5,dk);box(0,0,z,len+.04,.1,2.5,dk);
   box(len/2+.02,.05,z,.05,2.48,2.38,cc);for(const dz of[-.75,-.3,.3,.75])box(len/2+.06,.15,z+dz,.03,2.3,.04,0x4a4a44);
   for(let i=0;i<3;i++){const px=len/2+1.4,pz=.6+i*1.3;box(px,0,pz,1.2,.14,1.0,WDL);box(px,.14,pz,1.1,.85+bhash(i,1)*.3,.95,i%2?TARP:0x6a6a5a);box(px,.6,pz,1.12,.04,.97,0x2a2a28)}
   for(let i=0;i<6;i++)cyl(-len/2-1.0-(i%3)*.62,.45,.6+(i/3|0)*.62,.3,.9,[0x2e4a6a,0x8a3a2a,0x3e5a3a,0x6a6a5a][i%4])},
  infirmary(H,s,r){at(s.annex);box(0,1.05,.06,2.6,1.6,.03,CANW);box(0,1.65,.08,1.3,.36,.02,RED);box(0,1.32,.08,.36,1.0,.02,RED);
   const zc=2.8,th=.6,sl=2.45,hz=sl*Math.cos(th)/2,yc=1.0+sl*Math.sin(th)/2;
   box(0,yc-.03,zc+hz,5.4,.06,sl,CANW,th);box(0,yc-.03,zc-hz,5.4,.06,sl,CANW,-th);box(0,0,zc+2*hz,5.4,1.0,.04,CAN);box(0,0,zc-2*hz,5.4,1.0,.04,CAN);box(0,1.0+sl*Math.sin(th),zc,5.6,.08,.08,WDD);
   for(const[y,w]of[[1.0,3.6],[1.45,2.4],[1.9,1.2]])box(-2.7,y,zc,.04,.45,w,CAN);box(-2.72,1.25,zc,.02,.14,.5,RED);box(-2.72,1.07,zc,.02,.5,.14,RED);
   box(2.7,1.45,zc,.04,.9,1.3,CAN);for(const dz of[-1.1,1.1])box(2.75,0,zc+dz,.04,1.4,.6,0xc8bc9c);
   for(let i=0;i<2;i++){box(-1.2+i*1.9,0,zc,.7,.45,1.9,0x6a7a5a);box(-1.2+i*1.9,.45,zc-.7,.5,.08,.3,0xf0ece0)}
   box(3.9,0,1.2,1.0,1.15,1.2,0xdcdcd0);for(const dx of[-.5,.5])box(3.9+dx,0,1.2,.04,1.2,1.24,0x8a8a84);box(3.9,1.15,1.2,1.04,.04,1.24,0x8a8a84);
   box(3.9,0,3.0,1.0,.7,.65,0x4a5a3e);box(4.2,.7,3.0,.08,.35,.08,DARK);
   if(!r.gab){K.frame(H.x,H.z,0,r.top);box(0,.05,0,4.2,.02,4.2,CANW);box(0,.07,0,3.2,.02,.9,RED);box(0,.07,0,.9,.02,3.2,RED)}},
  beds(H,s,r){at(s.annex);for(const sx of[-1,1]){box(sx*2.6,0,3.2,.1,2.1,.1,WDD);box(sx*2.6,1.95,3.2,.1,.08,.9,WDD)}box(0,1.98,3.2,5.2,.015,.015,0x3a3834);
   for(let i=0;i<6;i++)box(-1.9+i*.75,1.2+bhash(i,3)*.2,3.2,.55,.75-bhash(i,3)*.2,.02,[0x8a6a5a,0x5a6a8a,0xd8d0b8,0x6a7a5a,0xa04a3a,0x4a4a46][i]);
   box(-s.annex.L/2+1.4,0,.45,2.0,1.05,.55,0x6a4a30);for(let i=0;i<10;i++)cyl(-s.annex.L/2+.55+(i%5)*.42,.18+(i/5|0)*.4,.74,.08,.06,0x9a7a52,Math.PI/2);box(-s.annex.L/2+1.4,1.05,.45,2.2,.05,.7,TIN);
   for(const sx of[-1,1]){cyl(sx*(s.annex.L/2-.4),.45,.45,.3,.9,0x2e4a6a);box(sx*(s.annex.L/2-.4),.9,.05,.08,r.top-.9,.08,TIN)}
   box(1.2,0,1.0,1.3,.45,.4,WDL);
   K.frame(H.x,H.z,0,r.top);if(r.gab)cyl(H.hw>=H.hd?H.hw*.4:0,r.rise*.6+.6,H.hw>=H.hd?0:H.hd*.4,.09,1.6,0x6e706a);else{box(-1,.0,0,2.2,.3,1.4,STEEL);box(-1,.5,0,2.2,.05,1.4,0x1e2a3a,.5);cyl(1.5,.8,1,.09,1.6,0x6e706a)}}};

 // every conversion: ground-floor windows boarded, a painted sign by the front door
 function common(H,f){for(const w of wins){if(w.B!==H||w.lv!==0)continue;const[nx,nz]=FORT.outN(H,w);K.frame(w.x+nx*.15,w.z+nz*.15,Math.atan2(nx,nz));const k=w.id*7;
   for(let i=0;i<3;i++)box((bhash(k,i)-.5)*.1,1.12+i*.36,.05,w.w+.3,.14,.04,[WD,WDL,WDD][(i+k)%3],0,0,(bhash(k,i+4)-.5)*.16)}
  const s=sides(H).front;at(s);const sx=-(s.door?s.door.w/2:.6)-.9;box(sx,1.3,.1,1.1,.6,.05,WDL);box(sx,1.5,.13,.95,.18,.01,FT[f.t].col);box(sx,1.0,.1,.06,.3,.04,WDD)}

 function drawConv(b,f){const H=f.conv,s=sides(H),r=roofOf(H),k=f.built?1:clamp(f.prog/FT[f.t].work,0,1),run=()=>{cnt=0;common(H,f);(MOD[f.t]||MOD.storage)(H,s,r)};
  if(k>=1){lim=1e9;run();return}
  lim=-1;cnt=0;common(H,f);(MOD[f.t]||MOD.storage)(H,s,r);const total=cnt;   // dry run: count the parts
  lim=Math.floor(total*k);run()}
 function draw(){K.begin();K.ground(false);for(const b of bases)for(const f of b.fac)if(f.conv)drawConv(b,f);lim=1e9;K.end()}

 function convert(b,H,t){if(convOf(H))return null;if(!FT[t])return null;const lk=BUILD.lockOf(t,true);if(lk){log(`Research ${lk} first.`);return null}
  const f={t,conv:H,slot:-1,x:H.x,z:H.z,built:false,prog:0,paid:0,wk:0};b.fac.push(f);H.known=true;facDirty=true;
  log(`The ${H.model||'building'} at ${b.name} will become a ${cn(t)}. Builders need ${facCost(f)} scrap there.`,'#6fd36a');return f}
 function undo(b,f){const i=b.fac.indexOf(f);if(i<0)return;b.fac.splice(i,1);b.stock.scrap+=f.paid;for(const e of COL)if(e.facRef===f)e.facRef=null;recap(b);facDirty=wallDirty=true;
  log(`${FT[f.t].n} conversion at ${b.name} undone. ${Math.round(f.paid)} scrap returned.`)}

 /* ---- the menu ---- */
 const EL=document.createElement('div');EL.className='panel';EL.hidden=true;
 EL.style.cssText='position:fixed;z-index:7;left:50%;top:50%;transform:translate(-50%,-50%);width:min(680px,94vw);max-height:90vh;overflow:auto;background:#1a1b18;padding:14px 16px';
 document.body.appendChild(EL);let cur=null;
 function render(){if(!cur)return;const{b,H}=cur,c=convOf(H);let h=`<h2 style="margin:0 0 4px">${H.model||'Building'}</h2><p class="sm">Part of ${b.name}.`;
  if(c){const f=c.f;h+=` Now the <b>${cn(f.t)}</b>: ${f.built?'finished':`converting, ${Math.round(f.prog/FT[f.t].work*100)}%, ${Math.round(f.paid)} of ${facCost(f)} scrap in`}.</p>
   <p class="sm">${FT[f.t].d}</p><div class="acts"><button class="mini" data-k="undo">Undo the conversion (returns the scrap paid)</button><button class="mini" data-k="close">Close</button></div>`}
  else{h+=` A converted house costs half again as much as a new yard building, but counts double. Builders at ${b.name} do the work.</p><div class="slots" style="margin-top:10px">`;
   for(const t of TYPES)h+=`<div class="slot b"><b>${cn(t)}</b>${FT[t].d}<div class="acts"><button class="mini go" data-k="conv:${t}">Convert (${Math.ceil(FT[t].cost*1.5)} scrap)</button></div></div>`;
   h+=`</div><div class="acts"><button class="mini" data-k="close">Cancel</button></div>`}
  EL.innerHTML=h}
 EL.addEventListener('click',ev=>{const k=ev.target.dataset&&ev.target.dataset.k;if(!k||!cur)return;
  if(k==='close')return close();if(k==='undo'){const c=convOf(cur.H);if(c)undo(c.b,c.f);return render()}
  if(k.startsWith('conv:')){convert(cur.b,cur.H,k.slice(5));close()}});
 addEventListener('keydown',ev=>{if(!EL.hidden&&ev.code==='Escape'){ev.stopImmediatePropagation();close()}},true);
 function open(b,H){cur={b,H};unlock();render();EL.hidden=false}
 function close(){EL.hidden=true;cur=null}
 // B at a building: convert it if it is inside a base's reach. Returns false to let B found a base instead.
 function tryOpen(H){if(!H||bases.some(b=>b.hq===H))return false;const c=convOf(H),b=c?c.b:baseOf(H);if(!b)return false;open(b,H);return true}
 return{draw,convert,undo,tryOpen,baseOf,convOf,sides,TYPES,get open(){return !EL.hidden}}})();
