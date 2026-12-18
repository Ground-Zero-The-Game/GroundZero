'use strict';
/* ================= people: hand-painted voxel figures, one mesh per outfit and detail level, posed on the GPU =================
   Each body part is a small voxel model in its bone's frame (see VOXMAN). Every vertex carries a bone id, a colour slot and an optional-part bit. The vertex shader rebuilds the
   skeleton from per-person phase, gait, aim and style, so hundreds of people cost a handful of draw calls. */
const HUM=(()=>{
 const V2=THREE.Vector2,TAU=Math.PI*2;
 // bones: 0 pelvis 1 spine 2 chest 3 neck 4 head 5-7 left arm 8-10 right arm 11-13 left leg 14-16 right leg 17 rifle
 // slots: 0 skin 1 shirt 2 pants 3 boots 4 hair 5 gear 6 gun 7 sole 8 belt 9 forearm (sleeve or skin) 10 armband 11 hands 12 hat 13 metal 14 blush 15 white
 // optional bits: 1 pack 2 rifle 4 vest 8 helmet 16 cap 32 beanie 64 long hair 128 short hair 256 long sleeves 512 hood 1024 armband
 //   2048 beard 4096 gloves 8192 mohawk 16384 knee pads 32768 hat in the band colour
 // voxels are 1.5 cm; detail levels merge 2, 4 and 8 of them a side
 const VM=VOXMAN(.015),ARCH=VM.ARCH,LODF=[1,2,4,8];
 function build(a,f){const r=VM.mesh(a,f),G=new THREE.BufferGeometry(),A=(v,n,nm)=>new THREE.BufferAttribute(v,n,!!nm).onUpload(freeArr);
  G.setAttribute('position',A(r.pos,3));G.setAttribute('normal',A(r.nor,4,true));G.setAttribute('aB',A(r.ab,4));G.setAttribute('aK',A(r.ak,4));G.setIndex(A(r.idx,1));
  G.boundingSphere=new THREE.Sphere(new THREE.Vector3(0,1,0),2.5);return {G,tris:r.tris}}
 const U={uT:{value:0}};
 const VDECL=`uniform float uT;attribute vec4 aB;attribute vec4 aK;attribute vec4 iA,iB;attribute vec3 iCa,iCb;
varying vec3 vHC,vHL,vHK,vHN,vHS;varying vec4 vHI;varying float vHR;
mat3 rX(float a){float c=cos(a),s=sin(a);return mat3(1.,0.,0.,0.,c,s,0.,-s,c);}
mat3 rY(float a){float c=cos(a),s=sin(a);return mat3(c,0.,-s,0.,1.,0.,s,0.,c);}
mat3 rZ(float a){float c=cos(a),s=sin(a);return mat3(c,s,0.,-s,c,0.,0.,0.,1.);}
float hbit(float f,float b){return mod(floor(f/b+.001),2.);}
float hh(float s,float k){return fract(sin(s*91.73+k*13.17)*43758.55);}
vec3 unpk(float v){float r=floor(v/65536.),g=floor(v/256.)-r*256.,b=v-floor(v/256.)*256.;vec3 c=vec3(r,g,b)/255.;return c*c;}
void humanPose(inout vec3 p,inout vec3 n){
 vec3 iC0=unpk(iCa.x),iC1=unpk(iCa.y),iC2=unpk(iCa.z),iC3=unpk(iCb.x),iC4=unpk(iCb.y),iC5=unpk(iCb.z);
 float bone=aB.x,slot=aB.y,need=aB.z>.5?exp2(aB.z-1.):0.,ph=iA.x,g=iA.y,aim=iA.z,zed=iA.w,seed=iB.x,hit=iB.y,pose=iB.z,fl=iB.w;
 vHL=p;vHN=n;vHK=vec3(aK.x*.01,aK.y,aK.z*.015);vHS=iC2;vHI=vec4(slot,bone,seed,zed+2.*hbit(fl,256.));
 float slv=hbit(fl,256.),glv=hbit(fl,4096.),hb=hbit(fl,32768.);
 vec3 sk=iC2,boot=vec3(.05,.036,.026)*(.6+.8*hh(seed,11.)),col=slot<.5?sk:slot<1.5?iC0:slot<2.5?iC1:slot<3.5?boot:slot<4.5?iC3:slot<5.5?iC4:slot<6.5?vec3(.03,.03,.032):slot<7.5?vec3(.016):slot<8.5?vec3(.04,.028,.018):slot<9.5?mix(sk,iC0,slv):slot<10.5?iC5:slot<11.5?mix(sk,vec3(.034,.033,.03),glv):slot<12.5?mix(iC4*1.1,iC5,hb):slot<13.5?vec3(.16,.16,.15):slot<14.5?sk*vec3(1.12,.8,.74):vec3(.62,.6,.54);
 vHC=col;vHR=slot<.5?.6:slot<2.5?.92:slot<3.5?.62:slot<4.5?.75:slot<5.5?.85:slot<6.5?.45:slot<7.5?.95:slot<8.5?.7:slot<9.5?mix(.6,.92,slv):slot<10.5?.85:slot<11.5?mix(.6,.78,glv):slot<12.5?.9:slot<13.5?.4:slot<14.5?.6:.7;
 if(need>.5&&hbit(fl,need)<.5){p=vec3(0.);n=vec3(0.,1.,0.);return;}
 if(bone>16.5&&hbit(fl,65536.)>.5){p=vec3(0.);n=vec3(0.,1.,0.);return;} // weapons hook: a real gun model stands in for the voxel rifle
 float t=uT+seed*37.,wk=clamp(g,0.,1.),rn=clamp(g-1.,0.,1.),rif=hbit(fl,2.)*(1.-zed),idle=1.-wk,lie=step(.5,pose),dead=step(1.5,pose);
 float aimW=aim*rif,low=rif*(1.-aim);
 // ---- legs
 float sL=sin(ph),cL=cos(ph),lim=step(.5,hh(seed,3.));
 float Ah=wk*mix(.42,.72,rn)*(1.-.2*zed);
 float thL=Ah*sL+rn*.12,thR=-Ah*sL+rn*.12;
 float kL=.05+wk*mix(.6,1.35,rn)*pow(max(0.,cos(ph+.8)),1.5),kR=.05+wk*mix(.6,1.35,rn)*pow(max(0.,cos(ph+.8+3.14159)),1.5);
 if(zed>.5){if(lim>.5){thL*=.55;kL*=.35;}else{thR*=.55;kR*=.35;}}
 float aL=thL-kL+wk*mix(.3,.55,rn)*pow(max(0.,-sin(ph+.5)),2.),aR=thR-kR+wk*mix(.3,.55,rn)*pow(max(0.,sin(ph+.5)),2.);
 if(zed>.5){aL+=lim*.25*wk;aR+=(1.-lim)*.25*wk;}
 float dropL=.37*cos(thL)+.375*cos(thL-kL),dropR=.37*cos(thR)+.375*cos(thR-kR);
 float pY=max(dropL,dropR)+.12;
 // ---- body
 float lean=.03*wk+.2*rn+aimW*.04+low*.03+zed*(.22+.25*hh(seed,4.))-hit*.4;
 float pvY=-wk*.13*sL*(1.-rif*.5),pvZ=wk*.035*cL*(1.+zed*2.);
 float chY=wk*.2*sL*(1.-rif)-aimW*.35,chZ=zed*(.12*sL*wk+(hh(seed,5.)-.5)*.35)+.01*sin(t*.37)*idle;
 float br=.018*sin(t*1.7)*idle;
 float hdX=-lean*.55+zed*(.12+.25*hh(seed,6.))+.05*sin(t*.5)*idle*(1.-zed)+aimW*.12,hdY=aimW*.3+(1.-wk)*(1.-aimW)*(1.-zed)*.3*sin(t*.23),hdZ=zed*(hh(seed,7.)-.5)*.7-aimW*.1+zed*.08*sin(t*9.)*step(.75,sin(t*1.3));
 // ---- arms: free swing, rifle low ready, rifle aimed, zombie reach
 float Aa=wk*mix(.3,.75,rn);
 vec4 qL=vec4(0.,-Aa*sL+rn*.1+.04*sin(t*1.7)*idle,.1+rn*.05,.15+wk*.2+rn*1.+wk*.3*max(0.,-sL)*(1.+rn));
 vec4 qR=vec4(0.,Aa*sL+rn*.1+.04*sin(t*1.7+1.)*idle,.1+rn*.05,.15+wk*.2+rn*1.+wk*.3*max(0.,sL)*(1.+rn));
 vec4 rLo=vec4(.435,-.225,.019,1.771),lLo=vec4(-.027,.612,-.397,.25),rAi=vec4(.664,.489,.378,1.803),lAi=vec4(-.151,1.345,-.215,.2);
 qR=mix(qR,mix(rLo,rAi,aim),rif);qL=mix(qL,mix(lLo,lAi,aim),rif);
 qR.y+=rif*wk*.05*sin(2.*ph);qL.y+=rif*wk*.05*sin(2.*ph);
 if(zed>.5){float v=hh(seed,1.),one=step(.5,hh(seed,2.));
  vec4 reachL=vec4(-.1,1.2+.12*sin(t*1.1)+wk*.08*sL,.08+.1*hh(seed,8.),.25+.15*sin(t*.9)),reachR=vec4(.1,1.25+.12*sin(t*1.1+2.)-wk*.08*sL,.08+.1*hh(seed,9.),.3+.15*sin(t*.9+2.));
  vec4 hangL=vec4(0.,.1-wk*.25*sin(ph+1.),.12,.2+.2*wk),hangR=vec4(0.,.1+wk*.25*sin(ph+1.),.12,.2+.2*wk);
  qL=v<.45?reachL:v<.75?(one>.5?reachL:hangL):hangL;qR=v<.45?reachR:v<.75?(one>.5?hangR:reachR):hangR;}
 qL.y+=hit*.5;qR.y+=hit*.5;
 // ---- lying down: asleep, or dead and sprawled
 if(lie>.5){thL=.04;thR=.04+dead*.7*hh(seed,12.);kL=.05;kR=.05+dead*1.2*hh(seed,12.);aL=.5;aR=.5;pY=.865;lean=0.;pvY=0.;pvZ=0.;chY=0.;chZ=0.;hdX=-.1;hdY=dead*(hh(seed,13.)-.5)*1.4;hdZ=0.;
  qL=vec4(0.,.05,.18+dead*1.2*hh(seed,14.),.3+dead*.8*hh(seed,15.));qR=vec4(0.,.05-dead*.6*hh(seed,16.),.15+dead*.9*hh(seed,17.),.3+dead*.6*hh(seed,18.));}
 // ---- skeleton, leaf to root
 vec3 P=p,N=n;float b=bone;
 if(b>10.5&&b<16.5){float sd=b<13.5?1.:-1.,k=b<13.5?b-11.:b-14.,th=sd>0.?thL:thR,kn=sd>0.?kL:kR,an=sd>0.?aL:aR;
  if(k>1.5){mat3 R=rX(an);P=R*P;N=R*N;P.y-=.375;k=1.;}
  if(k>.5){mat3 R=rX(kn);P=R*P;N=R*N;P.y-=.37;}
  mat3 R=rY(sd*.04)*rX(-th)*rZ(sd*(.03+zed*.05));P=R*P;N=R*N;P+=vec3(sd*.095,-.04,0.);b=0.;}
 if(b>4.5&&b<10.5){float sd=b<7.5?1.:-1.,k=b<7.5?b-5.:b-8.;vec4 q4=sd>0.?qL:qR;
  if(k>1.5){mat3 R=rX(-.12-rif*.3);P=R*P;N=R*N;P.y-=.26;k=1.;}
  if(k>.5){mat3 R=rX(-q4.w);P=R*P;N=R*N;P.y-=.29;}
  mat3 R=rY(q4.x)*rX(-q4.y)*rZ(sd*q4.z);P=R*P;N=R*N;P+=vec3(sd*.2,.22,-.01);b=2.;}
 if(b>16.5){mat3 R=rY(mix(.6,.35,aim))*rX(mix(.6,0.,aim));P=R*P;N=R*N;P+=mix(vec3(-.078,-.062,.233),vec3(-.047,.2,.354),aim);b=2.;}
 if(b>3.5&&b<4.5){mat3 R=rY(hdY)*rX(hdX)*rZ(hdZ);P=R*P;N=R*N;P+=vec3(0.,.08,.01);b=3.;}
 if(b>2.5&&b<3.5){mat3 R=rX(-lean*.2);P=R*P;N=R*N;P.y+=.27;b=2.;}
 if(b>1.5&&b<2.5){mat3 R=rY(chY)*rX(lean*.45+br)*rZ(chZ);P=R*P;N=R*N;P.y+=.2;b=1.;}
 if(b>.5&&b<1.5){mat3 R=rY(chY*.3)*rX(lean*.45)*rZ(chZ*.5);P=R*P;N=R*N;P.y+=.1;b=0.;}
 mat3 R=rY(pvY)*rZ(pvZ);P=R*P;N=R*N;P.y+=pY;P.x+=.012*sin(t*.4)*idle*(1.-lie);
 p=P;n=N;}
`;
 const FDECL=`varying vec3 vHC,vHL,vHK,vHN,vHS;varying vec4 vHI;varying float vHR;
float fh3(vec3 p){return fract(sin(dot(p,vec3(12.99,78.23,37.72)))*43758.55);}
// vHI.w packs zombie (bit 0) and long sleeves (bit 1). Interpolation can turn 2 into 1.9999998, so round before reading the bits, or living people get zombie paint in speckles
float hZed(){return mod(floor(vHI.w+.5),2.);}
vec3 humanColor(){float slot=vHI.x,bone=vHI.y,seed=vHI.z,zed=hZed(),vs=vHK.z,sp=vHK.y;
 vec3 vi=floor(vHL/vs-vHN*.5+.0005);float r=fh3(vi+vec3(bone*7.13,bone*1.71,seed*3.3)),r2=fh3(vi*1.31+vec3(seed*17.,bone*3.,9.));
 vec3 c=vHC*vHK.x*(1.+(r-.5)*.03);
 if(sp>.5&&sp<1.5)c=zed>.5?vec3(1.,.3,.1):vec3(.03,.024,.02);
 else if(sp>1.5)c=zed>.5?vec3(.1,.008,.008):c*.62;
 if(zed>.5&&sp<.5){bool cloth=(slot>.5&&slot<2.5)||(slot>8.5&&slot<9.5&&vHI.w>1.5);
  vec3 vb=floor(vi*.5);float p1=fh3(vb+seed*5.1+bone*3.7),p2=fh3(vb*1.7+seed*9.3+bone);
  if(cloth&&p1>.8)c=vHS*(.55+.2*r);
  if(p2<.1+.08*step(slot,.5))c=mix(c,vec3(.11,.012,.01),.8);
  c*=.84+.2*fh3(floor(vi*.34)+seed);}
 return c;}
`;
 const MAT=new THREE.MeshStandardMaterial({color:0xffffff,roughness:.85,metalness:0});
 MAT.onBeforeCompile=sh=>{sh.uniforms.uT=U.uT;sh.vertexShader=VDECL+sh.vertexShader.replace('#include <beginnormal_vertex>','vec3 objectNormal=vec3(normal);vec3 hP=position;humanPose(hP,objectNormal);').replace('#include <begin_vertex>','vec3 transformed=hP;');
  sh.vertexShader=sh.vertexShader.replace('#include <project_vertex>','#include <project_vertex>\nif(aB.w>.5){float dd=max(length(mvPosition.xyz),.1);mvPosition.xyz*=1.-aB.w*max(.004,dd*.00018)/dd;gl_Position=projectionMatrix*mvPosition;}');
  sh.fragmentShader=FDECL+sh.fragmentShader.replace('#include <color_fragment>','#include <color_fragment>\ndiffuseColor.rgb*=humanColor();').replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\nroughnessFactor=vHR;').replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\nif(vHK.y>.5&&vHK.y<1.5&&hZed()>.5)totalEmissiveRadiance+=vec3(2.6,.6,.2);')};
 const DEP=new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking});
 DEP.onBeforeCompile=sh=>{sh.uniforms.uT=U.uT;sh.vertexShader=VDECL+sh.vertexShader.replace('#include <begin_vertex>','vec3 objectNormal=vec3(normal);vec3 hP=position;humanPose(hP,objectNormal);vec3 transformed=hP;')};
 function mk(a,fi){const{G,tris}=build(a,LODF[fi]),A={};
  for(const[k,n]of[['iA',4],['iB',4],['iCa',3],['iCb',3]]){const a=new THREE.InstancedBufferAttribute(new Float32Array(MAXE*n),n);a.setUsage(THREE.DynamicDrawUsage);G.setAttribute(k,a);A[k]=a}
  const m=new THREE.InstancedMesh(G,MAT,MAXE);m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);m.frustumCulled=false;m.castShadow=true;m.receiveShadow=true;m.customDepthMaterial=DEP;m.count=0;m.visible=false;scene.add(m);
  return {m,A,n:0,tris,a,fi}}
 const L=[],M={};for(const a of ARCH)M[a]=[null,null,null,null];
 const JOBS=[];for(const fi of[3,2,1,0])for(const a of ARCH)JOBS.push([a,fi]);
 function work(){const t0=performance.now();while(JOBS.length&&performance.now()-t0<14){const[a,fi]=JOBS.shift(),l=mk(a,fi);M[a][fi]=l;L.push(l)}if(JOBS.length)setTimeout(work,0);else redraw()}
 setTimeout(work,0);
 // looks
 const hx=(i,k)=>{const x=Math.sin(i*127.1+k*311.7)*43758.5453;return x-Math.floor(x)};
 const C=a=>a.map(h=>LIN(h));
 const SH=C([0x6b4f3a,0x3c4a5c,0x5a5a5a,0x7a2e2e,0x3f5a3a,0xb0a48a,0x2a2a2e,0x8a6a3a,0x4a6a8a,0xa04a2a,0x6a6a62,0x2e4a46]),
  PA=C([0x2e3440,0x3c4a64,0x4a4038,0x2a2a2a,0x5a5444,0x3a4030,0x2c3a52]),SK=C([0xe0b090,0xc89870,0xa87850,0x8a5a3a,0x6a4028,0xf0c8a8,0xd8a888]),
  HA=C([0x2a2018,0x4a3020,0x1a1a1a,0x8a6a40,0x6a6a6a,0x5a2a1a,0xb89060,0x3a2a1e]),GE=C([0x4a4a3a,0x3a3a3a,0x5a4a3a,0x2a3a4a,0x5a5a4a,0x6a3a2a]),
  ZS=C([0x8a9a78,0x9aa088,0x7a8a6a,0xa0a090,0x8a8070,0x96a084]),ZC=C([0x4a4440,0x5a5048,0x3a4048,0x6a5a4a,0x50483a,0x6a6a60,0x4a3a3a,0x5a6070]),ZP=C([0x2a2c30,0x3a3a34,0x4a4238,0x30343a,0x40362e]);
 const MIL=C([0x8a7a5a,0x5a5a3a,0x9a8a68,0x6a6448,0x4a5040,0x7a6a4a]),MILP=C([0x7a6a4a,0x5a5438,0x4a4a3a,0x8a7a5a,0x3e4232]),MILG=C([0x4a5232,0x5a5a3a,0x6a6040,0x3a4030,0x7a6a4a,0x50503a]),
  HATS=C([0x3a3a34,0x5a2a22,0x2a3448,0x6a5a3a,0x2e3a2a,0x7a6a50,0x1e1e22]);
 // outfits: Wardens dress like soldiers, raiders favour hoods and beanies, drifters wear what they had on
 function look(e){if(e.lk&&e.lkc===e.col)return e.lk;const h=k=>hx(e.id+1,k),pk=(a,k)=>a[Math.floor(h(k)*a.length)%a.length],z=e.zed,fa=e.fac;
  const lk={seed:h(1),s:.95+h(2)*.08};lk.skin=(z?pk(ZS,5):pk(SK,5)).clone();lk.hair=pk(HA,6).clone();let f=0;
  if(z){lk.arch='zombie';lk.shirt=pk(ZC,3).clone();lk.pants=pk(ZP,4).clone();lk.gear=pk(GE,7).clone();lk.band=pk(HATS,15).clone();
   if(h(10)<.8)f|=h(11)<.7?128:64;if(h(12)<.5)f|=256;if(h(8)<.08)f|=16|32768;if(h(13)<.15)f|=2048}
  else{const mil=fa==='wardens'||(fa==='you'&&h(16)<.2),u=h(30);
   const A=lk.arch=mil?'soldier':fa==='reavers'?(u<.55?'raider':'hooded'):fa==='scrappers'?(u<.5?'scav':u<.75?'hooded':'civil'):(u<.38?'civil':u<.64?'tee':u<.84?'scav':'hooded');
   lk.shirt=(mil?pk(MIL,3):pk(SH,3)).clone();lk.pants=(mil?pk(MILP,4):pk(PA,4)).clone();lk.gear=(mil?pk(MILG,7):pk(GE,7)).clone();lk.band=ccol(e.col).clone().multiplyScalar(.6);
   f|=2|1024;
   if(A==='soldier'){f|=4096|256|(h(8)<.84?8:16|128);if(h(9)<.7)f|=4;if(h(17)<.55)f|=16384;if(h(13)<.12)f|=2048}
   else if(A==='hooded'){f|=512;if(h(12)<.75)f|=256;if(h(13)<.4)f|=2048;if(h(18)<.3)f|=4096}
   else if(A==='civil'){f|=128;if(h(8)<.35)f|=16;if(h(12)<.7)f|=256;if(h(13)<.3)f|=2048;if(h(19)<.12)f|=4}
   else if(A==='scav'){if(h(8)<.6)f|=32;if(h(11)<.6||!(f&32))f|=64;if(h(12)<.8)f|=256;if(h(18)<.35)f|=4096}
   else if(A==='raider'){f|=h(8)<.38?8192:64;if(h(13)<.55)f|=2048;if(h(12)<.6)f|=256;if(h(18)<.4)f|=4096}
   else{f|=h(11)<.6?128:64;if(h(8)<.3)f|=16}
   if(h(21)<.5)f|=32768;
   lk.pack=h(14)<(mil?.6:A==='scav'?.6:.34)}
  const q=c=>{const g=v=>Math.round(Math.sqrt(clamp(v,0,1))*255);return g(c.r)*65536+g(c.g)*256+g(c.b)};lk.pk=[q(lk.shirt),q(lk.pants),q(lk.skin),q(lk.hair),q(lk.gear),q(lk.band||lk.gear)];
  lk.f=f;e.lk=lk;e.lkc=e.col;return lk}
 const FR=new THREE.Frustum(),FM=new THREE.Matrix4(),FS=new THREE.Sphere(),Q1=new THREE.Quaternion(),Q2=new THREE.Quaternion(),YA=new THREE.Vector3(0,1,0),XA=new THREE.Vector3(1,0,0),P3=new THREE.Vector3(),S3=new THREE.Vector3(),MM=new THREE.Matrix4();
 function begin(){FM.multiplyMatrices(cam.projectionMatrix,cam.matrixWorldInverse);FR.setFromProjectionMatrix(FM);for(const l of L)l.n=0;WEAP.begin()}
 // pose: 0 standing, 1 asleep on the back, 2 dead; dead bodies may lie face down
 function put(e,x,y,z,ry,pose,down,lod){FS.center.set(x,y+.9,z);FS.radius=1.4;if(!FR.intersectsSphere(FS))return;
  const dx=x-cam.position.x,dy=y-cam.position.y,dz=z-cam.position.z,d2=dx*dx+dy*dy+dz*dz,k2=HUMLOD*HUMLOD,lk=look(e),set=M[lk.arch],w=lod??(d2<56*k2?0:d2<420*k2?1:d2<3000*k2?2:3);
  let l=set[w];for(let k=1;k<4&&!l;k++)l=set[w+k]||set[w-k];if(!l||l.n>=MAXE)return;const i=l.n++;
  Q1.setFromAxisAngle(YA,ry);if(pose)Q1.multiply(Q2.setFromAxisAngle(XA,down?Math.PI/2:-Math.PI/2));P3.set(x,y+(pose?.11:0),z);S3.setScalar(lk.s);MM.compose(P3,Q1,S3);MM.toArray(l.m.instanceMatrix.array,i*16);
  const A=l.A;let f=lk.f;if(lk.pack)f|=1;if(e.inv){packCalc(e);if(e.packW>=1)f|=1}if(pose===2)f&=~2;if(w<=1&&!pose&&(f&2)&&WEAP.mount(e,x,y,z,ry,lk.s))f|=65536;
  let a=A.iA.array;a[i*4]=e.ph||0;a[i*4+1]=pose?0:e.gait||0;a[i*4+2]=e.aimW||0;a[i*4+3]=e.zed?1:0;
  a=A.iB.array;a[i*4]=lk.seed;a[i*4+1]=clamp((e.hit||0)/.15,0,1);a[i*4+2]=pose;a[i*4+3]=f;
  a=A.iCa.array;const K=lk.pk;a[i*3]=K[0];a[i*3+1]=K[1];a[i*3+2]=K[2];a=A.iCb.array;a[i*3]=K[3];a[i*3+1]=K[4];a[i*3+2]=K[5]}
 function end(dt){U.uT.value+=dt;WEAP.end();for(const l of L){l.m.count=l.n;l.m.visible=l.n>0;l.m.instanceMatrix.needsUpdate=true;for(const k in l.A){const a=l.A[k];a.needsUpdate=true;a.updateRange.offset=0;a.updateRange.count=Math.max(1,l.n)*a.itemSize}
  l.m.instanceMatrix.updateRange.offset=0;l.m.instanceMatrix.updateRange.count=Math.max(1,l.n)*16}}
 return {L,M,U,begin,put,end,look,ready:()=>!JOBS.length}})();
