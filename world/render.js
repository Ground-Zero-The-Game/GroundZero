'use strict';
/* ================= post: HDR scene, ambient occlusion, bloom, tone and grade ================= */
// The scene renders into a half-float target with a depth texture. Ambient occlusion is worked out at half
// resolution from depth alone, blurred with depth-aware weights and upsampled against full-res depth.
// Bloom is a 5-level dual filter. The composite tone maps (ACES), grades and hands an 8-bit image to FXAA.
const POST=(()=>{
 const X=ren.extensions,gl2=ren.capabilities.isWebGL2;
 const half=gl2?(X.has('EXT_color_buffer_float')||X.has('EXT_color_buffer_half_float')):(X.has('OES_texture_half_float')&&X.has('EXT_color_buffer_half_float'));
 const ok=half&&(gl2||X.has('WEBGL_depth_texture'));
 const TY=THREE.HalfFloatType;
 const RT=(t,d)=>{const r=new THREE.WebGLRenderTarget(4,4,{type:t,format:THREE.RGBAFormat,minFilter:THREE.LinearFilter,magFilter:THREE.LinearFilter,depthBuffer:!!d,stencilBuffer:false,generateMipmaps:false});
  if(d){r.depthTexture=new THREE.DepthTexture(4,4);r.depthTexture.type=THREE.UnsignedIntType}return r};
 const main=RT(TY,1),ao1=RT(TY),ao2=RT(TY),ldr=RT(THREE.UnsignedByteType),down=[],up=[];
 for(let i=0;i<5;i++){down.push(RT(TY));up.push(RT(TY))}
 const qs=new THREE.Scene(),qc=new THREE.OrthographicCamera(-1,1,1,-1,0,1),quad=new THREE.Mesh(new THREE.PlaneGeometry(2,2));quad.frustumCulled=false;qs.add(quad);
 const VQ='varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}';
 const SM=(fs,u)=>new THREE.ShaderMaterial({uniforms:u,vertexShader:VQ,fragmentShader:'varying vec2 vUv;\n'+fs,depthTest:false,depthWrite:false});
 const V2=()=>({value:new THREE.Vector2()}),F=v=>({value:v}),T=()=>({value:null});
 const LZ='uniform float uN,uF;float lz(float d){return uN*uF/(uF-d*(uF-uN));}\n';
 // --- ambient occlusion: normal-oriented samples on a spiral, radius in metres, faded with distance
 const mAO=SM(LZ+`uniform sampler2D tD;uniform vec2 uTx,uTan;uniform float uPS,uR,uI;
vec3 vp(vec2 u){float z=lz(texture2D(tD,u).x);return vec3((u*2.-1.)*uTan*z,-z);}
void main(){float d=texture2D(tD,vUv).x;if(d>.99999){gl_FragColor=vec4(1.,uF,0.,1.);return;}
 vec3 P=vp(vUv);float z=-P.z;
 vec3 pr=vp(vUv+vec2(uTx.x,0.)),pl=vp(vUv-vec2(uTx.x,0.)),pu=vp(vUv+vec2(0.,uTx.y)),pd=vp(vUv-vec2(0.,uTx.y));
 vec3 dx=abs(pr.z-P.z)<abs(P.z-pl.z)?pr-P:P-pl,dy=abs(pu.z-P.z)<abs(P.z-pd.z)?pu-P:P-pd;
 vec3 n=normalize(cross(dx,dy));
 float rp=clamp(uR*uPS/z,3.,120.);
 float ang=6.2831853*fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))));
 float s=0.,s2=0.;
 for(int i=0;i<12;i++){float a=(float(i)+.5)/12.;float th=a*43.98+ang;
  vec2 o=vec2(cos(th),sin(th))*a*rp*uTx;vec3 v=vp(vUv+o)-P;float L=length(v);
  float c=dot(v,n)/(L+.0001);float fo=1.-smoothstep(uR*.6,uR*1.4,L);
  s+=max(c-.12,0.)*fo;
  // a second, wider ring for big shapes: alleys, under eaves, the foot of a wall
  vec3 v2=vp(vUv+o*3.2)-P;float L2=length(v2);s2+=max(dot(v2,n)/(L2+.0001)-.2,0.)*(1.-smoothstep(uR*2.,uR*4.,L2));}
 float ao=1.-uI*(s+.6*s2)/12.;ao=clamp(ao,0.,1.);ao=mix(ao,1.,smoothstep(60.,110.,z));
 gl_FragColor=vec4(ao,z,0.,1.);}`,{tD:T(),uTx:V2(),uTan:V2(),uN:F(.1),uF:F(900),uPS:F(500),uR:F(.9),uI:F(1.6)});
 const mBl=SM(`uniform sampler2D tA;uniform vec2 uDir;
void main(){vec2 c=texture2D(tA,vUv).rg;float z=c.y,s=c.x,w=1.;
 for(int i=-4;i<=4;i++){if(i==0)continue;vec2 t=texture2D(tA,vUv+uDir*float(i)).rg;
  float g=exp(-float(i*i)*.09)*max(0.,1.-abs(t.y-z)/(.04*z+.08));s+=t.x*g;w+=g;}
 gl_FragColor=vec4(s/w,z,0.,1.);}`,{tA:T(),uDir:V2()});
 // --- bloom
 const mBr=SM(`uniform sampler2D tS;uniform float uTh,uKn;
void main(){vec3 c=texture2D(tS,vUv).rgb;c=min(c,vec3(60.));float l=max(c.r,max(c.g,c.b));
 float q=clamp(l-uTh+uKn,0.,2.*uKn);q=q*q/(4.*uKn+.0001);float k=max(q,l-uTh)/max(l,.0001);gl_FragColor=vec4(c*k,1.);}`,{tS:T(),uTh:F(1.6),uKn:F(.6)});
 const mDn=SM(`uniform sampler2D tI;uniform vec2 uTx;
void main(){vec3 s=texture2D(tI,vUv).rgb*4.;s+=texture2D(tI,vUv-uTx).rgb;s+=texture2D(tI,vUv+uTx).rgb;
 s+=texture2D(tI,vUv+vec2(uTx.x,-uTx.y)).rgb;s+=texture2D(tI,vUv-vec2(uTx.x,-uTx.y)).rgb;gl_FragColor=vec4(s/8.,1.);}`,{tI:T(),uTx:V2()});
 const mUp=SM(`uniform sampler2D tI,tC;uniform vec2 uTx;
void main(){vec2 h=uTx;vec3 s=texture2D(tI,vUv+vec2(-h.x*2.,0.)).rgb+texture2D(tI,vUv+vec2(h.x*2.,0.)).rgb+texture2D(tI,vUv+vec2(0.,h.y*2.)).rgb+texture2D(tI,vUv+vec2(0.,-h.y*2.)).rgb;
 s+=2.*(texture2D(tI,vUv+h).rgb+texture2D(tI,vUv-h).rgb+texture2D(tI,vUv+vec2(h.x,-h.y)).rgb+texture2D(tI,vUv+vec2(-h.x,h.y)).rgb);
 gl_FragColor=vec4(s/12.+texture2D(tC,vUv).rgb,1.);}`,{tI:T(),tC:T(),uTx:V2()});
 // --- composite: AO, bloom, sun haze, ACES, grade
 const mCo=SM(LZ+`uniform sampler2D tS,tA,tB,tD;uniform vec2 uHR;uniform float uExp,uAO,uBl,uSat,uCon,uT,uNight;uniform vec3 uLift,uGain,uHaze;uniform vec2 uSun;uniform float uSunV,uDbg;
vec3 aces(vec3 c){c*=1./.6;c=mat3(.59719,.07600,.02840,.35458,.90834,.13383,.04823,.01566,.83777)*c;
 vec3 a=c*(c+.0245786)-.000090537,b=c*(.983729*c+.4329510)+.238081;c=a/b;
 return clamp(mat3(1.60475,-.10208,-.00327,-.53108,1.10813,-.07276,-.07367,-.00605,1.07602)*c,0.,1.);}
vec3 srgb(vec3 c){return mix(c*12.92,1.055*pow(c,vec3(1./2.4))-.055,step(.0031308,c));}
void main(){vec3 c=texture2D(tS,vUv).rgb;float d=texture2D(tD,vUv).x;
 if(d<.99999){float zf=lz(d);vec2 hp=vUv*uHR-.5,f=fract(hp),b=(floor(hp)+.5)/uHR,o=1./uHR;
  vec2 a0=texture2D(tA,b).rg,a1=texture2D(tA,b+vec2(o.x,0.)).rg,a2=texture2D(tA,b+vec2(0.,o.y)).rg,a3=texture2D(tA,b+o).rg;
  vec4 w=vec4((1.-f.x)*(1.-f.y),f.x*(1.-f.y),(1.-f.x)*f.y,f.x*f.y)/(vec4(abs(a0.y-zf),abs(a1.y-zf),abs(a2.y-zf),abs(a3.y-zf))+.02*zf+.01);
  float ao=dot(w,vec4(a0.x,a1.x,a2.x,a3.x))/dot(w,vec4(1.));
  c*=mix(1.,ao,uAO);if(uDbg>.5){gl_FragColor=vec4(vec3(ao),1.);return;}}
 c+=texture2D(tB,vUv).rgb*uBl;
 // warm haze looking toward a low sun
 vec2 sd=(vUv-uSun)*vec2(uHR.x/uHR.y,1.);c+=uHaze*uSunV*(exp(-dot(sd,sd)*5.)*.6+exp(-dot(sd,sd)*60.)*.8);
 c=aces(c*uExp);c=srgb(c);
 float l=dot(c,vec3(.2126,.7152,.0722));
 c=mix(vec3(l),c,uSat);
 c=c*uGain+uLift*(1.-c);
 c+=(vec3(-.012,.006,.028)*(1.-l)*(1.-l)+vec3(.02,.006,-.025)*l*l)*(1.-uNight*.5);
 c=clamp(c,0.,1.);c=mix(c,c*c*(3.-2.*c),uCon);
 gl_FragColor=vec4(c,dot(c,vec3(.299,.587,.114)));}`,
 {tS:T(),tA:T(),tB:T(),tD:T(),uHR:V2(),uN:F(.1),uF:F(900),uExp:F(1.25),uAO:F(.85),uBl:F(.18),uSat:F(1.12),uCon:F(.22),uT:F(0),uNight:F(0),
  uLift:{value:new THREE.Vector3(.006,.008,.014)},uGain:{value:new THREE.Vector3(1,1,1)},uHaze:{value:new THREE.Vector3(.9,.55,.25)},uSun:V2(),uSunV:F(0),uDbg:F(0)});
 // --- FXAA, vignette, grain, to the screen
 const mFi=SM(`uniform sampler2D tL;uniform vec2 uTx;uniform float uT,uVig,uGr;
void main(){vec2 p=vUv;vec4 m=texture2D(tL,p);
 float nw=texture2D(tL,p+vec2(-1.,-1.)*uTx).a,ne=texture2D(tL,p+vec2(1.,-1.)*uTx).a,sw=texture2D(tL,p+vec2(-1.,1.)*uTx).a,se=texture2D(tL,p+vec2(1.,1.)*uTx).a,lm=m.a;
 float mn=min(lm,min(min(nw,ne),min(sw,se))),mx=max(lm,max(max(nw,ne),max(sw,se)));vec3 c=m.rgb;
 if(mx-mn>max(.04,mx*.1)){vec2 dir=vec2(-((nw+ne)-(sw+se)),((nw+sw)-(ne+se)));
  float rd=max((nw+ne+sw+se)*.03125,1./128.);float rm=1./(min(abs(dir.x),abs(dir.y))+rd);
  dir=clamp(dir*rm,vec2(-8.),vec2(8.))*uTx;
  vec3 a=.5*(texture2D(tL,p+dir*(1./3.-.5)).rgb+texture2D(tL,p+dir*(2./3.-.5)).rgb);
  vec3 b=a*.5+.25*(texture2D(tL,p-dir*.5).rgb+texture2D(tL,p+dir*.5).rgb);float lb=dot(b,vec3(.299,.587,.114));
  c=(lb<mn||lb>mx)?a:b;}
 vec2 q=vUv-.5;c*=1.-uVig*smoothstep(.18,.75,dot(q,q)*1.6);
 float g=fract(sin(dot(gl_FragCoord.xy+fract(uT)*vec2(61.3,17.9),vec2(12.9898,78.233)))*43758.5453);c+=(g-.5)*uGr;
 gl_FragColor=vec4(c,1.);}`,{tL:T(),uTx:V2(),uT:F(0),uVig:F(.42),uGr:F(.03)});
 const pass=(m,rt)=>{quad.material=m;ren.setRenderTarget(rt);ren.render(qs,qc)};
 const sz=new THREE.Vector2(),sv=new THREE.Vector3();let W=0,H=0,t=0;
 function size(){ren.getDrawingBufferSize(sz);W=Math.max(4,sz.x|0);H=Math.max(4,sz.y|0);
  main.setSize(W,H);ldr.setSize(W,H);const hw=Math.max(2,W>>1),hh=Math.max(2,H>>1);ao1.setSize(hw,hh);ao2.setSize(hw,hh);
  for(let i=0;i<5;i++){down[i].setSize(Math.max(2,W>>(i+1)),Math.max(2,H>>(i+1)));up[i].setSize(Math.max(2,W>>(i+1)),Math.max(2,H>>(i+1)))}}
 function render(dt){t+=dt||0;
  ren.setRenderTarget(main);ren.render(scene,cam);
  const th=Math.tan(cam.fov*Math.PI/360),hw=ao1.width,hh=ao1.height;
  let u=mAO.uniforms;u.tD.value=main.depthTexture;u.uTx.value.set(1/W,1/H);u.uTan.value.set(th*cam.aspect,th);u.uN.value=cam.near;u.uF.value=cam.far;u.uPS.value=.5*H/th;
  pass(mAO,ao1);
  u=mBl.uniforms;u.tA.value=ao1.texture;u.uDir.value.set(1/hw,0);pass(mBl,ao2);u.tA.value=ao2.texture;u.uDir.value.set(0,1/hh);pass(mBl,ao1);
  mBr.uniforms.tS.value=main.texture;pass(mBr,down[0]);
  for(let i=1;i<5;i++){mDn.uniforms.tI.value=down[i-1].texture;mDn.uniforms.uTx.value.set(1/down[i-1].width,1/down[i-1].height);pass(mDn,down[i])}
  for(let i=3;i>=0;i--){const src=i===3?down[4]:up[i+1];mUp.uniforms.tI.value=src.texture;mUp.uniforms.tC.value=down[i].texture;mUp.uniforms.uTx.value.set(.5/src.width,.5/src.height);pass(mUp,up[i])}
  u=mCo.uniforms;u.tS.value=main.texture;u.tA.value=ao1.texture;u.tB.value=up[0].texture;u.tD.value=main.depthTexture;u.uHR.value.set(hw,hh);u.uN.value=cam.near;u.uF.value=cam.far;u.uT.value=t;
  // where the sun sits on screen, for the haze
  sv.copy(sun.position).sub(sun.target.position).normalize().multiplyScalar(400).add(cam.position).project(cam);
  const inFront=sv.z<1;u.uSun.value.set(sv.x*.5+.5,sv.y*.5+.5);u.uSunV.value=inFront?POST.haze:0;
  pass(mCo,ldr);
  u=mFi.uniforms;u.tL.value=ldr.texture;u.uTx.value.set(1/W,1/H);u.uT.value=t;pass(mFi,null)}
 return {ok,size,render,haze:0,mCo,mAO,mFi,mBr}})();

