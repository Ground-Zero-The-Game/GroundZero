// Polyart people check: node tools/polytest.js out.png [count]. Third-person view of the player and a few NPCs drawn from the Polyart model, standing and walking.
const {chromium}=require('playwright'),path=require('path');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:650}});const errs=[];p.on('pageerror',e=>errs.push(e.stack||e.message));p.on('console',m=>{if(/error|POLY/i.test(m.text())&&!/Failed to load resource/.test(m.text()))console.log('C:',m.text().slice(0,1800))});
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});
await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
const n=+(process.argv[3]||1),nearScale=+(process.argv[4]||1),zf=process.argv[5]==='z';
const r=await p.evaluate(([n,nearScale,zf])=>{const H=__H,P=H.P;H.POLY.nearScale=nearScale;H.SET.shadows=true;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;H.S.pausedU=true;P.lv=0;H.aim(0,.12);P.ry=P.face=0;
 const es=[P],side=Math.ceil(Math.sqrt(n));for(let i=1;i<n;i++){const e=H.spawn(i%2===0&&zf,i%2===0&&zf?null:['wardens','reavers','drifters','scrappers','you'][i%5],P.x+((i%side)-side/2)*1.6,P.z-1.5-Math.floor(i/side)*1.6);e.lv=0;e.y=P.y;e.ry=e.face=0;es.push(e)}
 const mv=(k)=>{for(let i=0;i<es.length;i++){const e=es[i],sp=i%3===0?0:i%3===1?.05:.11;e.z-=sp}};
 if(zf==='poses'){}
 for(let f=0;f<20;f++){mv();H.frame(1/30)}
 const t0=performance.now();for(let f=0;f<10;f++){mv();H.frame(1/30)}const ms=(performance.now()-t0)/10;
 H.SET.post=false;const c=H.cam;c.position.set(P.x+3.2,P.y+(n>1?4:1.3),P.z+(n>1?5:-1.2));c.lookAt(P.x,P.y+.95,P.z-(n>1?3:0));c.updateMatrixWorld(true);H.ren.render(H.scene,c);
 console.log('POLY '+JSON.stringify(es.slice(0,6).map(e=>[e.fac,e.lk&&[e.lk.arch,e.lk.shirt.getHexString(),e.lk.pants.getHexString()]])+'')+JSON.stringify(Array.from(H.POLY.sets().H.CA[0].array.slice(0,16)).map(v=>+v.toFixed(3))));
 return {ready:H.POLY.ready,err:H.POLY.err,near:H.POLY.near,zeds:es.filter(e=>e.zed).length,far:H.POLY.far,tris:H.POLY.tris,frameMs:Math.round(ms),calls:H.ren.info.render.calls,triangles:H.ren.info.render.triangles}},[n,nearScale,zf]);
console.log(JSON.stringify(r));await p.screenshot({path:process.argv[2]||'polytest.png',timeout:150000});console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
