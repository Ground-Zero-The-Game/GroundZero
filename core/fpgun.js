// First-person rifle viewmodel (Core thread). Quaternius animated FPS rifle, parented to the camera.
// Hip: gun low right, hip crosshair. Hold RMB to aim down sights: gun centres, FOV narrows, crosshair hides, recoil and spread shrink.
const FPG={g:null,mix:null,fire:null,ads:0,kick:0,flash:0,bob:0,fov:65,ready:false,
 // tune these: model scale, hip and ADS positions (camera space; -z is forward)
 scale:.09,hip:{x:.2,y:-.22,z:-.45},adsPos:{x:0,y:-.075,z:-.36},rotY:Math.PI,adsFov:42};
const GUNCOL={Black:0x1f2124,Metal:0x4a4e52,Barrels:0x2f3236,LightWood:0x7d5f3e,DarkWood:0x45301f,BulletYellow:0xa88236,BulletOrange:0xa65e28};
(function(){
 scene.add(cam);FPG.root=new THREE.Group();FPG.root.visible=false;cam.add(FPG.root);
 new THREE.GLTFLoader().load('assets/quaternius/animated-guns/FPS%20Pack/FBX/Rifle.glb',gl=>{
  const m=gl.scene;m.scale.setScalar(FPG.scale);m.rotation.y=FPG.rotY;
  m.traverse(o=>{if(o.isMesh){o.frustumCulled=false;o.renderOrder=999;(Array.isArray(o.material)?o.material:[o.material]).forEach(mt=>{const c=GUNCOL[mt.name];if(c!==undefined)mt.color.set(c);mt.metalness=.3;mt.roughness=.75})}});
  FPG.g=m;FPG.root.add(m);FPG.mix=new THREE.AnimationMixer(m);
  const a=gl.animations.find(a=>/FireWBullet/.test(a.name));if(a){FPG.fire=FPG.mix.clipAction(a);FPG.fire.setLoop(THREE.LoopOnce);FPG.fire.clampWhenFinished=false;FPG.fire.play();FPG.fire.paused=true;FPG.mix.update(0)}
  // muzzle flash: small additive star at the barrel tip
  const fl=new THREE.Mesh(new THREE.PlaneGeometry(.18,.18),new THREE.MeshBasicMaterial({color:0xffd890,transparent:true,opacity:.95,blending:THREE.AdditiveBlending,depthWrite:false}));
  fl.position.set(0,.02,-1.05);fl.visible=false;FPG.root.add(fl);FPG.fl=fl;FPG.ready=true},undefined,e=>console.warn('fpgun load failed',e));
})();
function fpgunFire(){FPG.kick=1;FPG.flash=.06;if(FPG.fire){FPG.fire.reset().play()}}
function fpgunUpdate(dt){
 if(typeof WEAP!=='undefined')WEAP.fpUpdate(dt);
 const on=S.mode==='tps'&&S.fp&&!S.menu&&FPG.ready;FPG.root.visible=on;
 const want=on&&rmb&&!anyUI()?1:0;FPG.ads+=(want-FPG.ads)*Math.min(1,dt*12);
 const f=FPG.fov+(FPG.adsFov-FPG.fov)*FPG.ads;if(Math.abs(cam.fov-f)>.05){cam.fov=f;cam.updateProjectionMatrix()}
 if(!on)return;
 FPG.mix.update(dt);FPG.kick=Math.max(0,FPG.kick-dt*9);FPG.flash=Math.max(0,FPG.flash-dt);FPG.fl.visible=FPG.flash>0;FPG.fl.rotation.z=Math.random()*6;
 FPG.bob+=dt*(P.mv?(keys.ShiftLeft||keys.ShiftRight?11:8):1.6);const amp=(P.mv?.012:.003)*(1-FPG.ads*.85);
 const h=FPG.hip,a=FPG.adsPos,k=FPG.ads;
 FPG.root.position.set(h.x+(a.x-h.x)*k+Math.cos(FPG.bob*.5)*amp,h.y+(a.y-h.y)*k+Math.abs(Math.sin(FPG.bob*.5))*amp,h.z+(a.z-h.z)*k+FPG.kick*.05*(1-k*.5));
 FPG.root.rotation.set(FPG.kick*.04*(1-k*.5),0,0)}