// Quality presets. Auto starts at medium, trims the render resolution when frames run long and drops to low if that is not enough.
const QP={low:{mx:.75,mn:.5,sm:1024,post:false,soft:false,lod:.6},med:{mx:1,mn:.55,sm:2048,post:true,soft:false,lod:.85},high:{mx:1.5,mn:.7,sm:2048,post:true,soft:true,lod:1}};
const RUN={raf:0,hid:document.hidden,off:false,blur:false,need:true,prev:0,acc:0,ft:16.7,lastDraw:0,scale:1,chg:0,bad:9,badT:0,pre:'med'};
const qpre=()=>SET.q==='auto'?RUN.pre:(QP[SET.q]?SET.q:'med');
function applyQuality(){const Q=QP[qpre()];SET.post=Q.post&&POST.ok;
 RUN.scale=clamp(RUN.scale,Q.mn,Math.min(Q.mx,Math.max(1,devicePixelRatio)));ren.setPixelRatio(RUN.scale);ren.setSize(innerWidth,innerHeight);
 ren.shadowMap.enabled=SET.shadows;sun.castShadow=SET.shadows;ren.shadowMap.type=Q.soft?THREE.PCFSoftShadowMap:THREE.PCFShadowMap;
 if(sun.shadow.mapSize.x!==Q.sm){sun.shadow.mapSize.set(Q.sm,Q.sm);if(sun.shadow.map){sun.shadow.map.dispose();sun.shadow.map=null}}HUMLOD=Q.lod;
 const pp=SET.post;ren.toneMapping=pp?THREE.NoToneMapping:THREE.ACESFilmicToneMapping;cvs.style.filter=pp?'':'saturate(1.18) contrast(1.06)';VIG.style.display=pp?'none':'';if(pp)POST.size();
 scene.traverse(o=>{if(o.material)o.material.needsUpdate=true});RUN.need=true;if(typeof kick==='function')kick()}
