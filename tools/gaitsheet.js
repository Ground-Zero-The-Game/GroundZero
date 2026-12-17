// Gait contact sheet: node tools/gaitsheet.js out.png [speed m/s] [frames=8] [every=2]. One person walks across the street in the real game loop; side-on frames are cropped round the person and tiled.
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:600,height:600}});const errs=[];p.on('pageerror',e=>errs.push(e.message));
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
const sp=+(process.argv[3]||1.4),N=+(process.argv[4]||8),ev=+(process.argv[5]||2);
const url=await p.evaluate(([sp,N,ev])=>{const H=__H,P=H.P;H.SET.shadows=false;H.SET.post=false;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;H.S.pausedU=true;P.lv=0;
 const e=P;
 const tiles=[],cv=document.createElement('canvas');cv.width=300*N;cv.height=420;const g=cv.getContext('2d');
 for(let f=0;f<40+N*ev;f++){e.x+=sp/30;e.ry=e.face=Math.PI/2;H.frame(1/30);
  if(f>=40&&(f-40)%ev===0){const c=H.cam;c.aspect=300/420;c.fov=34;c.updateProjectionMatrix();c.position.set(e.x,e.y+1,e.z+4.6);c.lookAt(e.x,e.y+.9,e.z);c.updateMatrixWorld(true);H.ren.render(H.scene,c);const i=(f-40)/ev;g.drawImage(H.ren.domElement,(H.ren.domElement.width-H.ren.domElement.height*300/420)/2,0,H.ren.domElement.height*300/420,H.ren.domElement.height,i*300,0,300,420)}}
 return cv.toDataURL()},[sp,N,ev]);
require('fs').writeFileSync(process.argv[2]||'gait.png',Buffer.from(url.split(',')[1],'base64'));console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
