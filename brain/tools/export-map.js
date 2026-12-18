// One-off: dumps the game's town plan (roads, lake, buildings) into brain/data/map.json so the simulation can use
// the same map with no game code. Usage: node brain/tools/export-map.js
const {chromium}=require('playwright'),path=require('path'),fs=require('fs');
(async()=>{const srv=await require('../../tools/serve.js').start(0);const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const p=await b.newPage();await p.route('**fonts.googleapis**',r=>r.abort());
await p.goto('http://localhost:'+srv.address().port+'/index.html#debug');
await p.waitForFunction(()=>window.__H&&__H.HUM.ready(),null,{timeout:90000});
const m=await p.evaluate(()=>{const r1=v=>Math.round(v*10)/10;
 return{half:HALF,
  roads:LAYOUT.roads.map(r=>({name:r.name,k:r.k,w:r.w,pts:r.pts.filter((_,i)=>i%3===0||i===r.pts.length-1).map(q=>[r1(q[0]),r1(q[1])])})),
  lake:{x:-105,z:100,rx:56,rz:40},
  bldgs:LAYOUT.bldgs.map(x=>({kind:x.kind,x:r1(x.x),z:r1(x.z),w:r1(x.W),d:r1(x.D),face:x.fs})),
  props:LAYOUT.props.map(x=>({t:x.t,x:r1(x.x),z:r1(x.z),w:r1(x.w),d:r1(x.d)})),
  camps:FL.filter(f=>FAC[f]&&FAC[f].home).map(f=>({fac:f,x:FAC[f].home.x,z:FAC[f].home.z}))}});
fs.writeFileSync(path.join(__dirname,'..','data','map.json'),JSON.stringify(m));
const kinds={};for(const x of m.bldgs)kinds[x.kind]=(kinds[x.kind]||0)+1;console.log('half',m.half,'roads',m.roads.length,'bldgs',m.bldgs.length,kinds,'props',m.props.length);
await b.close();process.exit(0)})();