function setScale(v){RUN.scale=v;RUN.chg=performance.now();ren.setPixelRatio(v);ren.setSize(innerWidth,innerHeight);if(SET.post&&POST.ok)POST.size();RUN.need=true;kick()}
// frame pacing: keep to the frame cap; when frames run long, render fewer pixels
function adapt(now){const fd=RUN.lastDraw?now-RUN.lastDraw:0;RUN.lastDraw=now;if(!fd||fd>400)return;RUN.ft+=(fd-RUN.ft)*.05;
 if(now-RUN.chg<1800)return;const Q=QP[qpre()],tgt=1000/(SET.cap||60),top=Math.min(Q.mx,Math.max(1,devicePixelRatio));
 if(now-RUN.badT>30000){RUN.bad=9;RUN.badT=now}
 if(RUN.ft>tgt*1.22){if(RUN.scale>Q.mn+.02){RUN.bad=RUN.scale;RUN.badT=now;setScale(Math.max(Q.mn,RUN.scale*.86))}
  else if(SET.q==='auto'&&RUN.pre!=='low'&&now-RUN.chg>6000){RUN.pre='low';RUN.scale=QP.low.mx;applyQuality();RUN.chg=now}}
 else if(RUN.ft<tgt*1.07&&now-RUN.chg>4000&&RUN.scale<top-.02&&RUN.scale*1.08<RUN.bad)setScale(Math.min(top,RUN.scale*1.08))}
