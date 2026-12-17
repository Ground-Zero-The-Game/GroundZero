// Pose check for the Polyart people: node tools/poseshot.js out.png. Five people in a row: stand, walk, crouch, aim, aim+shoot, plus a corpse mid-fall and one fully down.
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1300,height:520}});const errs=[];p.on('console',m=>{if(/retarget/.test(m.text()))console.log(m.text().slice(0,900))});p.on('pageerror',e=>errs.push(e.stack||e.message));
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
const r=await p.evaluate(()=>{const H=__H,P=H.P,POLY=H.POLY,S0=POLY.sets().H,A=S0.A;H.SET.post=false;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;P.lv=0;
 const ren=H.ren,W=ren.domElement.width,Hh=ren.domElement.height,c=H.cam;c.aspect=W/Hh;c.fov=40;c.updateProjectionMatrix();c.position.set(P.x+4.2,P.y+1.1,P.z-8+6);c.lookAt(P.x+4.2,P.y+.9,P.z-8);c.updateMatrixWorld(true);c.matrixWorldInverse.copy(c.matrixWorld).invert();
 const names=['idle','walk','crouchIdle','aim','shoot','die'];POLY.begin(0);
 names.forEach((n,i)=>{const e={id:100+i,zed:false,fac:'wardens',x:P.x+i*1.6,y:P.y,z:P.z-8,ry:0,lv:0,gait:0,ph:0,vs:0,cd:0,hit:0};POLY.put(e,e.x,e.y,e.z,e.ry);const o=i*4,a=A[n],ia=S0.IA.array,ib=S0.IB.array;ia[o]=ib[o]=a.start;ia[o+1]=ib[o+1]=a.count;ia[o+2]=ib[o+2]=n==='die'?.9:.5;ia[o+3]=0});
 POLY.end();ren.render(H.scene,c);window.__png=ren.domElement.toDataURL();return 'ok'});
console.log(JSON.stringify(r));require('fs').writeFileSync(process.argv[2]||'poses.png',Buffer.from((await p.evaluate(()=>window.__png)).split(',')[1],'base64'));console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
