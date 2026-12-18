// Outfit screen check: node tools/dollshot.js out.png [preset] [rotation]
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1280,height:760}});const errs=[];p.on('pageerror',e=>errs.push(e.message));p.on('console',m=>{if(/DOLL/.test(m.text()))console.log(m.text().slice(0,300))});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(500);
await p.evaluate(()=>{window.__RAW=false});await p.evaluate(([pre,rot])=>{DOLL.open();if(pre)LOADOUT.apply(__H.P,pre);DOLL.setRot(+rot)},[process.argv[3]||'',process.argv[4]||.5]);
await p.waitForFunction(()=>DOLL.state().parts>=0&&DOLL.state().ready!==false&&document.querySelector('#doll.on'),null,{timeout:60000}).catch(()=>{});await p.waitForTimeout(1500);
await p.evaluate(pre=>{if(pre){/* re-dress through the menu */document.querySelector('#doll button[data-p="'+pre+'"]').click()}},process.argv[3]||'');await p.waitForTimeout(1200);
console.log(JSON.stringify(await p.evaluate(()=>({st:DOLL.state(),err:DOLL.err,dbg:DOLL.dbg()}))));
await p.screenshot({path:process.argv[2]||'doll.png',timeout:150000});console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
