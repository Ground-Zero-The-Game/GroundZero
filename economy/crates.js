'use strict';
// crates
const crates=[];const IC=instanced(BOX,400,true);let crDirty=true;
function addCrate(x,z,inv){if(x===undefined){const p=freePt(R(-HALF+10,HALF-10),R(-HALF+10,HALF-10),3);x=p.x;z=p.z;inv=Z();inv.food=Math.floor(R(0,3));inv.water=Math.floor(R(0,3));inv.scrap=Math.floor(R(1,5));if(Math.random()<.3)inv.ammo=Math.floor(R(8,20));if(Math.random()<.1)inv.meds=1}
 if(crates.length<399){crates.push({x,z,inv});crDirty=true}}
function drawCrates(){if(!crDirty)return;crDirty=false;crates.forEach((c,i)=>{D3.position.set(c.x,.4,c.z);D3.rotation.set(0,0,0);D3.scale.set(1.1,.8,1.1);D3.updateMatrix();IC.setMatrixAt(i,D3.matrix);IC.setColorAt(i,ccol(c.inv.drop?0x4a5a3a:0x7a5a32))});IC.count=crates.length;IC.instanceMatrix.needsUpdate=true;if(IC.instanceColor)IC.instanceColor.needsUpdate=true}
for(let i=0;i<60;i++)addCrate();
[[6,4],[-7,6],[3,-9]].forEach(([x,z])=>{const v=Z();v.food=3;v.water=3;v.scrap=4;addCrate(x,z,v)});