// walking: the stride follows real ground speed so feet do not skate; heading eases round; units speed up and slow down
function gaitTick(e,dt){const mx=e.x-(e.gx??e.x),mz=e.z-(e.gz??e.z);e.gx=e.x;e.gz=e.z;let d=Math.hypot(mx,mz);if(d>2.5)d=0;
 const v=Math.min(12,d/Math.max(dt,1e-3));e.vs=(e.vs||0)+(v-(e.vs||0))*Math.min(1,dt*(v>(e.vs||0)?6:9));
 const rn=clamp((e.vs-2.7)/2.3,0,1);e.ph=(e.ph||0)+d/(e.zed?1.2+rn*.9:1.32+rn*1.45)*6.2832;
 e.gait=e.vs<.12?0:Math.min(1,e.vs/1.2)+rn;
 const want=!e.zed&&((e.tgt&&!e.tgt.dead&&dist(e,e.tgt)<45)||(e===P&&S.mode==='tps'&&(lmb||S.aimHold)));e.aimW=(e.aimW||0)+((want?1:0)-(e.aimW||0))*Math.min(1,dt*7);
 let dr=e.face-e.ry;dr=Math.atan2(Math.sin(dr),Math.cos(dr));const tr=Math.min(1,dt*(e.zed?5:9));e.ry+=dr*tr}