applyQuality();
const mc={},mat=c=>mc[c]||(mc[c]=new THREE.MeshStandardMaterial({color:LIN(c),roughness:.9}));
const BOX=new THREE.BoxGeometry(1,1,1),CONE=new THREE.ConeGeometry(1,1,4),CYL=new THREE.CylinderGeometry(.5,.5,1,8,1),CYLZ=new THREE.CylinderGeometry(.5,.5,1,6,1).rotateX(Math.PI/2);
// smooth normals for a non-indexed mesh: average the face normals that meet at each point
function smoothN(g){const p=g.attributes.position,acc=new Map(),a=new THREE.Vector3(),b=new THREE.Vector3(),c=new THREE.Vector3(),k=i=>Math.round(p.getX(i)*1e4)+','+Math.round(p.getY(i)*1e4)+','+Math.round(p.getZ(i)*1e4);
 for(let i=0;i<p.count;i+=3){a.fromBufferAttribute(p,i);b.fromBufferAttribute(p,i+1);c.fromBufferAttribute(p,i+2);const f=b.clone().sub(a).cross(c.clone().sub(a));for(let j=0;j<3;j++){const q=k(i+j);let s=acc.get(q);if(!s)acc.set(q,s=new THREE.Vector3());s.add(f)}}
 const n=g.attributes.normal;for(let i=0;i<p.count;i++){const s=acc.get(k(i)).clone().normalize();n.setXYZ(i,s.x,s.y,s.z)}return g}
// lumpy leaf clumps: an icosphere pushed in and out by a few waves
const BLOB=[0,1,2,3,4,5].map(sd=>{const g=new THREE.IcosahedronGeometry(1,sd<2?2:1),p=g.attributes.position,v=new THREE.Vector3();
 for(let i=0;i<p.count;i++){v.fromBufferAttribute(p,i).normalize();const w=Math.sin(v.x*3.1+sd*1.7)*Math.sin(v.y*2.9+sd)*Math.sin(v.z*3.3+sd*2.3)*.6+Math.sin(v.x*6.7+sd)*Math.sin(v.y*7.1+sd*.4)*Math.sin(v.z*6.3+sd*1.1)*.4,k=1+.17*w;p.setXYZ(i,v.x*k,v.y*k,v.z*k)}return smoothN(g)});
// one pine tier: a drooping star-shaped cone
const PINE=(()=>{const g=new THREE.ConeGeometry(1,1,14,2,false).toNonIndexed(),p=g.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),r=Math.hypot(x,z);if(r<1e-4)continue;
  const a=Math.atan2(z,x),k=Math.round((a/(Math.PI*2))*14+14)%2?.78:1;p.setXYZ(i,x*k,y-(r>.9&&k===1?.15:0),z*k)}return smoothN(g)})();
// the ground itself is the terrain mesh in terrain.js
// all static scenery is merged into one mesh per layer: the whole city is two draw calls.
// Every baked vertex carries aCut = building*8 + floor, so the shader can cut away floors above you.
const D3=new THREE.Object3D(),STAT=[],FLAT=[];let CUTV=-1;
const CUTD=new Uint8Array(64*64*4).fill(255),CUTT=new THREE.DataTexture(CUTD,64,64,THREE.RGBAFormat),CUTLV=new Uint8Array(4096).fill(255);CUTT.needsUpdate=true;
const CUTU={uCutB:{value:-1},uCutL:{value:99},uAll:{value:99},uCutT:{value:CUTT}};
function cutPatch(m){m.onBeforeCompile=sh=>{Object.assign(sh.uniforms,CUTU);
 sh.vertexShader='attribute float aCut;\nvarying float vCut;\n'+sh.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvCut=aCut;');
 sh.fragmentShader='uniform float uCutB;\nuniform float uCutL;\nuniform float uAll;\nuniform sampler2D uCutT;\nvarying float vCut;\n'+sh.fragmentShader.replace('#include <clipping_planes_fragment>','if(vCut>-.5){float cb=floor(vCut/8.+.01);float cl=vCut-cb*8.;float lim=texture2D(uCutT,(vec2(mod(cb,64.),floor(cb/64.))+.5)/64.).r*255.;if(cl>lim+.5||cl>uAll+.5)discard;}\n#include <clipping_planes_fragment>')};return m}
