// Base screenshots. Loads the late game, gives its four bases wall levels 3, 2, 4 and 5, and photographs
// each compound from above plus a close look at Home Base's HQ. Usage: node bases/tools/shot.js [outPrefix] [time 0..1]
const {chromium}=require('playwright'),path=require('path');
const ROOT=path.resolve(__dirname,'..','..'),out=process.argv[2]||path.join(ROOT,'bases','tools','base'),tm=+(process.argv[3]||.36);
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage({viewport:{width:1100,height:650}});const errs=[];
p.on('pageerror',e=>errs.push(e.stack||e.message));
await p.addInitScript(()=>{let s=20261217;Math.random=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296}});
await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('file://'+ROOT+'/index.html#debug');
await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:90000});
await p.click('#go');await p.waitForTimeout(300);await p.evaluate(()=>{window.requestAnimationFrame=()=>0});
const views=await p.evaluate(([tm])=>{const H=__H;H.lateGame();for(let i=0;i<5;i++)H.frame(1/30);
 [3,2,4,5].forEach((l,i)=>{const b=H.bases[i];if(!b)return;b.lvl=l;b.wall=null;H.buildBase(b)});
 // convert the houses around each HQ: every type once, finished, plus one half done
 const ty=['blacksmith','barracks','workshop','storage','infirmary','beds'],conv=[];let ti=0;
 for(const b of H.bases)for(const q of H.houses){if(ti>=7)break;if(q===b.hq||CONV.baseOf(q)!==b||CONV.convOf(q))continue;const t=ty[ti%6],f=CONV.convert(b,q,t);if(!f)continue;
  if(ti<6){f.built=true;f.prog=FT[t].work}else f.prog=FT[t].work*.5;f.paid=facCost(f);ti++;conv.push(q)}
 const b0=H.bases[0];b0.wall[3]*=.4;b0.wall[5]=0;b0.wall[7]*=.7;
 H.S.time=tm;H.S.pausedU=true;for(let i=0;i<4;i++)H.frame(1/30);
 const v=H.bases.map(b=>{const r=b.rect,s=Math.max(r.x1-r.x0,r.z1-r.z0);return{x:b.x,z:b.z,a:.8,r:s*.85,h:s*.75+groundY(b.x,b.z),ly:groundY(b.x,b.z),hq:b.hq&&b.hq.model}});
 const q=b0.hq||{x:b0.x,z:b0.z,hw:3,hd:3},d=H.doors.find(d=>d.B===q&&d.ext&&d.lv===0)||{x:q.x,z:q.z+q.hd,horiz:true};
 const nx=d.horiz?0:Math.sign(d.x-q.x),nz=d.horiz?Math.sign(d.z-q.z):0;
 v.push({x:d.x,z:d.z,cx:d.x+nx*13+nz*7,cz:d.z+nz*13+nx*7,h:4.5,ly:1.8});
 for(const q of conv){const sd=CONV.sides(q).annex,ax=sd.cx+sd.nx*4,az=sd.cz+sd.nz*4;v.push({x:ax,z:az,cx:ax+sd.nx*13+sd.nz*5,cz:az+sd.nz*13+sd.nx*5,h:8,ly:1.5,hq:'conv '+q.model})}
 return v},[tm]);
for(let i=0;i<views.length;i++){const v=views[i];
 await p.evaluate(v=>{const H=__H;H.frame(1/30);const cx=v.cx!=null?v.cx:v.x+Math.cos(v.a)*v.r,cz=v.cz!=null?v.cz:v.z+Math.sin(v.a)*v.r;
  H.cam.position.set(cx,v.h,cz);H.cam.lookAt(v.x,v.ly,v.z);H.cam.updateMatrixWorld();
  if(H.SET.post&&H.POST.ok)H.POST.render(1/30);else H.ren.render(H.scene,H.cam)},v);
 await p.screenshot({path:`${out}${i}.png`,timeout:150000})}
console.log(JSON.stringify(views.map(v=>v.hq)));console.log(errs.length?'ERRORS:\n'+errs.join('\n'):'OK '+views.length);await b.close()})();
