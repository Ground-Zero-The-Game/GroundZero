// Local web server for the game. Models (.glb) can't load from file://, so play via: node tools/serve.js  then open http://localhost:8080
// Also used by tools/smoke.js: require('./serve.js').start(port) returns a promise of the server.
const http=require('http'),fs=require('fs'),path=require('path');
const ROOT=path.resolve(__dirname,'..');
const T={'.html':'text/html','.js':'text/javascript','.css':'text/css','.glb':'model/gltf-binary','.gltf':'model/gltf+json','.bin':'application/octet-stream','.png':'image/png','.jpg':'image/jpeg','.json':'application/json','.mp3':'audio/mpeg','.ogg':'audio/ogg'};
function start(port){return new Promise(ok=>{const s=http.createServer((q,r)=>{let f=path.join(ROOT,decodeURIComponent(q.url.split(/[?#]/)[0]));if(!f.startsWith(ROOT)){r.writeHead(403);r.end();return}
 if(f.endsWith(path.sep))f+='index.html';fs.readFile(f,(e,b)=>{if(e){r.writeHead(404);r.end();return}r.writeHead(200,{'Content-Type':T[path.extname(f).toLowerCase()]||'application/octet-stream'});r.end(b)})}).listen(port,'127.0.0.1',()=>ok(s))})}
module.exports={start};
if(require.main===module)start(+process.argv[2]||8080).then(s=>console.log('Ground Zero: http://localhost:'+s.address().port));