// ---- the voxel look: every static surface is drawn as small voxels with a material pattern, bevelled edges and contact shadow
let MID=0;const VS=[.25,.125,.125,.125,.25,.5,.25,.125,.125,.125,.25,.25,.25,.25,.125,.125,.125,.125,.125,.125,.25,.125,.125,.125,.125,.25,.25,.25,.25,.25,.25,.25,.25,.25];
const CUTGL='if(vCut>-.5){float cb=floor(vCut/8.+.01);float cl=vCut-cb*8.;float lim=texture2D(uCutT,(vec2(mod(cb,64.),floor(cb/64.))+.5)/64.).r*255.;if(cl>lim+.5||cl>uAll+.5)discard;}\n';
const VOXGL=`
uniform float uNight,uTime;uniform sampler2D uLM;
float vh(vec3 p){return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453);}
float h21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1.,0.)),f.x),mix(h21(i+vec2(0.,1.)),h21(i+vec2(1.,1.)),f.x),f.y);}
float fb(vec2 p){return vn(p)*.5+vn(p*2.03+7.1)*.25+vn(p*4.01+3.3)*.125+vn(p*8.05+1.7)*.0625;}
float crk(float g,float wm,float fwp){float dg=max(fwidth(g),1e-5),w=wm/max(fwp,1e-4);return (1.-smoothstep(0.,1.,abs(g)/dg/max(w,1.)))*min(1.,w);}
vec2 sp0(vec3 p,vec3 an){return vec2(an.x>.5?p.z:p.x,p.y);}
float gline(vec2 fr,float w){return 1.-smoothstep(0.,w,min(min(fr.x,1.-fr.x),min(fr.y,1.-fr.y)));}
vec3 vEm;
void voxShade(inout vec3 col){
 vEm=vec3(0.);
 vec3 n=normalize(vWN),an=abs(n);float m=floor(vMat+.5);bool vert=an.y<.5,top=n.y>.5;
 float cd=distance(vWP,cameraPosition),dth=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))));
 if(cd<.7||(m==10.&&dth>(cd-1.2)/2.8))discard;
 vec3 c=floor(vVox-n*.02),f=vVox-c;
 vec2 e=an.x>.5?f.yz:(an.y>.5?f.xz:f.xy);vec2 dd=min(e,1.-e);float ed=min(dd.x,dd.y);
 vec3 fw=fwidth(vVox);float det=1.-smoothstep(.2,.6,max(max(fw.x,fw.y),fw.z));
 float fwp=length(fwidth(vWP));float gd=1.-smoothstep(.015,.06,fwp);
 vec2 nq=vert?sp0(vWP,an):vWP.xz;float h=vn(nq*1.9+m*3.1),h2=vn(nq*2.7+m*7.3+vWP.y*.7);
 float amp=.12,bev=.2;float along=an.x>.5?vWP.z:vWP.x;vec2 sp=vec2(along,vWP.y);
 bool ext=m==1.||m==2.||m==4.||m==14.||m==15.;
 if(m==1.||m==14.){
  float bh=m==1.?.1:.2,bl=m==1.?.3:.4;float rr=floor(vWP.y/bh),sh=mod(rr,2.)*.5;float bc=floor(along/bl+sh);
  float d2=1.-smoothstep(.2,.8,fwp/bh);
  if(vert){float hb=vh(vec3(rr,bc,m));col*=mix(1.,.78+.36*hb,d2);float my=fract(vWP.y/bh),mx=fract(along/bl+sh);
   float mo=max(1.-smoothstep(0.,m==1.?.18:.08,my),1.-smoothstep(0.,m==1.?.06:.04,mx));col=mix(col,vec3(.24,.22,.19),mo*.8*d2);
   if(m==1.)col*=1.+.12*(step(.93,hb)-step(hb,.05));}
  amp=.05;bev=.08;}
 else if(m==2.){float d2=1.-smoothstep(.12,.45,fwp/.2);if(vert){float rr=floor(vWP.y/.2);col*=mix(1.,.93+.12*vh(vec3(rr,floor(along/2.7),2.)),d2);col*=mix(1.,mix(.5,1.,smoothstep(0.,.16,fract(vWP.y/.2))),d2);
   float pe=smoothstep(.71,.77,fb(sp*vec2(2.2,5.)+3.)+.12*vn(sp*14.));col=mix(col,vec3(.3,.27,.22)*(.8+.4*h),pe*.85);}amp=.04;bev=.06;}
 else if(m==3.||m==16.||m==17.){amp=.025;bev=.03;
  if(vert){float yl=mod(vWP.y+.001,3.2);
   if(m==16.){col*=1.-.08*step(.5,fract(along*3.));col*=1.+.05*step(.94,fract(along*6.+.5));}
   if(m==17.&&yl<1.45){vec2 t=fract(sp/.2);col=mix(col,vec3(.82,.84,.8),.35);col*=mix(.72,1.,smoothstep(0.,.07,min(min(t.x,1.-t.x),min(t.y,1.-t.y))));col*=.96+.08*h21(floor(sp/.2));}
   col*=.88+.16*fb(sp*vec2(.8,.5));
   float dmp=smoothstep(.58,.75,fb(sp*.35+9.));col*=1.-.28*dmp*(1.-smoothstep(0.,2.4,yl));
   col*=mix(.82,1.,smoothstep(0.,.5,yl));
   if(yl<.11)col=vec3(.6,.57,.52)*(.9+.1*h);}}
 else if(m==15.){amp=.05;bev=.06;if(vert){col*=.9+.14*fb(sp*vec2(1.4,.6));col*=1.-.35*crk(fb(sp*.9)-.5,.012,fwp)*step(.62,vn(sp*.2));}}
 else if(m==4.){amp=.04;bev=.08;
  if(top){amp=0.;bev=0.;vec2 p=vWP.xz/1.6;vec2 fi=floor(p),fr=fract(p);
   float j=gline(fr,.012+fwp*.5);float sh=h21(fi);col*=.9+.15*sh;col*=.8+.32*fb(vWP.xz*.45);
   if(sh>.8){col*=1.-.45*crk(vn(vWP.xz*1.9+sh*9.)-.5,.015,fwp);}
   col=mix(col,vec3(.09,.12,.045),j*step(.55,vn(vWP.xz*1.7))*.85);
   col*=1.-.35*j;col*=1.+(h21(floor(vWP.xz*30.))-.5)*.1*gd;}
  else if(vert){col*=.84+.26*fb(sp*vec2(1.2,.3));vec2 pq=fract(sp/vec2(2.4,1.6));col*=1.-.16*gline(pq,.012+fwp*.4);}}
 else if(m==5.){amp=0.;bev=0.;
  vec2 p=vWP.xz;col*=.8+.32*fb(p*.15)+.1*(vn(p*1.1)-.5);
  vec2 q=mod(p+230.,46.);q=min(q,46.-q);float lane=min(q.x,q.y);
  col*=1.+.07*(smoothstep(1.1,1.5,lane)-smoothstep(2.1,2.5,lane)+smoothstep(3.7,4.1,lane)-smoothstep(4.7,5.1,lane));
  col*=1.-.12*(1.-smoothstep(.2,.9,abs(lane-3.1)))*step(lane,5.9);
  vec2 pf=fract(p/vec2(3.7,2.3));if(h21(floor(p/vec2(3.7,2.3)))>.9&&pf.x>.08&&pf.x<.92&&pf.y>.12&&pf.y<.88)col*=.72;
  float rg=smoothstep(.45,.62,vn(p*.07+5.));float cr=crk(fb(p*.8)-.5,.025,fwp)*rg+crk(vn(p*2.1+3.)-.5,.012,fwp)*rg*step(.5,vn(p*.5));
  col*=1.-.55*cr;col=mix(col,vec3(.05,.07,.025),crk(fb(p*.8)-.5,.06,fwp)*rg*step(.68,vn(p*1.3))*.9);
  col*=1.+(h21(floor(p*22.))-.5)*.18*gd;}
 else if(m==6.){amp=.3;bev=0.;
  float g1=fb(vWP.xz*.2),g2=fb(vWP.xz*.9+4.);
  col*=mix(vec3(.5,.68,.4),vec3(.88,.78,.5),smoothstep(.36,.74,g1));col=mix(col,vec3(dot(col,vec3(.3,.5,.2))),.22);col*=.84+.28*vn(vWP.xz*vec2(13.,8.));
  col=mix(col,vec3(.17,.14,.09),smoothstep(.66,.8,g2)*.7);col*=.9+.2*vn(vWP.xz*3.);}
 else if(m==7.){if(!vert){float d2=1.-smoothstep(.12,.45,fwp/.16);float rr=floor(vWP.z/.16);col*=mix(1.,.8+.38*vh(vec3(rr,floor(vWP.x/1.3+rr*.37),7.)),d2);col*=mix(1.,mix(.55,1.,smoothstep(0.,.12,fract(vWP.z/.16))),d2);col*=.85+.2*fb(vWP.xz*.6);}amp=.1;bev=.1;}
 else if(m==8.){float d2=1.-smoothstep(.12,.45,fwp/.125);float rr=floor(vWP.y/.125);col*=mix(1.,.75+.42*vh(vec3(rr,floor(along/.32+mod(rr,2.)*.5),8.)),d2);
  col=mix(col,vec3(.15,.19,.07),smoothstep(.6,.75,fb(vWP.xz*.5+vWP.y))*.75);amp=.05;bev=.2;}
 else if(m==9.){amp=.03;bev=.3;col=mix(col,vec3(.33,.16,.07),smoothstep(.55,.78,fb(vWP.xz*1.3+vWP.y*.7))*.55);}
 else if(m==10.){amp=0.;bev=0.;float lf=fb(vec2(vWP.x+vWP.z*.6,vWP.y)*2.4+vWP.z)*.55+vn(vec2(vWP.x*.7-vWP.z,vWP.y)*9.)*.45;
   col*=mix(vec3(.78,.96,.7),vec3(1.16,1.03,.7),h2)*(.62+.62*lf);col*=mix(.5,1.08,smoothstep(-.7,.6,n.y));}
 else if(m==11.){amp=.06;bev=.1;if(vert){float u=fract(along*.4),v=fract(vWP.y/3.2);vec2 wi=vec2(floor(along*.4),floor(vWP.y/3.2));float wh=h21(wi+.37);
   bool win=u>.22&&u<.78&&v>.3&&v<.82,fr=u>.18&&u<.82&&v>.26&&v<.86;
   if(fr&&!win)col=col*.55+vec3(.22,.21,.2);
   if(v>.24&&v<.29&&u>.15&&u<.85)col=vec3(.5,.49,.46);
   if(win){vec3 g=vec3(.06,.075,.09)+vec3(.1,.13,.16)*smoothstep(.3,.82,v)*(.6+.4*h21(wi));
    if(wh>.88)g=vec3(.015);else if(wh>.7)g=vec3(.34,.31,.26)*(.75+.25*h21(wi*1.7));
    g=mix(g,vec3(.32,.32,.3),step(abs(u-.5),.012));col=g;
    if(wh>.52&&wh<.66)vEm=vec3(1.,.6,.28)*2.4*uNight*(.7+.3*h21(wi*3.1));}}}
 else if(m==12.){amp=.05;bev=0.;float w=smoothstep(.38,.68,fb(vWP.xz*1.9)+.15*vn(vWP.xz*9.));col=mix(col*.85,vec3(.1,.1,.09),w*.85);col*=1.-.5*crk(fb(vWP.xz*.8)-.5,.02,fwp);}
 else if(m==13.){amp=.35;bev=.12;col*=.82+.34*fb(vWP.xz*.8);}
 else if(m==19.){amp=.03;bev=0.;col*=.94+.08*fb(sp*2.);}
 else if(m==21.){amp=.06;bev=0.;col*=.86+.22*vn(vWP.xz*7.+vWP.y*5.);}
 else if(m==22.){amp=.02;bev=0.;}
 else if(m==23.){amp=0.;bev=0.;float u=(an.x>.5?vWP.z:vWP.x)*7.,id=floor(u);vec3 pc=vec3(h21(vec2(id,1.)),h21(vec2(id,2.)),h21(vec2(id,3.)));
  col=mix(col,pc,.55)*(.55+.6*h21(vec2(id,4.)));col*=step(.1,fract(u))*step(fract(u),.92)*step(.38,h21(vec2(id,5.)+floor(vWP.y*3.)))*.9+.06;}
 else if(m==20.){amp=.03;bev=0.;if(vert){float u=fract(along/3.2),yy=vWP.y,sid=floor(along/3.2),sh=h21(vec2(sid,7.));
   if(yy<3.25&&yy>.35&&u>.05&&u<.95){vec3 g=vec3(.04,.05,.06)+vec3(.09,.11,.13)*smoothstep(.35,3.2,yy);
    if(sh>.8)g=vec3(.34,.29,.22)*(.75+.25*step(.5,fract(yy*4.)));else if(sh>.62)g=mix(g,vec3(.012),step(.42,h21(floor(vec2(along*3.,yy*3.)))));
    g=mix(g,vec3(.22,.22,.2),max(step(abs(u-.5),.006),step(abs(yy-2.5),.02)));col=g;if(sh<.12)vEm=vec3(1.,.8,.5)*1.2*uNight;}
   else if(yy>3.35&&yy<4.15&&u>.03&&u<.97){col=vec3(h21(vec2(sid,1.)),h21(vec2(sid,2.)),h21(vec2(sid,3.)))*.55+.04;
    float tx=step(.45,h21(floor(vec2(along*7.,yy*9.))))*step(abs(yy-3.75),.18)*step(.15,u)*step(u,.85);col=mix(col,vec3(.85,.82,.72),tx*.85);if(sh<.3)vEm=col*.9*uNight;}}}
 else if(m==24.){amp=0.;bev=0.;float fl=.7+.3*sin(uTime*14.+vWP.y*9.+vWP.x*5.)*sin(uTime*9.3+vWP.z*7.);vEm=col*7.*fl;col*=.15;}
 else if(m==18.){amp=0.;bev=.1;float on=step(.12,texture2D(uLM,(vWP.xz+380.)/760.).r);vEm=vec3(1.,.78,.5)*9.*uNight*on;col*=1.-.6*on*uNight;}
 else if(m==25.){amp=.08;bev=0.;vec2 p=vWP.xz;
  col*=.84+.3*fb(p*.09)+.1*(vn(p*.8)-.5);col*=1.+(vn(p*5.3)-.5)*.1+(vn(p*17.)-.5)*.06*gd;
  float tuft=smoothstep(.6,.82,vn(p*2.3+vn(p*.35)*4.));col=mix(col,col*vec3(1.14,1.08,.78),tuft*.5);
  float clo=smoothstep(.7,.86,fb(p*.6+17.));col=mix(col,col*vec3(.78,.92,.62),clo*.45);
  col*=mix(.72,1.,smoothstep(.5,.92,n.y));}
 else if(m==26.){amp=.08;bev=0.;vec2 p=vWP.xz;float rw=fract(p.y/1.2);float ridge=smoothstep(0.,.4,rw)*smoothstep(1.,.6,rw);
  col*=.7+.4*ridge;col*=.86+.26*fb(p*.07);col*=1.+(vn(p*vec2(.4,6.))-.5)*.18+(vn(p*19.)-.5)*.08*gd;}
 else if(m==27.||m==30.||m==31.){amp=0.;bev=0.;vec2 p=vWP.xz;float a=abs(vVox.z),hw=vVox.y,s=vVox.x;
  col*=.8+.3*fb(p*.15)+.1*(vn(p*1.1)-.5);
  float rg=smoothstep(.42,.6,vn(p*.07+5.));float cr=crk(fb(p*.8)-.5,.025,fwp)*rg+crk(vn(p*2.1+3.)-.5,.012,fwp)*rg*step(.5,vn(p*.5));
  col*=1.-.5*cr;col=mix(col,vec3(.05,.07,.025),crk(fb(p*.8)-.5,.06,fwp)*rg*step(.66,vn(p*1.3))*.9);
  col=mix(col,vec3(.3,.27,.2),smoothstep(.62,.8,fb(p*.21+3.))*.4);
  col*=1.-.1*smoothstep(.55,1.,abs(fract(a/1.9)-.5)*2.)*step(a,hw-.8);
  col=mix(col,col*vec3(.9,.86,.78),smoothstep(hw-1.,hw,a)*.6);
  col*=1.+(vn(p*23.)-.5)*.1*gd;
  float wear=.55+.45*smoothstep(.25,.7,vn(p*.9+s*.01));vec3 yl=vec3(.62,.48,.12),wt=vec3(.66,.64,.58);
  if(m==27.){float ln=1.-smoothstep(.045,.06,abs(a-.13));col=mix(col,yl,ln*wear*.9);}
  if(m==30.){float ln=(1.-smoothstep(.06,.075,a))*step(fract(s/12.),.42);col=mix(col,yl,ln*wear*.9);float ed=1.-smoothstep(.05,.065,abs(a-(hw-.4)));col=mix(col,wt,ed*wear*.8);}
  if(m==31.)col*=1.05;}
 else if(m==28.){amp=.15;bev=0.;vec2 p=vWP.xz;float a=abs(vVox.z);col*=.82+.3*fb(p*.25)+.08*(vn(p*3.)-.5);
  float rut=1.-smoothstep(.25,.45,abs(a-.9));col=mix(col,col*vec3(.82,.78,.72),rut*.6);
  col=mix(col,vec3(.26,.3,.13)*(.8+.4*vn(p*4.)),(1.-smoothstep(.25,.45,a))*.7);
  col=mix(col,vec3(.24,.3,.12),smoothstep(vVox.y-.8,vVox.y,a)*.6);
  col*=1.+(vn(p*14.)-.5)*.18*gd;}
 else if(m==32.){amp=.2;bev=0.;vec2 p=vWP.xz;col*=.82+.25*fb(p*.3);col*=.82+.36*h21(floor(p*11.))*gd+.18*(1.-gd);col=mix(col,vec3(.26,.3,.13),smoothstep(.72,.85,fb(p*.5))*.5);}
 else if(m==29.){amp=0.;bev=0.;vec2 p=vWP.xz;col*=.86+.2*fb(p*.3);
  if(n.y>.5){float j=fract(vVox.x/1.5);float jn=max(1.-smoothstep(0.,.012+fwp*.6,j),1.-smoothstep(0.,.012+fwp*.6,1.-j));col*=1.-.35*jn;
   col=mix(col,vec3(.18,.24,.08),jn*step(.6,vn(p*3.))*.8);
   float rg=smoothstep(.55,.7,vn(p*.4+2.));col*=1.-.4*crk(fb(p*1.6)-.5,.02,fwp)*rg;
   col*=1.+(vn(p*21.)-.5)*.1*gd;col=mix(col,col*vec3(.85,.82,.74),smoothstep(.6,.85,fb(p*.5+7.))*.5);}
  else col*=1.08;}
 if(ext&&vert){
  col*=.8+.3*fb(vec2(along*.7,vWP.y*.09)+m);
  col*=mix(.6,1.,smoothstep(0.,.9,vWP.y));
  vec2 vq=sp;
  float iv=step(.62,vn(vq*.07+3.))*smoothstep(.76,.8,fb(vq*.55)+.2*vn(vq*7.)+.3*(1.-clamp(vWP.y/9.,0.,1.)));
  col=mix(col,mix(vec3(.05,.09,.03),vec3(.15,.23,.07),vn(vq*22.))*(.7+.55*vn(vq*41.)),iv);}
 col*=1.-amp*.35+amp*.7*h;
 if(n.y<-.5)col*=.65;
 if(vCut<-.5||(ext&&vert)){vec4 lm=texture2D(uLM,(vWP.xz+380.)/760.);float hf=1.-smoothstep(.5,7.,vWP.y);vEm+=col*(lm.rgb*uNight*4.+vec3(1.,.42,.12)*lm.a*(.5+3.5*uNight)*(.8+.2*sin(uTime*11.+vWP.x+vWP.z)))*hf;}
}
`;
const VU={uNight:{value:0},uLM:{value:null},uTime:{value:0}};
function voxMat(){const m=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.9,metalness:0});m.extensions={derivatives:true};
 m.onBeforeCompile=sh=>{Object.assign(sh.uniforms,CUTU,VU);
  sh.vertexShader='attribute float aCut;attribute vec3 aVox;attribute float aMat;\nvarying float vCut;varying vec3 vVox;varying float vMat;varying vec3 vWN;varying vec3 vWP;\n'+sh.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvCut=aCut;vVox=aVox;vMat=aMat;vWN=mat3(modelMatrix)*normal;vWP=(modelMatrix*vec4(transformed,1.)).xyz;');
  sh.fragmentShader='uniform float uCutB;\nuniform float uCutL;\nuniform float uAll;\nuniform sampler2D uCutT;\nvarying float vCut;varying vec3 vVox;varying float vMat;varying vec3 vWN;varying vec3 vWP;\n'+VOXGL+sh.fragmentShader.replace('#include <clipping_planes_fragment>',CUTGL+'#include <clipping_planes_fragment>').replace('#include <color_fragment>','#include <color_fragment>\nvoxShade(diffuseColor.rgb);totalEmissiveRadiance+=vEm;')};return m}
