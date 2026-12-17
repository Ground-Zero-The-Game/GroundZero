// node tools/assetview/shot.js <folder under assets> <out.png> : one picture of every model in a folder
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'../..'),dir=process.argv[2],out=process.argv[3]||'assets.png';
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(path.join(d,e.name)):/\.(glb|gltf)$/i.test(e.name)?[path.join(d,e.name)]:[]);
const list=walk(path.join(root,dir)).map(f=>path.relative(root,f).split(path.sep).map(encodeURIComponent).join('/'));
const T={'.html':'text/html','.js':'text/javascript','.glb':'model/gltf-binary','.gltf':'model/gltf+json','.png':'image/png','.jpg':'image/jpeg','.bin':'application/octet-stream'};
const srv=http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,b)=>{if(e){r.writeHead(404);r.end();return}r.writeHead(200,{'Content-Type':T[path.extname(f).toLowerCase()]||'application/octet-stream'});r.end(b)})}).listen(0,async()=>{
 const b=await chromium.launch(),p=await b.newPage({viewport:{width:1600,height:1000}});
 await p.goto(`http://localhost:${srv.address().port}/tools/assetview/view.html?title=${encodeURIComponent(dir)}&list=${list.join(',')}`);
 await p.waitForFunction('window.done',null,{timeout:120000});await p.screenshot({path:out});await b.close();srv.close();console.log(list.length,'models ->',out)});
