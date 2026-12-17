'use strict';
/* ================= RTS territory overlay (backlog A6) =================
   Zoomed out in RTS view, each faction's ground is tinted in its colour, with a bright edge
   along the front line and an outline around every base. Fades out as you zoom in so the map
   reads in detail. A faction only shows once your people have made contact with it (fog of war).
   Placeholder look only: flat colours on one terrain-following mesh with a canvas texture. */
const TERR={
 N:160,TEX:512,met:{you:true},mesh:null,tex:null,ctx:null,gc:null,gctx:null,img:null,grid:null,t:0,ct:0,
 FADE_FULL:.55,FADE_ZERO:.35,        // fraction of the zoom range (RC.h 20..260): fully on above FADE_FULL, gone below FADE_ZERO
 BASE_R:55,CAMP_R:65,UNIT_R:16,CONTACT:45,
 /* overlay strength 0..1 from camera height */
 strength(){const f=(RC.h-20)/240,k=clamp((f-this.FADE_ZERO)/(this.FADE_FULL-this.FADE_ZERO),0,1);return k*k*(3-2*k)},
 /* contact: any of your people near a faction's people or camp reveals that faction */
 contact(){for(const u of COL){if(u.dead)continue;
   for(const f of FL){if(this.met[f])continue;const h=FAC[f].home;if(h&&Math.hypot(u.x-h.x,u.z-h.z)<this.CONTACT+25){this.reveal(f);continue}}
   for(const e of hQuery(u.x,u.z,this.CONTACT)){if(e.dead||e.zed||e.fac==='you'||this.met[e.fac]||!FAC[e.fac])continue;if(Math.hypot(e.x-u.x,e.z-u.z)<this.CONTACT)this.reveal(e.fac)}}},
 reveal(f){this.met[f]=true;this.t=0;log(`You've made contact with the ${FAC[f].name}. Their territory now shows on the map.`,FAC[f].css)},
 init(){const N=this.N,HW=HALF,SEG=96;
  this.gc=document.createElement('canvas');this.gc.width=this.gc.height=N;this.gctx=this.gc.getContext('2d');this.img=this.gctx.createImageData(N,N);
  const c=document.createElement('canvas');c.width=c.height=this.TEX;this.ctx=c.getContext('2d');
  this.tex=new THREE.CanvasTexture(c);this.tex.minFilter=this.tex.magFilter=THREE.LinearFilter;this.tex.generateMipmaps=false;
  const g=new THREE.PlaneBufferGeometry(HW*2,HW*2,SEG,SEG);g.rotateX(-Math.PI/2);
  const p=g.attributes.position,uv=g.attributes.uv;
  for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i);p.setY(i,groundY(x,z)+.7);uv.setXY(i,(x+HW)/(HW*2),1-(z+HW)/(HW*2))}
  g.computeBoundingSphere();
  const m=new THREE.MeshBasicMaterial({map:this.tex,transparent:true,depthWrite:false,fog:false,toneMapped:false,opacity:1});
  this.mesh=new THREE.Mesh(g,m);this.mesh.renderOrder=5;this.mesh.frustumCulled=false;this.mesh.visible=false;scene.add(this.mesh);
  this.grid={};for(const f of Object.keys(FAC))this.grid[f]=new Float32Array(N*N)},
 /* add a soft circle of influence for one faction */
 stamp(G,x,z,R,w){const N=this.N,cs=HALF*2/N,i0=Math.max(0,Math.floor((x-R+HALF)/cs)),i1=Math.min(N-1,Math.floor((x+R+HALF)/cs)),j0=Math.max(0,Math.floor((z-R+HALF)/cs)),j1=Math.min(N-1,Math.floor((z+R+HALF)/cs));
  for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){const d=Math.hypot((i+.5)*cs-HALF-x,(j+.5)*cs-HALF-z);if(d<R)G[j*N+i]+=w*(1-d/R)}},
 rebuild(){const N=this.N,cs=HALF*2/N;
  for(const f in this.grid)this.grid[f].fill(0);
  for(const b of bases)this.stamp(this.grid.you,b.x,b.z,this.BASE_R+(b.lvl||1)*5,1);
  for(const f of FL){const h=FAC[f].home;if(h)this.stamp(this.grid[f],h.x,h.z,this.CAMP_R,1)}
  for(const e of ents){if(e.dead||e.zed||!this.grid[e.fac])continue;this.stamp(this.grid[e.fac],e.x,e.z,this.UNIT_R,.6)}
  // owner per cell: strongest faction above the threshold; unmet factions still compete but are never drawn
  const own=new Int8Array(N*N).fill(-1),ks=Object.keys(FAC);
  for(let k=0;k<N*N;k++){let bi=-1,bv=.12;for(let f=0;f<ks.length;f++){const v=this.grid[ks[f]][k];if(v>bv){bv=v;bi=f}}own[k]=bi}
  const d=this.img.data;d.fill(0);
  for(let j=0;j<N;j++)for(let i=0;i<N;i++){const k=j*N+i,o=own[k];if(o<0||!this.met[ks[o]])continue;
   const edge=(i>0&&own[k-1]!==o)||(i<N-1&&own[k+1]!==o)||(j>0&&own[k-N]!==o)||(j<N-1&&own[k+N]!==o);
   const col=FAC[ks[o]].col;d[k*4]=col>>16&255;d[k*4+1]=col>>8&255;d[k*4+2]=col&255;d[k*4+3]=edge?235:70}
  this.gctx.putImageData(this.img,0,0);
  const x=this.ctx,T=this.TEX,px=T/(HALF*2);x.clearRect(0,0,T,T);x.imageSmoothingEnabled=true;x.drawImage(this.gc,0,0,T,T);
  // outline around every base of yours
  x.lineWidth=2.4;x.strokeStyle=FAC.you.css;x.fillStyle=FAC.you.css;
  for(const b of bases){x.globalAlpha=.9;x.beginPath();x.arc((b.x+HALF)*px,(b.z+HALF)*px,(brad(b)+3)*px,0,6.283);x.stroke()}
  x.globalAlpha=1;this.tex.needsUpdate=true},
 update(dt){if(!this.mesh)this.init();
  this.ct-=dt;if(this.ct<=0){this.ct=1;this.contact()}
  const a=S.mode==='rts'?this.strength():0;this.mesh.visible=a>.01;if(!this.mesh.visible)return;
  this.t-=dt;if(this.t<=0){this.t=.7;this.rebuild()}
  this.mesh.material.opacity=a}
};
