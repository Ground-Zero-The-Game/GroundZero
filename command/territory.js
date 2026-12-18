'use strict';
/* ================= RTS territory overlay (backlog A6) =================
   Zoomed out in RTS view, each faction's ground is tinted in its colour, with a crisp front line,
   a soft glow just inside the border and a dashed outline around every base. It fades out as you
   zoom in so the map reads in detail. A faction only shows once your people have made contact
   with it (fog of war).
   How it is drawn: the CPU keeps a smooth influence field per faction (soft circles around bases,
   camps and people, eased over time so fronts glide instead of jump). The GPU turns that field
   into anti-aliased contours in screen pixels, so the lines stay sharp and the same width at any zoom.
   One terrain-following mesh, one shader, two small data textures. */
const TERR={
 N:192,met:{you:true},mesh:null,mat:null,texA:null,texB:null,dA:null,dB:null,cur:null,tgt:null,t:0,ct:0,snap:true,
 FADE_FULL:.55,FADE_ZERO:.35,        // fraction of the zoom range (RC.h 20..260): fully on above FADE_FULL, gone below FADE_ZERO
 BASE_R:55,CAMP_R:62,UNIT_R:22,UNIT_W:.35,CONTACT:45,SCALE:1.5,EDGE:.14,MAXB:12,
 ks:null,
 /* overlay strength 0..1 from camera height */
 strength(){const f=(RC.h-20)/240,k=clamp((f-this.FADE_ZERO)/(this.FADE_FULL-this.FADE_ZERO),0,1);return k*k*(3-2*k)},
 /* contact: any of your people near a faction's people or camp reveals that faction */
 contact(){for(const u of COL){if(u.dead)continue;
   for(const f of FL){if(this.met[f])continue;const h=FAC[f].home;if(h&&Math.hypot(u.x-h.x,u.z-h.z)<this.CONTACT+25)this.reveal(f)}
   for(const e of hQuery(u.x,u.z,this.CONTACT)){if(e.dead||e.zed||e.fac==='you'||this.met[e.fac]||!FAC[e.fac])continue;if(Math.hypot(e.x-u.x,e.z-u.z)<this.CONTACT)this.reveal(e.fac)}}},
 reveal(f){this.met[f]=true;this.t=0;log(`You've made contact with the ${FAC[f].name}. Their territory now shows on the map.`,FAC[f].css)},
 init(){const N=this.N,HW=HALF,SEG=160;this.ks=Object.keys(FAC);
  this.dA=new Uint8Array(N*N*4);this.dB=new Uint8Array(N*N*4);
  const mk=d=>{const t=new THREE.DataTexture(d,N,N,THREE.RGBAFormat,THREE.UnsignedByteType);t.minFilter=t.magFilter=THREE.LinearFilter;t.generateMipmaps=false;t.flipY=false;t.wrapS=t.wrapT=THREE.ClampToEdgeWrapping;t.needsUpdate=true;return t};
  this.texA=mk(this.dA);this.texB=mk(this.dB);
  this.cur={};this.tgt={};for(const f of this.ks){this.cur[f]=new Float32Array(N*N);this.tgt[f]=new Float32Array(N*N)}
  const g=new THREE.PlaneBufferGeometry(HW*2,HW*2,SEG,SEG);g.rotateX(-Math.PI/2);
  const p=g.attributes.position,uv=g.attributes.uv;
  for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i);p.setY(i,groundY(x,z)+.9);uv.setXY(i,(x+HW)/(HW*2),(z+HW)/(HW*2))}
  g.computeBoundingSphere();
  const C=this.ks.map(f=>new THREE.Color(FAC[f].col));
  const B=[];for(let i=0;i<this.MAXB;i++)B.push(new THREE.Vector4(0,0,0,0));
  this.mat=new THREE.ShaderMaterial({transparent:true,depthWrite:false,fog:false,extensions:{derivatives:true},
   polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2,
   uniforms:{tA:{value:this.texA},tB:{value:this.texB},uVis:{value:[1,0,0,0,0]},uCol:{value:C},uA:{value:0},uTime:{value:0},uEdge:{value:this.EDGE/this.SCALE},uB:{value:B},uNB:{value:0}},
   vertexShader:`varying vec2 vUv;varying vec2 vW;void main(){vUv=uv;vW=position.xz;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
   fragmentShader:`
    uniform sampler2D tA,tB;uniform float uVis[5];uniform vec3 uCol[5];uniform float uA,uTime,uEdge;uniform vec4 uB[${this.MAXB}];uniform int uNB;
    varying vec2 vUv;varying vec2 vW;
    vec3 colOf(int i){vec3 c=uCol[0];if(i==1)c=uCol[1];if(i==2)c=uCol[2];if(i==3)c=uCol[3];if(i==4)c=uCol[4];return c;}
    void over(inout vec3 col,inout float a,vec3 c2,float a2){float oa=a2+a*(1.-a2);col=(c2*a2+col*a*(1.-a2))/max(oa,1e-4);a=oa;}
    void main(){
     vec4 A=texture2D(tA,vUv);float Bv=texture2D(tB,vUv).r;
     float v[5];v[0]=A.x*uVis[0];v[1]=A.y*uVis[1];v[2]=A.z*uVis[2];v[3]=A.w*uVis[3];v[4]=Bv*uVis[4];
     int ti=0;float top=v[0];for(int i=1;i<5;i++){if(v[i]>top){top=v[i];ti=i;}}
     int si=0;float sec=-1.;for(int i=0;i<5;i++){if(i!=ti&&v[i]>sec){sec=v[i];si=i;}}
     vec3 col=vec3(0.);float a=0.;
     // territory: soft tint, a glow that hugs the border from the inside, and a crisp line
     float fw=max(fwidth(top),1e-5);float px=(top-uEdge)/fw;            // pixels inside the border
     float inside=smoothstep(-.8,.8,px);
     vec3 c=colOf(ti);
     float glow=exp(-max(px,0.)/26.);
     float stripe=.5+.5*sin((vW.x+vW.y)*.55-uTime*.7);
     float fill=inside*(.15+.27*glow+.025*stripe);
     float line=(1.-smoothstep(.9,2.1,abs(px-1.7)))*step(0.,px+1.);
     over(col,a,c,fill);
     over(col,a,mix(c,vec3(1.),.2),line);
     // contested front where two visible factions meet
     if(sec>uEdge){float mg=top-sec;float fm=max(fwidth(mg),1e-5);float pm=mg/fm;
      float front=1.-smoothstep(.9,2.4,pm);
      over(col,a,mix(colOf(ti),colOf(si),.5)*.6+.55,front*.9*inside);}
     // base outlines: dashed ring with a soft inner wash
     for(int i=0;i<${this.MAXB};i++){if(i>=uNB)break;vec4 b=uB[i];vec2 d2=vW-b.xy;float d=length(d2);float fd=max(fwidth(d),1e-4);
      vec3 bc=colOf(int(b.w+.5));
      float ring=1.-smoothstep(.9,2.2,abs(d-b.z)/fd-1.2);
      float ang=atan(d2.y,d2.x);float dash=smoothstep(.40,.46,abs(fract(ang*b.z*.11)-.5)*2.);
      float wash=(1.-smoothstep(b.z-fd,b.z,d))*smoothstep(b.z-10.,b.z,d)*.20;
      over(col,a,bc,wash);
      over(col,a,mix(bc,vec3(1.),.25),ring*(.35+.65*(1.-dash))*.9);}
     gl_FragColor=vec4(col,a*uA);
    }`});
  this.mesh=new THREE.Mesh(g,this.mat);this.mesh.renderOrder=5;this.mesh.frustumCulled=false;this.mesh.visible=false;scene.add(this.mesh)},
 /* add a soft circle of influence for one faction (smoothstep falloff) */
 stamp(G,x,z,R,w){const N=this.N,cs=HALF*2/N,i0=Math.max(0,Math.floor((x-R+HALF)/cs)),i1=Math.min(N-1,Math.floor((x+R+HALF)/cs)),j0=Math.max(0,Math.floor((z-R+HALF)/cs)),j1=Math.min(N-1,Math.floor((z+R+HALF)/cs));
  for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){const d=Math.hypot((i+.5)*cs-HALF-x,(j+.5)*cs-HALF-z);if(d<R){const t=1-d/R;G[j*N+i]+=w*t*t*(3-2*t)}}},
 rebuild(){const N=this.N,ks=this.ks;
  for(const f of ks)this.tgt[f].fill(0);
  for(const b of bases)this.stamp(this.tgt.you,b.x,b.z,this.BASE_R+(b.lvl||1)*5,1);
  for(const f of FL){const h=FAC[f].home;if(h)this.stamp(this.tgt[f],h.x,h.z,this.CAMP_R,1)}
  for(const e of ents){if(e.dead||e.zed||!this.tgt[e.fac])continue;this.stamp(this.tgt[e.fac],e.x,e.z,this.UNIT_R,this.UNIT_W)}
  // ease toward the target so front lines glide as people move
  const k=this.snap?1:.3;this.snap=false;const sc=255/this.SCALE;
  for(let f=0;f<ks.length;f++){const c=this.cur[ks[f]],g=this.tgt[ks[f]],d=f<4?this.dA:this.dB,o=f<4?f:0;
   for(let q=0;q<N*N;q++){const v=c[q]+(g[q]-c[q])*k;c[q]=v;d[q*4+o]=Math.min(255,v*sc)}}
  this.texA.needsUpdate=true;this.texB.needsUpdate=true;
  const U=this.mat.uniforms,vis=U.uVis.value;for(let f=0;f<ks.length;f++)vis[f]=this.met[ks[f]]?1:0;
  let n=0;const B=U.uB.value;
  for(const b of bases){if(n>=this.MAXB)break;B[n++].set(b.x,b.z,brad(b)+3,0)}
  for(let f=1;f<ks.length&&n<this.MAXB;f++){const h=FAC[ks[f]].home;if(h&&this.met[ks[f]])B[n++].set(h.x,h.z,16,f)}
  U.uNB.value=n},
 update(dt){if(!this.mesh)this.init();
  this.ct-=dt;if(this.ct<=0){this.ct=1;this.contact()}
  const a=S.mode==='rts'?this.strength()*(typeof LOG!=='undefined'&&LOG.tab==='log'?.45:1):0;this.mesh.visible=a>.01;if(!this.mesh.visible){this.snap=true;return}
  this.t-=dt;if(this.t<=0){this.t=.2;this.rebuild()}
  this.mat.uniforms.uA.value=a;this.mat.uniforms.uTime.value=performance.now()/1000}
};
