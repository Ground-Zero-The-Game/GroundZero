// Base buildings close-up. Loads the late game, adds a row of buildings under construction, and
// photographs a base from a few angles. Usage: node bases/tools/shot.js [outPrefix] [base#] [time 0..1]
const {chromium}=require('playwright'),path=require('path');
const ROOT=path.resolve(__dirname,'..','..'),out=process.argv[2]||path.join(ROOT,'bases','tools','base'),bi=+(process.argv[3]||0),tm=+(process.argv[4]||.36);
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:650}});const errs=[];
p.on('pageerror',e=>errs.push(e.stack||e.message));
await p.addInitScript(()=>{let s=20261217;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('file://'+ROOT+'/index.html#debug');
await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:90000});
await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
const views=await p.evaluate(([bi,tm])=>{const H=__H;H.lateGame();for(let i=0;i<5;i++)H.frame(1/30);
 const b=H.bases[bi];
 // a fresh level-1 outpost with every building at a different stage of construction
 const o=H.newBase(b.x+48,b.z);o.lvl=4;o.wall=null;H.buildBase(o);const ts=['storage','beds','garden','well','workshop','infirmary','tower'];
 ts.forEach((t,i)=>{const f=H.placeFac(o,t,true);if(f){f.prog=(i+1)/8*FT[t].work;f.paid=FT[t].cost}});
 H.S.time=tm;H.S.pausedU=true;for(let i=0;i<4;i++)H.frame(1/30);
 return [[b,0.7,24,22],[b,2.6,14,16],[b,4.4,7,4.5],[o,1.2,22,26]].map(([B,a,r,h])=>({x:B.x,z:B.z,a,r,h}))},[bi,tm]);
for(let i=0;i<views.length;i++){const v=views[i];
 await p.evaluate(v=>{const H=__H;H.frame(1/30);H.cam.position.set(v.x+Math.cos(v.a)*v.r,v.h,v.z+Math.sin(v.a)*v.r);H.cam.lookAt(v.x,1.5,v.z);H.cam.updateMatrixWorld();
  if(H.SET.post&&H.POST.ok)H.POST.render(1/30);else H.ren.render(H.scene,H.cam)},v);
 await p.screenshot({path:`${out}${i}.png`,timeout:150000})}
console.log(errs.length?'ERRORS:\n'+errs.join('\n'):'OK');await b.close()})();
