// Polyart people check: node tools/polytest.js out.png [count]. Third-person view of the player and a few NPCs drawn from the Polyart model, standing and walking.
const {chromium}=require('playwright'),path=require('path');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:650}});const errs=[];p.on('pageerror',e=>errs.push(e.stack||e.message));p.on('console',m=>{if(/error|POLY/i.test(m.text())&&!/Failed to load resource/.test(m.text()))console.log('C:',m.text().slice(0,300))});
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});
await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
const n=+(process.argv[3]||1);
const r=await p.evaluate(n=>{const H=__H,P=H.P;H.POLY.max=n;H.SET.shadows=true;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;H.S.pausedU=true;P.lv=0;H.aim(0,.12);P.ry=P.face=0;
 const es=[P];for(let i=1;i<n;i++){const e=H.spawn(false,'wardens',P.x+(i%2?1:-1)*(1+i*.3),P.z-1.6*i);e.lv=0;e.y=P.y;es.push(e)}
 for(let f=0;f<20;f++)H.frame(1/30);
 // walk the player forward, others stand
 for(let f=0;f<24;f++){P.z-=.1;H.frame(1/30)}// 3 m/s: gaitTick turns the movement into a gait
 // fixed camera in front of the group so the person is easy to see
 H.SET.post=false;const c=H.cam;c.position.set(P.x+3.2,P.y+1.3,P.z-1.2);c.lookAt(P.x,P.y+.95,P.z);c.updateMatrixWorld(true);H.ren.render(H.scene,c);
 const pm=P.pm;let info=[];pm.root.traverse(o=>{if(o.isMesh)info.push({n:o.name,sk:o.isSkinnedMesh,vis:o.visible,mat:o.material.type,tr:o.material.transparent,op:o.material.opacity,side:o.material.side,map:!!o.material.map,col:o.material.color.getHexString(),bs:o.geometry.boundingSphere&&o.geometry.boundingSphere.radius})});
 console.log("POLY "+JSON.stringify({rp:pm.root.position,pp:[P.x,P.y,P.z],info,sc:pm.root.children[0].scale}));
 return {ready:H.POLY.ready,err:H.POLY.err,scale:H.POLY.scale,visible:es.filter(e=>e.pm&&e.pm.root.visible).length}},n);
console.log(JSON.stringify(r));await p.screenshot({path:process.argv[2]||'polytest.png',timeout:150000});console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
