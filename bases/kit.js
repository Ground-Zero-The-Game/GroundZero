'use strict';
/* ================= prop kit: batches of boxes and cylinders in two instanced meshes =================
 KIT(maxBoxes,maxCyls) gives one batch. Draw into it between begin() and end():
 frame(x,z,yaw,y) sets the local frame (local x runs along, local +z points out),
 ground(true) lifts every part onto the terrain under it, box()/cyl()/bags() add parts. */
const BAGC=[0xb09a70,0xa08a62,0xbca67a,0x988258];
const bhash=(a,k)=>{const s=Math.sin(a*12.9898+k*78.233)*43758.5453;return s-Math.floor(s)};
function KIT(MAXB,MAXC){const IB=instanced(BOX,MAXB,true),IC=instanced(CYL,MAXC,true);
 const D=new THREE.Object3D(),MF=new THREE.Matrix4(),MP=new THREE.Matrix4();let nb=0,nc=0,GR=false;
 const lift=()=>{if(GR)MP.elements[13]+=groundY(MP.elements[12],MP.elements[14])};
 const K={IB,IC,
  begin(){nb=nc=0;GR=false},
  end(){IB.count=nb;IC.count=nc;for(const I of[IB,IC]){I.instanceMatrix.needsUpdate=true;if(I.instanceColor)I.instanceColor.needsUpdate=true}},
  get n(){return nb+nc},
  ground(v){GR=v},
  frame(x,z,a,y=0){MF.makeRotationY(a);MF.setPosition(x,y,z)},
  // box with its bottom at y (rotated boxes: y is centre minus h/2)
  box(x,y,z,w,h,d,c,rx=0,ry=0,rz=0){if(nb>=MAXB||h<=0)return;D.position.set(x,y+h/2,z);D.rotation.set(rx,ry,rz);D.scale.set(w,h,d);D.updateMatrix();
   MP.multiplyMatrices(MF,D.matrix);lift();IB.setMatrixAt(nb,MP);IB.setColorAt(nb,ccol(c));nb++},
  // cylinder centred at (x,y,z); rz=PI/2 lays it along x, rx=PI/2 along z
  cyl(x,y,z,r,h,c,rx=0,rz=0){if(nc>=MAXC)return;D.position.set(x,y,z);D.rotation.set(rx,0,rz);D.scale.set(r*2,h,r*2);D.updateMatrix();
   MP.multiplyMatrices(MF,D.matrix);lift();IC.setMatrixAt(nc,MP);IC.setColorAt(nc,ccol(c));nc++},
  // a sandbag wall along local x, centred on (cx,cz): rows of bags in running bond
  bags(cx,cz,L,rows,y0=0,seed=0){const n=Math.max(1,Math.round(L/.56)),w=L/n;
   for(let r=0;r<rows;r++){const off=r%2?w/2:0,m=n-(r%2?1:0);for(let i=0;i<m;i++){const k=seed+r*31+i;
    K.box(cx-L/2+off+w*(i+.5),y0+r*.15,cz+(bhash(k,1)-.5)*.04,w-.03,.15,.34,BAGC[Math.floor(bhash(k,2)*4)],0,(bhash(k,3)-.5)*.08,0)}}}};
 return K}
