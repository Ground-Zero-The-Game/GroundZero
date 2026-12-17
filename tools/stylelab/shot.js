// node tools/stylelab/shot.js real [1,5] renders real.html (realistic looks) to out/real-N.png.
// Renders every style in lab.html to tools/stylelab/out/style-N.png, plus a contact sheet. Usage: node tools/stylelab/shot.js [style numbers, e.g. 1,5]
const {chromium}=require('playwright'),path=require('path'),fs=require('fs');
(async()=>{const out=path.join(__dirname,'out');fs.mkdirSync(out,{recursive:true});
const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const real=process.argv[2]==='real',page=real?'real.html':'lab.html',pre=real?'real-':'style-';
const p=await b.newPage({viewport:{width:real?1600:1200,height:800}});p.on('pageerror',e=>console.log('ERR',e.message));
const want=(process.argv[real?3:2]||'1,2,3,4,5,6,7,8,9,10').split(',').map(Number);
for(const n of want){await p.goto('file://'+path.join(__dirname,page)+'?s='+(n-1));await p.waitForFunction(()=>document.title.startsWith('done'),null,{timeout:300000});
 console.log(pre,n,await p.title());await p.screenshot({path:path.join(out,pre+n+'.png')})}
await b.close()})();
