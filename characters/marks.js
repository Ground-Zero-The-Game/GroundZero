'use strict';
// Selection rings in team colours and health bars over people. Drawn by drawMarks(), called once per frame from drawEnts (people.js).
// Bars are instanced billboards: one draw call for the dark back, one for the coloured fill, however many people.
const MARKS=(()=>{
 const CAP=500,Q=new THREE.Quaternion(),S3=new THREE.Vector3(),P3=new THREE.Vector3(),M=new THREE.Matrix4(),C=new THREE.Color();
 const mk=(col,order)=>{const m=new THREE.InstancedMesh(new THREE.PlaneGeometry(1,1),new THREE.MeshBasicMaterial({color:col,depthTest:false,transparent:true,fog:false,side:THREE.DoubleSide}),CAP);
  m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);m.frustumCulled=false;m.renderOrder=order;m.setColorAt(0,C.set(1,1,1));m.count=0;// colour buffer is sized from count, so make it before zeroing
  scene.add(m);return m};
 const back=mk(0x101010,50),fill=mk(0xffffff,51);
 const teamCol=e=>e.zed?0x9aa98a:(FAC[e.fac]?FAC[e.fac].col:0xcccccc);
 // hp colour: green > amber > red
 const hpCol=f=>C.setHSL(clamp(f,0,1)*.33,.75,.5);
 return {
  teamCol,
  // ring colour for a person: bright team colour when selected, dim when shown only for context in RTS
  ring(e,out){out.setHex(teamCol(e));if(!e.sel)out.multiplyScalar(.45);return out},
  begin(){back.count=0;fill.count=0},
  // show a bar when hurt or selected, and for anyone close enough to read
  bar(e,y){const f=e.hp/e.max;if(!(e.sel||f<.999))return;if(back.count>=CAP)return;
   const d=Math.hypot(e.x-cam.position.x,e.z-cam.position.z),k=Math.max(1,d/16),w=1.0*k,h=.11*k,i=back.count++;
   // copy the camera orientation so bars always face the viewer
   Q.copy(cam.quaternion);P3.set(e.x,y+(e.zed?2.0:2.15)+.1*k,e.z);S3.set(w,h,1);M.compose(P3,Q,S3);back.setMatrixAt(i,M);
   const fw=Math.max(.001,w*f-.02*k);S3.set(fw,h*.65,1);
   const rx=new THREE.Vector3(1,0,0).applyQuaternion(Q);P3.set(e.x,y+(e.zed?2.0:2.15)+.1*k,e.z).addScaledVector(rx,-(w-fw)/2);
   M.compose(P3,Q,S3);fill.setMatrixAt(i,M);fill.setColorAt(i,hpCol(f));fill.count=back.count},
  end(){back.instanceMatrix.needsUpdate=true;fill.instanceMatrix.needsUpdate=true;if(fill.instanceColor)fill.instanceColor.needsUpdate=true}};
})();
