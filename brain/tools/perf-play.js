// Measures play.html frame rate at x1/x4/x16 under CPU throttling (weak-PC test). Usage: node brain/tools/perf-play.js
const {chromium}=require('playwright');
(async()=>{const srv=await require('../../tools/serve.js').start(0);const b=await chromium.launch();
for(const [W,H,rate] of [[1920,1080,6],[1920,1080,12]]){
 const p=await b.newPage({viewport:{width:W,height:H}});const c=await p.context().newCDPSession(p);await c.send('Emulation.setCPUThrottlingRate',{rate});
 await p.goto('http://localhost:'+srv.address().port+'/brain/play.html');await p.waitForFunction(()=>window.PLAY&&PLAY.w,null,{timeout:60000});
 const res={};for(const s of[1,4,16]){const r=await p.evaluate(async(s)=>{PLAY.setSpeed(s);const w=PLAY.w,t0w=w.t;let n=0,t0=performance.now(),worst=0,l=t0;await new Promise(res=>{const f=(t)=>{n++;worst=Math.max(worst,t-l);l=t;if(t-t0<4000)requestAnimationFrame(f);else res()};requestAnimationFrame(f)});const el=(performance.now()-t0)/1000;return{fps:+(n/el).toFixed(1),worstMs:+worst.toFixed(0),simSpeedAchieved:+((w.t-t0w)/el).toFixed(1)}},s);res['x'+s]=r}
 console.log(W+'x'+H+' cpu throttle '+rate+'x',JSON.stringify(res));await p.close()}
await b.close();process.exit(0)})();
