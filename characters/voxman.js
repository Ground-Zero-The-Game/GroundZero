'use strict';
// ---- voxel people, built like hand-made voxel models: every body part is a small voxel model in its bone's frame.
// Each voxel gets a material slot and a painted tone (highlights on edges and tops, darker folds and undersides,
// strands in hair), the way a voxel artist would shade it. Coarser levels of detail are averaged down from the finest.
// slots: 0 skin 1 shirt 2 pants 3 boots 4 hair 5 gear 6 gun 7 sole 8 belt 9 forearm 10 armband 11 hands 12 hat 13 metal 14 blush 15 white
// specials: 1 eye 2 mouth
function VOXMAN(V0){
 const ab=Math.abs,mx=Math.max,mn=Math.min,hyp=Math.hypot,fl=Math.floor;
 const box=(x,y,z,cx,cy,cz,hx,hy,hz,r=0)=>{const qx=ab(x-cx)-hx+r,qy=ab(y-cy)-hy+r,qz=ab(z-cz)-hz+r;return hyp(mx(qx,0),mx(qy,0),mx(qz,0))+mn(mx(qx,qy,qz),0)-r};
 const ell=(x,y,z,cx,cy,cz,rx,ry,rz)=>(hyp((x-cx)/rx,(y-cy)/ry,(z-cz)/rz)-1)*mn(rx,ry,rz);
 const cap=(x,y,z,cx,cz,y0,y1,r0,r1,dz=1)=>{const t=mn(1,mx(0,(y0-y)/(y0-y1))),yy=y0+(y1-y0)*t,r=r0+(r1-r0)*t;return hyp(x-cx,y-yy,(z-cz)/dz)-r};
 const tbox=(x,y,z,cx,cz,y0,y1,hx0,hz0,hx1,hz1,r)=>{const t=mn(1,mx(0,(y0-y)/(y0-y1)));return box(x,y,z,cx,(y0+y1)/2,cz,hx0+(hx1-hx0)*t,ab(y0-y1)/2,hz0+(hz1-hz0)*t,r)};
 const cylX=(x,y,z,cy,cz,r,hx)=>mx(hyp(y-cy,z-cz)-r,ab(x)-hx);
 const hsh=(a,b,c)=>{const h=Math.sin(a*127.1+b*311.7+c*74.7)*43758.5453;return h-fl(h)};
 const SK=0,SH=1,PA=2,BO=3,HA=4,GE=5,GU=6,SO=7,BE=8,FO=9,BA=10,HN=11,HT=12,ME=13,BL=14,WH=15;
 // paint kinds: 1 cloth 2 skin 3 hair 4 gear 5 metal 6 boot
 const V=(slot,tb=0,pk=1,sp=0)=>[slot,sp,tb,pk];
 // ---------------- shapes shared by everyone
 const skull=(x,y,z)=>mn(box(x,y,z,0,.122,-.006,.099,.114,.104,.034),box(x,y,z,0,.046,.026,.079,.06,.079,.028));
 const chestS=(x,y,z)=>mn(box(x,y,z,0,.12,.004,.19,.17,.126,.045),box(x,y,z,.168,.205,0,.096,.082,.104,.048),box(x,y,z,-.168,.205,0,.096,.082,.104,.048));
 const bellyS=(x,y,z)=>box(x,y,z,0,.09,0,.162,.158,.114,.04);
 const hipS=(x,y,z)=>box(x,y,z,0,-.034,0,.172,.118,.116,.035);
 const upperS=(x,y,z)=>mn(tbox(x,y,z,0,0,0,-.28,.078,.082,.068,.072,.03),box(x,y,z,.01,-.035,0,.09,.062,.094,.04));
 const foreS=(x,y,z)=>tbox(x,y,z,0,0,.03,-.245,.068,.07,.056,.058,.026);
 const thighS=(x,y,z)=>mn(tbox(x,y,z,0,0,.02,-.37,.096,.102,.08,.084,.032),box(x,y,z,0,-.035,0,.1,.07,.108,.04));
 const shinS=(x,y,z)=>tbox(x,y,z,0,0,.02,-.34,.078,.082,.068,.072,.028);
 // ---------------- pieces. f(x,y,z,u): u is one voxel in the piece's own units
 const PC={};
 const def=(id,bone,b,f,o={})=>PC[id]={id,bone,b,f,need:o.need||0,pr:o.pr||0,sc:o.sc||1,ox:o.ox||0,oy:o.oy||0,one:!!o.one};
 const HSC={sc:1.4,oy:-.026};
 // head and face
 def('head',4,[-.16,-.07,-.15,.16,.29,.17],(x,y,z,u)=>{const d=skull(x,y,z),ax=ab(x),fr=z>.06;
  if(fr){// eye sockets are carved one voxel deep; the eye sits in the hole
   if(y>.094&&y<.128&&ax>.02&&ax<.064){if(d>-u)return null;if(d>-2.3*u)return ax<.043?V(SK,0,2,1):V(WH,0,0)}
   if(y>.129&&y<.153&&ax>.014&&ax<.072&&d>0&&d<=1.15*u)return V(HA,-.05,3);
   if(ax<.021&&y>.052&&y<.112&&d>0&&d<=u*(y<.085?2.2:1.15))return V(BL,y<.068?-.08:0,2);
   if(ax<.034&&y>.05&&y<.07&&d>0&&d<=u*1.1)return V(BL,-.12,2);
   if(ax<.03&&y>.026&&y<.046&&d>-u&&d<=0)return V(SK,0,2,2);
   if(ax<.03&&y>-.012&&y<.02&&d>0&&d<=u)return V(SK,0,2);
   if(ax>.045&&ax<.08&&y>.058&&y<.09&&d>-u&&d<=0)return V(BL,.03,2)}
  if(ax>.094&&ax<.12&&y>.066&&y<.13&&ab(z+.006)<.024)return d>0?V(SK,ax>.108?-.08:0,2):V(SK,0,2);
  return d<=0?V(SK,0,2):null},HSC);
 const shell=(x,y,z,a,b)=>{const d=skull(x,y,z);return d>a&&d<=b};
 def('hairS',4,[-.16,-.02,-.16,.16,.3,.16],(x,y,z,u)=>shell(x,y,z,0,1.6*u)&&(z<.055?y>.058:y>.188)?V(HA,0,3):(ab(x)>.088&&y>.09&&y<.15&&z>-.01&&z<.07&&shell(x,y,z,0,1.1*u))?V(HA,-.04,3):null,{...HSC,pr:1,need:128});
 def('hairL',4,[-.17,-.16,-.17,.17,.3,.15],(x,y,z,u)=>{const d=skull(x,y,z);if(d<=0)return null;
  if(d<=2.2*u&&(z<.055?y>-.05:y>.182))return V(HA,0,3);
  if(z<-.02&&y>-.16&&y<.06&&ab(x)<.105&&d<=3.2*u&&box(x,y,z,0,-.04,-.085,.102,.12,.045,.03)<=0)return V(HA,-.03,3);
  if(ab(x)>.07&&z>-.02&&z<.06&&y>-.06&&y<.12&&d<=2.2*u)return V(HA,-.02,3);return null},{...HSC,pr:1,need:64});
 def('mohawk',4,[-.06,.1,-.16,.06,.36,.14],(x,y,z,u)=>{const d=skull(x,y,z);return d>0&&ab(x)<.024&&y>.12&&d<=(y>.2?4.5:2.5)*u?V(HA,0,3):null},{...HSC,pr:1,need:8192});
 def('beard',4,[-.14,-.13,-.06,.14,.12,.19],(x,y,z,u)=>{const d=skull(x,y,z),ax=ab(x);if(d<=0)return null;
  if(ax<.036&&y>.024&&y<.047&&z>.05)return null;
  if(y>.044&&y<.066&&ax<.052&&z>.06&&d<=1.6*u)return V(HA,.04,3);
  if(y<.09&&z>-.03&&d<=2.4*u&&!(ax<.06&&y>.066))return V(HA,0,3);
  if(y<.0&&y>-.13&&z>-.01&&z<.13&&box(x,y,z,0,-.05,.06,.07+(y+.13)*.18,.07,.055,.03)<=0)return V(HA,-.02,3);return null},{...HSC,pr:1,need:2048});
 def('helmet',4,[-.19,-.02,-.19,.19,.34,.2],(x,y,z,u)=>{const d=skull(x,y,z);if(d<=.5*u)return null;
  if(d<=2.8*u&&y>(z>.04?.142:.086))return V(HT,y<(z>.04?.16:.104)?-.1:0,4);
  if(d<=3.8*u&&d>2.8*u&&y>(z>.04?.132:.078)&&y<(z>.04?.152:.098))return V(HT,-.14,4);
  if(z>.06&&y>.162&&y<.19&&ab(x)<.078&&d<=3.8*u)return V(ME,ab(x)<.012?-.2:0,5);
  if(ab(x)>.08&&y>.0&&y<.142&&ab(z)<.012&&d<=1.2*u)return V(BE,0,4);return null},{...HSC,pr:2,need:8});
 def('cap',4,[-.17,.0,-.17,.17,.32,.27],(x,y,z,u)=>{const d=skull(x,y,z);if(d<=.4*u)return null;
  if(d<=1.9*u&&y>.158)return V(HT,y<.18?-.07:0,1);
  if(y>.15&&y<.172&&z>.085&&z<.2&&ab(x)<.088-(z-.1)*.25&&d>0)return V(HT,-.1,1);
  if(ab(x)<.012&&y>.24&&d<=2.6*u)return V(HT,.06,1);return null},{...HSC,pr:2,need:16});
 def('beanie',4,[-.17,.0,-.17,.17,.33,.17],(x,y,z,u)=>{const d=skull(x,y,z);if(d<=.3*u)return null;
  if(d<=1.9*u&&y>.136)return V(HT,y<.168?(fl(x/u+50)%2?-.09:-.03):(fl(x/u+50)%2?-.04:.02),1);
  if(d<=2.9*u&&y>.136&&y<.168)return V(HT,fl(x/u+50)%2?-.07:0,1);return null},{...HSC,pr:2,need:32});
 def('hood',4,[-.2,-.1,-.22,.2,.34,.2],(x,y,z,u)=>{const d=skull(x,y,z);if(d<=u)return null;
  const op=z>-.01&&hyp(x/.088,(y-.088)/.114)<1;if(op)return null;
  if(d<=3.2*u&&y>-.06){const rim=z>-.0&&hyp(x/.088,(y-.088)/.114)<1.18;return V(SH,rim?.06:z<-.06&&y<.06?-.06:0,1)}
  if(z<-.04&&y>-.12&&y<.04&&ab(x)<.105&&d<=4.4*u)return V(SH,-.08,1);return null},{...HSC,pr:2,need:512});
 // torso: different cuts share one body
 def('neck',3,[-.09,-.05,-.09,.09,.12,.09],(x,y,z)=>hyp(x,(z-.004)/1.05)<.066&&y>-.04&&y<.11?V(SK,y<.0?-.06:0,2):null);
 const torso=(st)=>{
  def('hips_'+st,0,[-.21,-.2,-.16,.21,.12,.16],(x,y,z,u)=>{if(hipS(x,y,z)>0)return null;const ax=ab(x);
   if(y>.028&&y<.078){if(ax<.026&&z>.06)return V(ME,y>.07||y<.036?-.2:.1,5);if(x<-.1&&x>-.17&&z>-.05&&z<.06&&y<.076)return V(GE,-.05,4);return V(BE,(ax>.05&&ab(ax-.09)<.008&&z>0)?-.15:0,4)}
   if(ax<.01&&z>.07&&y>-.05)return V(PA,-.12,1);if(st==='mil'&&ax>.1&&y<-.02&&ab(z)<.03)return V(PA,-.08,1);return V(PA,0,1)});
  def('belly_'+st,1,[-.21,-.09,-.17,.21,.28,.18],(x,y,z,u)=>{const d=bellyS(x,y,z),ax=ab(x);
   if(st==='hood'&&z>.04&&y>-.01&&y<.11&&ax<.105&&d>0&&d<=1.1*u)return V(SH,(ax>.09||y>.1)?-.12:.02,1);
   if((st==='jacket'||st==='mil')&&y>-.06&&y<-.02&&d>0&&d<=u)return V(SH,-.05,1);
   if(d>0)return null;if((st==='jacket'||st==='mil')&&z>.06&&ax<.008)return V(ME,-.25,5);
   if(st==='tat'&&hsh(fl(x/u/3),fl(y/u/3),fl(z/u/3))<.11)return V(SK,-.1,2);return V(SH,0,1)});
  def('chest_'+st,2,[-.28,-.09,-.19,.28,.35,.19],(x,y,z,u)=>{const d=chestS(x,y,z),ax=ab(x);
   if((st==='jacket'||st==='mil')&&y>.24&&y<.315&&hyp(x,z+.005)>.052&&hyp(x,z+.005)<.088&&z>-.08&&!(z>.05&&ax<.03))return V(SH,y>.29?.05:-.03,1);
   if(st==='hood'&&y>.23&&y<.31&&z<-.02&&ax<.11&&d<=2.4*u&&hyp(x,z+.02)>.05)return V(SH,-.06,1);
   if(st==='mil'&&z>.09&&ab(ax-.09)<.045&&y>.1&&y<.2&&d>0&&d<=1.1*u)return V(SH,y>.185?-.1:ab(ax-.09)<.008&&y>.17?.08:-.02,1);
   if(st==='hood'&&z>.1&&ab(ax-.035)<.006&&y>.12&&y<.25&&d>0&&d<=u)return V(WH,-.2,0);
   if(d>0)return null;
   if(y>.25&&ax<.052&&z>.035)return V(SK,0,2);
   if(st==='tee'&&y>.235&&y<.26&&ax<.07&&z>.02)return V(SH,-.1,1);
   if((st==='jacket'||st==='mil')&&z>.06&&ax<.008)return V(ME,-.25,5);
   if(st==='tat'&&hsh(fl(x/u/3),fl(y/u/3),fl(z/u/3))<.11)return V(SK,-.1,2);
   return V(SH,0,1)})};
 for(const st of['jacket','hood','tee','mil','tat'])torso(st);
 // arms
 def('upper',5,[-.1,-.32,-.1,.1,.08,.1],(x,y,z)=>upperS(x,y,z)<=0?V(SH,ab(y+.005)<.008?-.06:0,1):null);
 def('upperT',5,[-.1,-.32,-.1,.1,.08,.1],(x,y,z,u)=>{if(upperS(x,y,z)>0)return null;return hsh(fl(x/u/3),fl(y/u/3),fl(z/u/3))<.13?V(SK,-.1,2):V(SH,0,1)});
 def('fore',6,[-.08,-.28,-.08,.08,.04,.08],(x,y,z)=>{if(foreS(x,y,z)>0)return null;return y>-.03?V(SH,0,1):y<-.2?V(FO,-.1,1):V(FO,0,1)});
 def('hand',7,[-.08,-.19,-.08,.08,.02,.11],(x,y,z,u)=>{
  if(box(x,y,z,.004,-.078,.006,.04,.066,.052,.018)<=0){const fing=y<-.09&&z>-.035;return V(HN,fing&&fl(z/u+40)%3===0?-.12:y<-.13?-.05:0,2)}
  if(box(x,y,z,-.034,-.048,.058,.016,.034,.018,.007)<=0)return V(HN,.03,2);return null});
 def('band',5,[-.11,-.2,-.11,.11,-.05,.11],(x,y,z,u)=>{const d=upperS(x,y,z);return d>0&&d<=1.1*u&&y<-.09&&y>-.165?V(BA,ab(y+.127)<.012?.08:0,4):null},{pr:1,one:true,need:1024});
 // legs
 def('thigh',11,[-.14,-.42,-.13,.14,.07,.13],(x,y,z,u)=>{if(thighS(x,y,z)<=0)return V(PA,ab(z)<.008&&x>.06?-.1:0,1);return null});
 def('thighC',11,[-.15,-.42,-.13,.15,.07,.13],(x,y,z,u)=>{const d=thighS(x,y,z);if(d<=0)return V(PA,ab(z)<.008&&x>.06?-.1:0,1);
  if(x>.05&&y<-.12&&y>-.26&&ab(z)<.05&&d<=1.2*u)return V(PA,y>-.14?-.12:ab(z)<.007?-.08:.02,1);return null});
 def('shin',12,[-.11,-.39,-.11,.11,.04,.12],(x,y,z,u)=>{if(mn(shinS(x,y,z),tbox(x,y,z,0,.004,-.19,-.37,.086,.09,.088,.092,.022))>0)return null;
  if(y<-.18){if(z>.05&&ab(x)<.03&&y>-.34&&fl(y/u+80)%2===0)return V(BO,.32,6);return V(BO,y>-.212?-.12:0,6)}
  if(ab(y+.02)<.01)return V(PA,-.08,1);return V(PA,0,1)});
 def('foot',13,[-.09,-.1,-.11,.09,.07,.22],(x,y,z,u)=>{if(box(x,y,z,0,-.072,.05,.068,.016,.138,.008)<=0)return V(SO,0,0);
  if(box(x,y,z,0,-.024,.046,.064,.05,.13,.024)<=0){if(z>.06&&ab(x)<.025&&y>-.01&&fl(z/u+80)%2===0)return V(BO,.3,6);return V(BO,z>.12?-.06:y>.0?-.04:0,6)}return null});
 def('kneepad',12,[-.11,-.1,-.02,.11,.07,.14],(x,y,z,u)=>{const d=shinS(x,y,z);return d>0&&d<=1.2*u&&z>.02&&y>-.08&&y<.05?V(GE,y>.035||y<-.065?-.12:.04,4):null},{pr:1,need:16384});
 // gear: pack, plate carrier, rifle
 const outC=(x,y,z,t)=>{const d=chestS(x,y,z);return d>0&&d<=t};
 def('pack',2,[-.25,-.09,-.48,.25,.47,.17],(x,y,z,u)=>{if(chestS(x,y,z)<=0)return null;const ax=ab(x);
  if(box(x,y,z,0,.13,-.24,.162,.198,.1,.028)<=0)return V(GE,ab(y-.13)<.008&&z<-.32?-.15:ax>.148?-.06:0,4);
  if(box(x,y,z,0,.065,-.358,.118,.094,.036,.016)<=0)return V(GE,ab(y-.135)<.009?-.18:ax>.105?-.07:.02,4);
  if(box(x,y,z,0,.318,-.23,.154,.04,.104,.016)<=0)return V(GE,-.06,4);
  if(ab(ax-.075)<.012&&y>.2&&y<.32&&z<-.32&&z>-.38)return V(ME,.1,5);
  if(cylX(x,y,z,.39,-.215,.058,.165)<=0)return V(WH,ab(ax-.11)<.012?-.7:fl((y+z)/u)%3===0?-.6:-.52,1);
  if(box(x,y,z,.182,.06,-.24,.036,.084,.062,.01)<=0||box(x,y,z,-.182,.06,-.24,.036,.084,.062,.01)<=0)return V(GE,y>.135?-.12:-.03,4);
  if(ab(ax-.1)<.021&&y>-.03&&y<.31&&outC(x,y,z,1.2*u))return V(GE,ab(y-.17)<.012?.25:-.22,4);
  return null},{pr:1,need:1});
 def('vest',2,[-.25,-.09,-.21,.25,.35,.23],(x,y,z,u)=>{const d=chestS(x,y,z);if(d<=0)return null;const ax=ab(x);
  if(y>.0&&y<.128&&z>.115&&ax<.138&&box(x,y,z,0,.062,.158,.128,.06,.034,.008)<=0)return V(GE,ab(ax-.045)<.008?-.25:y>.105?-.12:.03,4);
  if(d<=1.6*u&&y>-.045&&y<.262&&box(x,y,z,0,.1,0,.215,.165,.15,.03)<=0)return V(GE,fl(y/u+80)%3===0&&ax<.15?-.1:0,4);
  if(ab(ax-.11)<.045&&y>.24&&y<.335&&ab(z)<.128&&d<=2.2*u)return V(GE,-.04,4);return null},{pr:1,need:4});
 def('rifle',17,[-.05,-.17,-.27,.05,.13,.68],(x,y,z,u)=>{
  if(box(x,y,z,0,.0,.09,.022,.038,.15,.006)<=0)return V(GU,ab(y)<.006&&z>.0?-.2:y>.03?.1:0,5);
  if(box(x,y,z,0,.012,.42,.011,.011,.18)<=0)return V(GU,-.1,5);
  if(box(x,y,z,0,.004,.3,.025,.031,.075,.008)<=0)return V(GU,fl(z/u+80)%2?.18:.05,5);
  if(box(x,y,z,0,-.09,.15,.017,.062,.026,.005)<=0)return V(GU,y<-.13?-.15:0,5);
  if(box(x,y,z,0,-.06,-.005,.016,.05,.02,.005)<=0)return V(GU,0,5);
  if(box(x,y,z,0,-.015,-.16,.019,.044,.1,.01)<=0)return V(GU,.12,5);
  if(box(x,y,z,0,.062,.12,.013,.017,.056)<=0)return V(GU,ab(z-.12)>.045?.2:-.15,5);
  if(box(x,y,z,0,.062,.177,.01,.01,.004)<=0)return V(WH,-.3,0);
  return null},{ox:.5,need:2});
 // ---------------- outfits
 const BODY=['neck','upper','fore','hand','band','shin','foot','rifle','pack'];
 const ARCH={
  soldier:[...BODY,'head','hips_mil','belly_mil','chest_mil','thighC','helmet','cap','hairS','beard','vest','kneepad'],
  hooded:[...BODY,'head','hips_hood','belly_hood','chest_hood','thighC','hood','beard'],
  civil:[...BODY,'head','hips_jacket','belly_jacket','chest_jacket','thigh','hairS','cap','beard'],
  scav:[...BODY,'head','hips_hood','belly_hood','chest_hood','thighC','beanie','hairL'],
  raider:[...BODY,'head','hips_jacket','belly_jacket','chest_jacket','thigh','hairL','mohawk','beard'],
  tee:[...BODY,'head','hips_tee','belly_tee','chest_tee','thigh','hairS','hairL','cap'],
  zombie:['neck','upperT','fore','hand','shin','foot','head','hips_tat','belly_tat','chest_tat','thigh','hairS','hairL','beard','cap']};
 // ---------------- voxelise, paint, reduce, mesh
 const DIRS=[[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]];
 const cache={};
 function grid(pc,side){const key=pc.id+side;if(cache[key])return cache[key];
  const s=pc.sc,o=pc.ox*V0,oy=pc.oy,b=pc.b.map((v,i)=>v*s+(i%3===1?oy:0)),al=v=>8*fl(v/8),au=v=>8*Math.ceil(v/8),u=V0/s;
  const L0=[al(fl((b[0]-o)/V0)),al(fl(b[1]/V0)),al(fl(b[2]/V0))],L1=[au(Math.ceil((b[3]-o)/V0)),au(Math.ceil(b[4]/V0)),au(Math.ceil(b[5]/V0))],D=[L1[0]-L0[0],L1[1]-L0[1],L1[2]-L0[2]];
  const G=new Array(D[0]*D[1]*D[2]).fill(null);
  for(let k=0;k<D[2];k++)for(let j=0;j<D[1];j++)for(let i=0;i<D[0];i++){const x=((L0[0]+i+.5)*V0+o)*side,y=(L0[1]+j+.5)*V0,z=(L0[2]+k+.5)*V0;G[i+D[0]*(j+D[1]*k)]=pc.f(x/s,(y-oy)/s,z/s,u)}
  // paint: tones from exposure and material, quantised like hand-picked palette steps
  const at=(i,j,k)=>(i<0||j<0||k<0||i>=D[0]||j>=D[1]||k>=D[2])?null:G[i+D[0]*(j+D[1]*k)];
  const T=new Float32Array(G.length);
  for(let k=0;k<D[2];k++)for(let j=0;j<D[1];j++)for(let i=0;i<D[0];i++){const q=i+D[0]*(j+D[1]*k),v=G[q];if(!v)continue;
   const up=!at(i,j+1,k),dn=!at(i,j-1,k);let side_=0;for(const[a,c]of[[1,0],[-1,0],[0,1],[0,-1]])if(!at(i+a,j,k+c))side_++;
   const gi=L0[0]+i,gj=L0[1]+j,gk=L0[2]+k,r=hsh(gi*side,gj,gk+pc.bone*13),pk=v[3];let t=1+v[2];
   const bl=hsh(fl(gi*side/2)+7,fl(gj/2),fl(gk/2)+pc.bone)-.5;
   if(pk===1)t+=(up?.08:0)-(dn?.1:0)+(side_>=2&&up?.04:0)+bl*.07+(r-.5)*.025;
   else if(pk===2)t+=(up?.05:0)-(dn?.07:0)+bl*.03+(r-.5)*.02;
   else if(pk===3)t+=-.12+.26*hsh(gi*side,fl(gj/3)+(gi&1),gk)+(up?.08:0)-(dn?.08:0);
   else if(pk===4)t+=(up?.07:0)-(dn?.09:0)+(side_>=2?.05:0)+bl*.06+(r-.5)*.025;
   else if(pk===5)t+=(side_+(up?1:0)>=2?.2:-.04)+(up?.06:0);
   else if(pk===6)t+=(up?.1:0)+(side_>=2?.06:0)+(r-.5)*.05;
   T[q]=Math.round(t/.045)*.045}
  return cache[key]={G,T,D,L0,o}}
 function down(g,f){if(f===1)return g;const D=g.D.map(v=>v/f),L0=g.L0.map(v=>v/f),G=new Array(D[0]*D[1]*D[2]).fill(null),T=new Float32Array(G.length),need=mx(2,Math.round(f*f*f*.38));
  for(let k=0;k<D[2];k++)for(let j=0;j<D[1];j++)for(let i=0;i<D[0];i++){const cnt=new Map();let n=0,eye=null;
   for(let c=0;c<f;c++)for(let b=0;b<f;b++)for(let a=0;a<f;a++){const q=(i*f+a)+g.D[0]*((j*f+b)+g.D[1]*(k*f+c)),v=g.G[q];if(!v)continue;n++;if(v[1]===1)eye=v;const key=v[0]*4+v[1];let e=cnt.get(key);if(!e)cnt.set(key,e={v,n:0,t:0});e.n++;e.t+=g.T[q]}
   if(n<need)continue;let best=null;for(const e of cnt.values())if(!best||e.n>best.n)best=e;
   const q=i+D[0]*(j+D[1]*k);if(eye&&f===2){G[q]=eye;T[q]=1}else{G[q]=best.v;T[q]=best.t/best.n}}
  return {G,T,D,L0,o:g.o}}
 // meshing: every visible voxel face becomes a quad (never merged, so posed parts stay watertight), with corner AO
 const FT=[];for(let d=0;d<6;d++){const ax=d>>1,ua=(ax+1)%3,va=(ax+2)%3,sg=d&1?-1:1;FT.push({ax,ua,va,sg,pos:sg>0?1:0})}
 function mesh(arch,f){const vs=V0*f,aoF=[.55,.7,.86,1],parts=[];let nf=0;
  for(const id of ARCH[arch]){const pc=PC[id],mirror=[5,6,7,11,12,13].includes(pc.bone)&&!pc.one;
   for(const side of mirror?[1,-1]:[1]){const g=down(grid(pc,side),f),{G,D}=g,X=D[0]+2,Y=D[1]+2,Z=D[2]+2,occ=new Uint8Array(X*Y*Z),st=[1,X,X*Y];
    for(let k=0;k<D[2];k++)for(let j=0;j<D[1];j++)for(let i=0;i<D[0];i++)if(G[i+D[0]*(j+D[1]*k)])occ[(i+1)+X*((j+1)+Y*(k+1))]=1;
    let cnt=0;for(let k=1;k<=D[2];k++)for(let j=1;j<=D[1];j++)for(let i=1;i<=D[0];i++){const p=i+X*(j+Y*k);if(!occ[p])continue;for(let d=0;d<6;d++)if(!occ[p+FT[d].sg*st[FT[d].ax]])cnt++}
    parts.push({pc,side,g,occ,X,Y,st});nf+=cnt}}
  const P=new Float32Array(nf*12),NO=new Int8Array(nf*16),AB=new Uint8Array(nf*16),AK=new Uint8Array(nf*16),ID=nf*4<65536?new Uint16Array(nf*6):new Uint32Array(nf*6);
  let fi=0;const cor=[0,0,1,0,1,1,0,1],ao=[0,0,0,0],pp=[0,0,0];
  for(const{pc,side,g,occ,X,Y,st}of parts){const{G,T,D,L0,o}=g,bone=side<0?pc.bone+3:pc.bone,nb=pc.need?Math.log2(pc.need)+1:0;
   const wind=FT.map(t=>{const n=[0,0,0];n[t.ax]=t.sg;const u=[0,0,0],v=[0,0,0];u[t.ua]=1;v[t.va]=1;u[0]*=side;v[0]*=side;const nW=[n[0]*side,n[1],n[2]];
    const e1=u,e2=[u[0]+v[0],u[1]+v[1],u[2]+v[2]];return (e1[1]*e2[2]-e1[2]*e2[1])*nW[0]+(e1[2]*e2[0]-e1[0]*e2[2])*nW[1]+(e1[0]*e2[1]-e1[1]*e2[0])*nW[2]>0});
   for(let k=0;k<D[2];k++)for(let j=0;j<D[1];j++)for(let i=0;i<D[0];i++){const q=i+D[0]*(j+D[1]*k),v=G[q];if(!v)continue;const p=(i+1)+X*((j+1)+Y*(k+1));
    for(let d=0;d<6;d++){const t=FT[d],fc=p+t.sg*st[t.ax];if(occ[fc])continue;const SU=st[t.ua],SV=st[t.va];
     const nx=t.ax===0?t.sg*side:0,ny=t.ax===1?t.sg:0,nz=t.ax===2?t.sg:0;
     for(let w=0;w<4;w++){const a=cor[w*2],b=cor[w*2+1],du=a?SU:-SU,dv=b?SV:-SV,s1=occ[fc+du],s2=occ[fc+dv],s3=occ[fc+du+dv];ao[w]=s1&&s2?0:3-(s1+s2+s3);
      pp[0]=i;pp[1]=j;pp[2]=k;pp[t.ax]+=t.pos;pp[t.ua]+=a;pp[t.va]+=b;const vi=fi*4+w;
      P[vi*3]=((L0[0]+pp[0])*vs+o)*side;P[vi*3+1]=(L0[1]+pp[1])*vs;P[vi*3+2]=(L0[2]+pp[2])*vs;
      NO[vi*4]=nx*127;NO[vi*4+1]=ny*127;NO[vi*4+2]=nz*127;
      AB[vi*4]=bone;AB[vi*4+1]=v[0];AB[vi*4+2]=nb;AB[vi*4+3]=pc.pr;
      AK[vi*4]=Math.round(mn(2.5,T[q]*aoF[ao[w]])*100);AK[vi*4+1]=v[1];AK[vi*4+2]=f}
     const b0=fi*4,dg=ao[0]+ao[2]<ao[1]+ao[3],ok=wind[d],x=fi*6;
     if(dg){ID[x]=b0;ID[x+1]=ok?b0+1:b0+3;ID[x+2]=ok?b0+3:b0+1;ID[x+3]=b0+1;ID[x+4]=ok?b0+2:b0+3;ID[x+5]=ok?b0+3:b0+2}
     else{ID[x]=b0;ID[x+1]=ok?b0+1:b0+2;ID[x+2]=ok?b0+2:b0+1;ID[x+3]=b0;ID[x+4]=ok?b0+2:b0+3;ID[x+5]=ok?b0+3:b0+2}
     fi++}}}
  return {pos:P,nor:NO,ab:AB,ak:AK,idx:ID,nv:nf*4,tris:nf*2}}
 return {mesh,ARCH:Object.keys(ARCH)}}
