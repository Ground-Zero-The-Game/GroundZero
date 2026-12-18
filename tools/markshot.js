// Selection rings + health bars: node tools/markshot.js out.png  (factions in a row, some hurt, some selected)
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:600}});const errs=[];p.on('pageerror',e=>errs.push(e.message));
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
await p.waitForFunction(()=>__H.POLY.ready||__H.POLY.err,null,{timeout:60000});
await p.evaluate(()=>{const H=__H,P=H.P;H.SET.post=false;for(const z of H.ents)if(z!==P)z.dead=true;H.S.fp=false;H.S.pausedU=true;P.lv=0;
 const f=['wardens','reavers','drifters','scrappers','you'],es=[];f.forEach((n,i)=>{const e=H.spawn(false,n,P.x+(i-2)*1.8,P.z-3);e.lv=0;e.y=P.y;e.ry=e.face=0;e.hp=e.max*[.9,.5,.25,1,.7][i];e.sel=i%2===0;es.push(e)});
 const z=H.spawn(true,null,P.x+4,P.z-3);z.hp=z.max*.4;z.lv=0;z.y=P.y;
 for(let i=0;i<8;i++)H.frame(1/30);const c=H.cam;c.position.set(P.x,P.y+3.2,P.z+4);c.lookAt(P.x,P.y+.9,P.z-3);c.updateMatrixWorld(true);H.ren.render(H.scene,c);window.__d=1});console.log(JSON.stringify(await p.evaluate(()=>window.__d)));
await p.screenshot({path:process.argv[2]||'marks.png',timeout:150000});console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