function slantBox(list,a,b,w,th,col,mid){const dx=b[0]-a[0],dy=b[1]-a[1],dz=b[2]-a[2],L=Math.hypot(dx,dy,dz);D3.position.set((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2);
 D3.rotation.set(-Math.atan2(dy,Math.hypot(dx,dz)),Math.atan2(dx,dz),0,'YXZ');D3.scale.set(w,th,L);D3.updateMatrix();list.push([BOX,D3.matrix.clone(),col,CUTV,mid]);D3.rotation.set(0,0,0,'XYZ')}
const FIRES=[];
function flames(x,y,z,s){const m=MID;MID=24;sAdd(STAT,BOX,x,y+.03*s,z,.5*s,.06*s,.5*s,0xff6a18);MID=m;FIRES.push({x,y:y+.05*s,z,s,acc:Math.random(),fa:Math.random()})}
function sAdd(list,geo,x,y,z,sx,sy,sz,col,ry=0){D3.position.set(x,y,z);D3.rotation.set(0,ry,0);D3.scale.set(sx,sy,sz);D3.updateMatrix();list.push([geo,D3.matrix.clone(),col,CUTV,MID])}
function bake(list,cast){const G=new Map();for(const it of list){const e=it[1].elements,k=Math.floor((e[12]+HALF+80)/92)*64+Math.floor((e[14]+HALF+80)/92);let l=G.get(k);if(!l)G.set(k,l=[]);l.push(it)}
 return [...G.values()].map(l=>bake1(l,cast))}
// boxes that sit on the ground or a floor lose their bottom face; normals, material ids and cut ids are packed small,
// and the CPU copies are dropped once the GPU has them
let SMAT=null,SDEP=null;const freeArr=function(){this.array=null};
function bake1(list,cast){let n=0;const parts=list.map(([g,m,c,cut,mid])=>{const q=g.index?g.toNonIndexed():g.clone();q.applyMatrix4(m);const e=m.elements;
  const nb=g===BOX&&e[13]-Math.hypot(e[4],e[5],e[6])/2<.32;n+=q.attributes.position.count-(nb?6:0);return[q,c,cut,mid||0,nb]});
 const pos=new Float32Array(n*3),nor=new Int8Array(n*3),col=new Float32Array(n*3),cuts=new Int16Array(n),vox=new Float32Array(n*3),mats=new Uint8Array(n),cc=new THREE.Color();let o=0;
 for(const[q,c,cut,mid,nb]of parts){const k=q.attributes.position.count,pa=q.attributes.position.array,na=q.attributes.normal.array,vs=1/VS[mid];cc.setHex(c).convertSRGBToLinear();
  for(let i=0;i<k;i++){if(nb&&i>=18&&i<24)continue;const a=o*3,b=i*3;pos[a]=pa[b];pos[a+1]=pa[b+1];pos[a+2]=pa[b+2];nor[a]=Math.round(na[b]*127);nor[a+1]=Math.round(na[b+1]*127);nor[a+2]=Math.round(na[b+2]*127);
   col[a]=cc.r;col[a+1]=cc.g;col[a+2]=cc.b;cuts[o]=cut;mats[o]=mid;vox[a]=pa[b]*vs;vox[a+1]=pa[b+1]*vs;vox[a+2]=pa[b+2]*vs;o++}q.dispose()}
 const g=new THREE.BufferGeometry(),F=(a,n,nz)=>new THREE.BufferAttribute(a,n,!!nz).onUpload(freeArr);g.setAttribute('position',F(pos,3));g.setAttribute('normal',F(nor,3,1));g.setAttribute('color',F(col,3));g.setAttribute('aCut',F(cuts,1));g.setAttribute('aVox',F(vox,3));g.setAttribute('aMat',F(mats,1));
 g.computeBoundingSphere();g.computeBoundingBox();
 if(!SMAT){SMAT=voxMat();SDEP=cutPatch(new THREE.MeshDepthMaterial({depthPacking:THREE.RGBADepthPacking}))}
 const m=new THREE.Mesh(g,SMAT);m.customDepthMaterial=SDEP;m.castShadow=cast;m.receiveShadow=true;m.matrixAutoUpdate=false;scene.add(m);return m}
function instanced(geo,max,cast,basic){const m=new THREE.InstancedMesh(geo,basic?new THREE.MeshBasicMaterial({color:0xffffff,side:THREE.DoubleSide}):new THREE.MeshStandardMaterial({color:0xffffff,roughness:.85}),max);
 m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);m.frustumCulled=false;m.castShadow=cast;m.receiveShadow=!basic;m.setColorAt(0,new THREE.Color());m.count=0;scene.add(m);return m}
const CC={};const ccol=h=>CC[h]||(CC[h]=LIN(h));

