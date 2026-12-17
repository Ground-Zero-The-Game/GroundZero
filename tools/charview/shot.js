// Renders one outfit from three angles without the game. Usage: node tools/charview/shot.js "out.png@a=soldier&shirt=8a7a5a&pants=7a6a4a&gear=4a5232&hat=5a5a3a&hair=3a2a1e&sl=1&gl=1"
// Query keys: a outfit, f detail level (1,2,4,8), shirt/pants/gear/hat/hair/skin hex colours, sl sleeves, gl gloves, m optional-part mask, v angles, cy/cz/fov camera.
const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:+(process.env.W||1100),height:+(process.env.H||700)}});p.on('pageerror',e=>console.log('ERR',e.message));
for(const [out,q] of process.argv.slice(2).map(a=>a.split('@'))){await p.goto('file://'+__dirname+'/view.html?'+q);await p.waitForFunction(()=>document.title.startsWith('done'),null,{timeout:120000});
console.log(out,await p.title());await p.screenshot({path:out})}
await b.close()})();
