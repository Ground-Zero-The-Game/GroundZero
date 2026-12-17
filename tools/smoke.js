// Smoke test: loads the game, starts it, runs RTS and late game, reports any error. Usage: node tools/smoke.js [out.png]
// Needs Playwright + Chromium (npm i -D playwright && npx playwright install chromium on a fresh machine).
const {chromium}=require('playwright'),path=require('path');
const ROOT=path.resolve(__dirname,'..');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:900,height:550}});const errs=[];
p.on('pageerror',e=>errs.push((e.stack||e.message).split('\n').slice(0,3).join(' | ')));
p.on('console',m=>{if(m.type()==='error'&&!/Failed to load|ERR_/.test(m.text()))errs.push('console: '+m.text().slice(0,300))});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');
await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:90000}).catch(e=>errs.push('never ready: '+e.message.slice(0,100)));
await p.click('#go');await p.waitForTimeout(2000);
const r=await p.evaluate(()=>{const H=__H;for(let i=0;i<20;i++)H.frame(1/30);H.toggleMode();for(let i=0;i<10;i++)H.frame(1/30);H.toggleMode();H.lateGame();for(let i=0;i<20;i++)H.frame(1/30);return {ents:H.ents.length,mode:H.S.mode,drawCalls:H.ren.info.render.calls}}).catch(e=>'EVAL FAILED '+e.message);
console.log(JSON.stringify(r));await p.evaluate(()=>{window.requestAnimationFrame=()=>0});await p.waitForTimeout(300);
await p.screenshot({path:process.argv[2]||path.join(ROOT,'tools','smoke.png'),timeout:120000});
console.log(errs.length?'ERRORS:\n'+errs.join('\n'):'OK: no errors');await b.close();process.exit(errs.length?1:0)})();
