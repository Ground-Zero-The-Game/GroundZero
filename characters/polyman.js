'use strict';
/* ================= POLY: Polyart people (glTF, skinned and animated) =================
   Step 1 of replacing the voxel figurines: a few living, non-zombie people are drawn from the Polyart male model with its idle, walk and run clips.
   Everyone else still uses HUM. POLY.max says how many (the first N people drawn each frame). Each person gets a clone of the skinned model and an AnimationMixer.
   Clips come from separate files that share one skeleton, so they play on the clone by bone name. */
const POLY=(()=>{
 const DIR='assets/polyart/',FILES={mesh:'male-basic-walk-30-frames-loop',idle:'idle-1-male-free-animation-200-frames-lo',walk:'male-basic-walk-30-frames-loop',run:'male-running-20-frames-loop'};
 const P={max:1,ready:false,err:null,taken:0,dt:0};let base=null,clips={};
 function load(name){return new Promise((ok,no)=>new THREE.GLTFLoader().load(DIR+name+'/scene.gltf',ok,undefined,no))}
 Promise.all(Object.keys(FILES).map(k=>load(FILES[k]).then(g=>[k,g]))).then(rs=>{const G={};for(const[k,g]of rs)G[k]=g;
  base=G.mesh.scene;for(const k of['idle','walk','run']){const a=G[k].animations[0];a.name=k;clips[k]=a}
  // scale to a 1.78 m person standing on y=0, measured from the bones in world space (the glTF nodes carry their own centimetre-to-metre scale)
  base.updateMatrixWorld(true);let lo=1e9,hi=-1e9;const v=new THREE.Vector3();base.traverse(o=>{if(o.isBone){o.getWorldPosition(v);lo=Math.min(lo,v.y);hi=Math.max(hi,v.y)}});
  P.scale=1.78/Math.max(.01,(hi-lo)*1.07);P.lift=-lo*P.scale;
  base.traverse(o=>{if(o.isMesh){o.frustumCulled=false;o.castShadow=true;o.receiveShadow=true;const m=o.material;if(m){m.metalness=0;m.roughness=.9}}});P.ready=true}).catch(e=>{P.err=String(e);console.warn('POLY load failed',e)});
 const pool=[];
 function make(){const root=new THREE.Group(),m=THREE.SkeletonUtils.clone(base);m.scale.multiplyScalar(P.scale);m.position.y+=P.lift;root.add(m);root.visible=false;scene.add(root);
  const mx=new THREE.AnimationMixer(m),act={};for(const k in clips){const a=mx.clipAction(clips[k]);a.play();a.setEffectiveWeight(k==='idle'?1:0);act[k]=a}
  return {root,mx,act,used:false}}
 P.begin=dt=>{P.taken=0;P.dt=dt;for(const r of pool)r.used=false};
 // returns true when this person was drawn here (the caller then skips HUM)
 P.put=(e,x,y,z,ry)=>{if(!P.ready||e.zed||P.taken>=P.max)return false;
  let r=e.pm;if(!r){r=e.pm=make();pool.push(r)}else if(!pool.includes(r))pool.push(r);P.taken++;r.used=true;r.root.visible=true;
  const g=e.gait||0,run=Math.min(1,Math.max(0,g-1)),mv=g>.12?1:0,vs=e.vs||0;
  r.act.idle.setEffectiveWeight(1-mv);r.act.walk.setEffectiveWeight(mv*(1-run));r.act.run.setEffectiveWeight(mv*run);
  r.act.walk.setEffectiveTimeScale(Math.min(1.8,Math.max(.5,vs/1.4)));r.act.run.setEffectiveTimeScale(Math.min(1.8,Math.max(.6,vs/4.2)));
  r.mx.update(P.dt);r.root.position.set(x,y,z);r.root.rotation.y=ry;return true};
 P.end=()=>{for(const r of pool)if(!r.used)r.root.visible=false};
 return P})();