// the dead stay where they fall for a while
const CORPSES=[];
const RSV=new THREE.Vector3();
function drawEnts(dt=0){HUM.begin();POLY.begin(dt);MARKS.begin();let nr=0;const rsc=S.mode==='rts'?1+TERR.strength()*(RC.h/55-1):1; // rings grow when zoomed out so units read as dots
 for(const e of ents){if(e.dead||(e===P&&S.fp&&S.mode==='tps')||(e.lv>0&&e.B&&cutHid(e.B,e.lv)))continue;if(S.mode==='rts'&&e.lv>=0&&rtsHid(e))continue;
  if(e.sleeping||!POLY.put(e,e.x,e.y,e.z,e.ry))HUM.put(e,e.x,e.y,e.z,e.ry,e.sleeping?1:0,0,e===P&&S.mode==='tps'?0:undefined);
  // team-coloured ring: bright when selected; in RTS view everyone gets a dim one so factions read at a glance
  if((e.sel||(S.mode==='rts'&&!e.zed))&&nr<890){M4.makeTranslation(e.x,e.y,e.z);T4.multiplyMatrices(M4,RINGM);if(rsc>1)T4.scale(RSV.set(rsc,rsc,rsc));IR.setMatrixAt(nr,T4);IR.setColorAt(nr,MARKS.ring(e,RC2));nr++}
  MARKS.bar(e,e.y)}
 for(let i=CORPSES.length-1;i>=0;i--){const c=CORPSES[i];c.t+=dt;if(c.t>240){CORPSES.splice(i,1);continue}if(c.lv>0&&c.B&&cutHid(c.B,c.lv))continue;if(S.mode==='rts'&&rtsHid(c))continue;HUM.put(c,c.x,c.y-Math.max(0,c.t-200)*.006,c.z,c.ry,2,c.down)}
 POLY.end();HUM.end(dt);MARKS.end();IR.count=nr;IR.instanceMatrix.needsUpdate=true;if(IR.instanceColor)IR.instanceColor.needsUpdate=true}

