// Pause menu test: opens the menu, visits every tab, changes settings, resumes. Usage: node tools/pausetest.js [out.png]
const {chromium}=require('playwright'),path=require('path');
const ROOT=path.resolve(__dirname,'..');
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:640}});const errs=[];
p.on('pageerror',e=>errs.push((e.stack||e.message).split('\n').slice(0,3).join(' | ')));
p.on('console',m=>{if(m.type()==='error'&&!/Failed to load|ERR_/.test(m.text()))errs.push('console: '+m.text().slice(0,300))});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('file://'+ROOT+'/index.html#debug');
await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:90000}).catch(e=>errs.push('never ready: '+e.message.slice(0,100)));
await p.click('#go');await p.waitForTimeout(1500);
const ok=(c,m)=>{if(!c)errs.push('FAIL: '+m)};
await p.keyboard.press('Escape');ok(await p.$eval('#menu',e=>!e.hidden),'Esc opens menu');
const tabs=await p.$$eval('.pm-tab',a=>a.map(x=>x.dataset.tab));ok(tabs.length>=6,'tabs rendered');
for(const t of tabs){await p.click(`[data-tab=${t}]`);ok(await p.$eval('.pm-main h2',e=>e.textContent.length>0),'tab '+t)}
await p.click('[data-tab=gfx]');await p.click('[data-seg=cap][data-v="30"]');ok(await p.evaluate(()=>__H.SET?__H.SET.cap===30:JSON.parse(localStorage.getItem('holdout.set')).cap===30),'cap saved');
await p.click('[data-seg=cap][data-v="60"]');
await p.click('[data-tab=play]');await p.$eval('[data-sl=sens]',e=>{e.value=1.5;e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))});
ok(await p.evaluate(()=>JSON.parse(localStorage.getItem('holdout.set')).sens===1.5),'sensitivity saved');
await p.$eval('[data-sl=sens]',e=>{e.value=1;e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))});
await p.click('[data-tab=keys]');await p.waitForTimeout(300);
await p.screenshot({path:process.argv[2]||path.join(ROOT,'tools','pause.png')});
await p.keyboard.press('ArrowUp');
await p.keyboard.press('Escape');ok(await p.$eval('#menu',e=>e.hidden),'Esc closes menu');
console.log(errs.length?'ERRORS:\n'+errs.join('\n'):'OK: pause menu');await b.close();process.exit(errs.length?1:0)})();
