const {chromium}=require('playwright');
// Character line-up: one of each faction plus a zombie, posed in the street. Usage: node tools/lineup.js <out> [dist] [facing] [nopost,noshadow]
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1000,height:600}});
const errs=[];p.on('console',m=>{if(/error/i.test(m.type())&&!/Failed to load/.test(m.text()))console.log('C:',m.text().slice(0,2000))});p.on('pageerror',e=>errs.push(e.stack||e.message));
await p.addInitScript(()=>{let s=20261216;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});

await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('file://'+require('path').resolve(__dirname,'..','index.html')+'#debug');await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:60000});
await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});await p.waitForTimeout(200);
const out=process.argv[2]||'lu',cd=+(process.argv[3]||3.2),fc=+(process.argv[4]||Math.PI),np=process.argv[5]||'';
const r=await p.evaluate(([cd,fc,np])=>{const H=__H,P=H.P;if(np.includes('nopost'))H.SET.post=false;if(np.includes('noshadow')){H.SET.shadows=false;H.applyQuality()}if(np.includes('nohumshadow'))H.HUM.L.forEach(l=>{l.m.receiveShadow=false;l.m.material.needsUpdate=true});for(const z of H.ents)if(z!==P)z.dead=true;H.frame(1/30);
 H.S.time=.42;H.S.fp=true;P.lv=0;P.x=0;P.z=34;H.aim(Math.PI,-.12);
 const facs=['you','wardens','reavers','drifters','z','scrappers'];const L=[];
 facs.forEach((f,i)=>{const zed=f==='z',e=H.spawn(zed,zed?null:f,(i-2.5)*1.05,34+cd);if(f==='you')H.initCol(e);e.face=e.ry=fc;e.lv=0;e.y=0;e.tv=0;L.push(e)});
 H.S.pausedU=true;for(let f=0;f<8;f++)H.frame(1/30);
 return {n:H.HUM.L.filter(l=>l.n).map(l=>l.a+l.fi+":"+l.n),looks:L.map(e=>e.lk.arch+":"+e.lk.f)}},[cd,fc,np]);
console.log(JSON.stringify(r));
await p.screenshot({path:out+'.png',timeout:150000});
console.log('ERRS',errs.join('\n'));await b.close()})();
