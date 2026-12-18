// Squad set check: node tools/setshot.js out.png. Six people selected, three outfits captured into a set, applied with variation.
const {chromium}=require('playwright');
(async()=>{const srv=await require('./serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1280,height:760}});const errs=[];p.on('pageerror',e=>console.log('PAGEERR',e.message));p.on('console',m=>{if(/DOLL|rror/.test(m.text()))console.log('C',m.text().slice(0,200))});p.on('dialog',d=>d.accept('Night Patrol'));
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});await p.click('#go');await p.waitForTimeout(500);
const out=await p.evaluate(async()=>{const H=__H,P=H.P,es=[];for(let i=0;i<6;i++){const e=H.spawn(false,'you',P.x+i,P.z-3);es.push(e)}
 ['rifleman','heavy','scout'].forEach((n,i)=>{LOADOUT.apply(es[i],n)});LOADOUT.apply(es[3],'rifleman');LOADOUT.apply(es[4],'heavy');LOADOUT.apply(es[5],'scout');
 H.setSel(es);DOLL.open();for(let i=0;i<120&&!document.querySelector('.sets select');i++)await new Promise(r=>setTimeout(r,250));
 console.log('DOLLDBG '+document.querySelector('.sets').innerHTML.slice(0,300)+' sel='+H.ents.filter(e=>e.sel).length);document.querySelector('[data-a=capture]').click();await new Promise(r=>setTimeout(r,300));
 document.querySelector('[data-a=saveset]').click();
 const fresh=H.spawn(false,'you',P.x,P.z-6),fresh2=H.spawn(false,'you',P.x+1,P.z-6);H.setSel([fresh,fresh2,es[0],es[1],es[2]]);
 document.querySelector('[data-a=apply]').click();await new Promise(r=>setTimeout(r,300));
 return {sets:Object.keys(LOADOUT.sets()),variants:document.querySelectorAll('.vrow [data-v]').length,kits:[fresh,fresh2,es[0],es[1],es[2]].map(e=>[e.kit.head,e.kit.shirt,e.kit.primary].join('/'))}});
console.log(JSON.stringify(out));await p.waitForTimeout(800);await p.screenshot({path:process.argv[2]||'set.png',timeout:150000});console.log('ERRS',errs.join('\n'));await b.close();srv.close()})();
