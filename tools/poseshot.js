// Pose check for the Polyart people: node tools/poseshot.js out.png. Seven people side by side: stand, walk, crouch, aim, shoot, then two corpses at different moments of the death clip.
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1500,height:560}});const errs=[];p.on('pageerror',e=>errs.push(e.stack||e.message));p.on('console',m=>{if(/error|POLY/i.test(m.text())&&!/Failed to load resource/.test(m.text()))console.log('C:',m.text().slice(0,600))});
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
const r=await p.evaluate(()=>{const H=__H,P=H.P;H.SET.shadows=true;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;H.S.pausedU=true;P.lv=0;H.aim(0,.12);
 const es=[P];for(let i=1;i<5;i++){const e=H.spawn(false,'wardens',P.x+i*1.3,P.z);e.lv=0;e.y=P.y;es.push(e)}
 for(const e of es){e.ry=e.face=0}
 es[2].crouch=1;es[3].aimW=1;es[4].aimW=1;
 const cs=[];for(let i=0;i<2;i++){const c={id:50+i,zed:false,fac:'wardens',x:P.x+6.5+i*1.5,y:P.y,z:P.z,ry:0,lv:0,t:i?.5:3,down:false,ph:0,hit:0};H.CORPSES.push(c);cs.push(c)}
 for(let f=0;f<6;f++)H.frame(1/30);
 es[4].cd=1;H.frame(1/30);es[4].cd=1;for(let f=0;f<4;f++)H.frame(1/30);// shot in progress
 for(const c of cs)c.t=i=>0;cs[0].t=3;cs[1].t=.5;
 const mv=()=>{es[1].z-=.05};for(let f=0;f<8;f++){mv();H.frame(1/30)}cs[0].t=3;cs[1].t=.5;
 H.SET.post=false;const c=H.cam;c.position.set(P.x+4.6,P.y+2.2,P.z+9);c.lookAt(P.x+4.6,P.y+.7,P.z);c.updateMatrixWorld(true);for(const e of es){if(e===es[3]||e===es[4])e.aimW=1}es[2].crouch=1;es[4].shotT=.2;H.POLY.begin(0);for(const e of es)H.POLY.put(e,e.x,e.y,e.z,0);for(const c of cs)H.POLY.corpse(c,c.x,c.y,c.z,0);H.POLY.end();H.ren.render(H.scene,c);window.__png=H.ren.domElement.toDataURL();
 return {aim:es.map(e=>[e.aimW,e.shotT,e.fac]),cn:H.CORPSES.length,cor:H.CORPSES.map(c=>[c.x-P.x,c.t,c.zed]),extra:H.POLY.extra,err:H.POLY.extraErr||H.POLY.err}});
console.log(JSON.stringify(r));require('fs').writeFileSync(process.argv[2]||'poses.png',Buffer.from((await p.evaluate(()=>window.__png)).split(',')[1],'base64'));console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
