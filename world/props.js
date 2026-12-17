'use strict';
/* ================= props: Quaternius street furniture and vehicles ================= */
// layout.js places props with PROPS.add(kind,x,y,z,ry,o) while it dresses the land; PROPS.finish() loads each model
// once and draws every copy with instancing. Each model is sized to the real world (catalog below: target height h or
// length L in metres), stood on y=0 and centred; vehicles are turned so their length runs along +z.
// Models only load over http; on a plain file:// page PROPS.ok is false and layout.js keeps its simple built shapes.
const PROPS=(()=>{
 const ok=location.protocol!=='file:'&&!!THREE.GLTFLoader;
 const MS='assets/quaternius/modular-streets/Street Pack by @Quaternius/FBX/',PT='assets/quaternius/public-transport/Public Transport/FBX/',
  HI='assets/quaternius/house-interior/Ultimate House Interior Pack - June 2020/FBX/',CP='assets/quaternius/cars/CarPack/OBJ/';
 // kind: file, size (h = height, L = length), ry turn, veh = a vehicle (can be burnt; body takes a paint colour)
 const CAT={
  lamp:{f:MS+'Streetlight_Single.glb',h:4.6},stop:{f:MS+'Sign_Stop.glb',h:2.5},noparking:{f:MS+'Sign_NoParking.glb',h:2.4},
  tlight:{f:MS+'TrafficLight.glb',h:5.4},cone:{f:PT+'TrafficCone.glb',h:.7},bin:{f:HI+'Trashcan_Green.glb',h:1.05},bike:{f:PT+'Bicycle.glb',L:1.75,veh:0},
  sedan:{f:CP+'SimpleCar.obj',L:4.5,veh:1,paint:'Material.001'},pickup:{f:CP+'Truck.obj',L:5.3,veh:1,paint:'Material.001'},
  taxi:{f:PT+'Taxi.glb',L:4.6,veh:1},ambulance:{f:PT+'Ambulance.glb',L:6.2,veh:1},bus:{f:PT+'Bus.glb',L:11,veh:1},schoolbus:{f:PT+'SchoolBus.glb',L:10.5,veh:1}};
 const LIST={};for(const k in CAT)LIST[k]=[];
 // a placement: [x,y,z,ry,colour or -1,burnt]
 function add(kind,x,y,z,ry,o={}){if(!ok||!CAT[kind])return false;LIST[kind].push([x,y,z,ry||0,o.paint??-1,!!o.burnt]);return true}
 // the footprint of a kind once sized (filled when it loads; rough guesses until then are only used for collision)
 const SIZE={sedan:[1.9,4.5],pickup:[2.1,5.3],taxi:[1.9,4.6],ambulance:[2.3,6.2],bus:[2.6,11],schoolbus:[2.5,10.5],bike:[.5,1.75]};

 // a small OBJ + MTL reader: one mesh per material, flat normals
 function obj(url,done,fail){fetch(url).then(r=>r.ok?r.text():Promise.reject(url)).then(t=>{const V=[],G={};let cur='';
   for(const ln of t.split('\n')){const p=ln.trim().split(/\s+/);if(p[0]==='v')V.push([+p[1],+p[2],+p[3]]);else if(p[0]==='usemtl')cur=p[1];
    else if(p[0]==='f'){const ix=p.slice(1).map(s=>parseInt(s)-1);const a=G[cur]||(G[cur]=[]);for(let i=1;i<ix.length-1;i++)for(const k of[ix[0],ix[i],ix[i+1]])a.push(...V[k])}}
   const grp=new THREE.Group();for(const m in G){const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(G[m],3));g.computeVertexNormals();
    const mesh=new THREE.Mesh(g,new THREE.MeshStandardMaterial({color:0x8a8a86,roughness:.8,flatShading:true}));mesh.name=m;grp.add(mesh)}done({scene:grp})}).catch(fail)}

 const GL=ok?new THREE.GLTFLoader():null,MESH=[];
 const CHAR=new THREE.MeshStandardMaterial({color:0x221e1b,roughness:1,flatShading:true}),CHAR2=new THREE.MeshStandardMaterial({color:0x3a2e26,roughness:1,flatShading:true});
 function build(kind,g){const c=CAT[kind],L=LIST[kind];g.scene.updateMatrixWorld(true);
  const box=new THREE.Box3().setFromObject(g.scene),sz=box.getSize(new THREE.Vector3()),ctr=box.getCenter(new THREE.Vector3());
  const turn=c.L&&sz.x>sz.z?Math.PI/2:0,s=c.h?c.h/sz.y:c.L/Math.max(sz.x,sz.z);
  const N=new THREE.Matrix4().makeRotationY(turn+(c.ry||0)).multiply(new THREE.Matrix4().makeScale(s,s,s)).multiply(new THREE.Matrix4().makeTranslation(-ctr.x,-box.min.y,-ctr.z));
  if(SIZE[kind]){const a=turn?sz.z:sz.x,b=turn?sz.x:sz.z;SIZE[kind]=[a*s,b*s]}
  const parts=[];g.scene.traverse(o=>{if(o.isMesh)parts.push(o)});
  for(const burnt of[false,true]){const P=L.filter(p=>p[5]===burnt);if(!P.length)continue;
   parts.forEach((o,pi)=>{const geo=o.geometry.clone().applyMatrix4(new THREE.Matrix4().multiplyMatrices(N,o.matrixWorld));
    const paint=c.veh&&!burnt&&c.paint&&o.name===c.paint;let mat=burnt?(pi%2?CHAR2:CHAR):o.material;
    if(!burnt&&c.paint&&!paint)mat=new THREE.MeshStandardMaterial({color:0x1c1c1e,roughness:.7,flatShading:true});
    if(paint)mat=new THREE.MeshStandardMaterial({color:0xffffff,roughness:.55,metalness:.1,flatShading:true});
    const m=new THREE.InstancedMesh(geo,mat,P.length),D=new THREE.Object3D(),C=new THREE.Color();
    P.forEach((p,i)=>{D.position.set(p[0],p[1],p[2]);D.rotation.set(burnt?(i%3-1)*.02:0,p[3],burnt?(i%2-.5)*.04:0);D.updateMatrix();m.setMatrixAt(i,D.matrix);if(paint)m.setColorAt(i,C.setHex(p[4]<0?0x8a8a86:p[4]).convertSRGBToLinear())});
    geo.computeBoundingSphere();m.castShadow=true;m.receiveShadow=true;m.frustumCulled=false;m.matrixAutoUpdate=false;scene.add(m);MESH.push(m)})}}
 function finish(){if(!ok)return;for(const k in CAT){if(!LIST[k].length)continue;const f=CAT[k].f,done=g=>build(k,g),fail=()=>console.warn('props: cannot load '+f);
   if(f.endsWith('.obj'))obj(f,done,fail);else GL.load(encodeURI(f),done,undefined,fail)}}
 return{ok,add,finish,SIZE,LIST,MESH}})();
