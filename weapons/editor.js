'use strict';
// Weapons thread: the weapon editor. O opens it. Pick a gun, fit attachments per slot, watch the stats change, Apply to equip.
// Own small renderer (made on open, disposed on close) so it costs nothing while closed. Attachments are unlimited for now (Economy will gate them).
const WEDIT=(()=>{
 const SLOTS=[['scope','Scope'],['muzzle','Muzzle'],['grip','Foregrip'],['bipod','Bipod'],['stock','Stock'],['light','Light'],['bayonet','Bayonet']];
 let root=null,ren=null,sc=null,cam=null,gun=null,id='ar',att=[],yaw=-.6,pit=.15,raf=0,drag=null,open=false;
 const css=`#wedit{position:fixed;inset:0;z-index:30;background:rgba(10,12,14,.82);display:none;font:14px Oswald,sans-serif;color:#e8e6e0}
 #wedit .box{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:min(900px,96vw);display:flex;gap:14px;flex-wrap:wrap;background:#1c1f22;border:1px solid #444;border-radius:8px;padding:14px}
 #wedit canvas{width:min(520px,92vw);height:320px;background:linear-gradient(#3a4046,#23272b);border-radius:6px;cursor:grab;touch-action:none}
 #wedit .side{flex:1;min-width:240px}#wedit h3{margin:0 0 8px;font:500 18px Oswald,sans-serif;letter-spacing:.06em}
 #wedit button{background:#2b3034;color:#e8e6e0;border:1px solid #555;border-radius:4px;padding:4px 8px;margin:2px;cursor:pointer;font:inherit;font-size:13px}
 #wedit button.on{background:#3d5a39;border-color:#7ab070}#wedit button.go{background:#2f4a2c;border-color:#7ab070}
 #wedit .row{margin:6px 0;display:flex;flex-wrap:wrap;align-items:center}#wedit .row b{width:100%;display:block;font-size:11px;opacity:.65;letter-spacing:.08em;text-transform:uppercase}
 #wedit table{width:100%;border-collapse:collapse;font-size:13px}#wedit td{padding:2px 4px;border-bottom:1px solid #2e3338}#wedit td+td{text-align:right}
 #wedit .up{color:#8fd07f}#wedit .dn{color:#e08a70}`;
 function ensure(){if(root)return;const st=document.createElement('style');st.textContent=css;document.head.appendChild(st);
  root=document.createElement('div');root.id='wedit';root.innerHTML='<div class="box"><div><canvas width="520" height="320"></canvas><div style="font-size:12px;opacity:.6;margin-top:4px">Drag to rotate · O or Esc to close</div></div><div class="side"></div></div>';document.body.appendChild(root);
  const c=root.querySelector('canvas');
  c.addEventListener('pointerdown',e=>{drag=[e.clientX,e.clientY];c.setPointerCapture(e.pointerId)});
  c.addEventListener('pointermove',e=>{if(!drag)return;yaw+=(e.clientX-drag[0])*.01;pit=Math.max(-.6,Math.min(.9,pit+(e.clientY-drag[1])*.006));drag=[e.clientX,e.clientY]});
  c.addEventListener('pointerup',()=>drag=null);
  root.addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;const a=b.dataset.a;
   if(a==='gun'){const ids=Object.keys(WEAP.W),i=ids.indexOf(id);id=ids[(i+(+b.dataset.d)+ids.length)%ids.length];att=[];rebuild()}
   else if(a==='att'){const slot=b.dataset.s,v=b.dataset.v;att=att.filter(x=>WEAP.A[x].slot!==slot);if(v)att.push(v);rebuild()}
   else if(a==='apply'){P.gun=id;P.att=att.slice();P._mg=null;close()}
   else if(a==='cancel')close();ui()})}
 function rebuild(){if(gun)sc.remove(gun);gun=WEAP.build(id,att);gun.userData.fresh=1;sc.add(gun)}
 // stats table: modified vs the bare gun
 function ui(){const d=WEAP.get(id),S0=WEAP.of({gun:id,att:[]}),S1=WEAP.of({gun:id,att}),side=root.querySelector('.side');
  const row=(n,a,b,fmt,better)=>{const k=b===a?'':(better?(b>a?'up':'dn'):(b<a?'up':'dn'));return `<tr><td>${n}</td><td class="${k}">${fmt(b)}</td></tr>`};
  let h=`<h3><button data-a="gun" data-d="-1">‹</button>${d.n}<button data-a="gun" data-d="1">›</button></h3>`;
  for(const [s,n] of SLOTS){if(!d.slots.includes(s))continue;const opts=Object.keys(WEAP.A).filter(k=>WEAP.A[k].slot===s),cur=att.find(x=>WEAP.A[x].slot===s)||'';
   h+=`<div class="row"><b>${n}</b><button data-a="att" data-s="${s}" data-v="" class="${cur?'':'on'}">None</button>`+opts.map(k=>`<button data-a="att" data-s="${s}" data-v="${k}" class="${cur===k?'on':''}">${WEAP.A[k].n}</button>`).join('')+'</div>'}
  h+='<table>'+row('Damage',S0.dmg,S1.dmg,x=>x+(S1.pel>1?' ×'+S1.pel:''),1)+row('Range',S0.rng,S1.rng,x=>x.toFixed(0)+' m',1)+row('Spread',S0.spr,S1.spr,x=>x.toFixed(1)+'°',0)+row('Fire rate',S0.rpm,S1.rpm,x=>x+' rpm',1)+row('Magazine',S0.mag,S1.mag,x=>x,1)+row('Loudness',S0.loud,S1.loud,x=>Math.round(x*100)+'%',0)+'</table>';
  h+='<div style="margin-top:10px"><button class="go" data-a="apply">Equip</button><button data-a="cancel">Cancel</button></div>';side.innerHTML=h}
 function frame(){if(!open)return;raf=requestAnimationFrame(frame);
  if(gun&&gun.userData.box&&gun.userData.fresh){gun.userData.fresh=0;const b=gun.userData.box;gun.position.set(-(b.min.x+b.max.x)/2,-(b.min.y+b.max.y)/2,-(b.min.z+b.max.z)/2);gun.userData.sz=Math.max(b.max.x-b.min.x,b.max.y-b.min.y,b.max.z-b.min.z)}
  const r=((gun&&gun.userData.sz)||1)*.95;cam.position.set(Math.sin(yaw)*Math.cos(pit)*r*2.3,Math.sin(pit)*r*2.3,Math.cos(yaw)*Math.cos(pit)*r*2.3);cam.lookAt(0,0,0);ren.render(sc,cam)}
 function openE(){ensure();if(open)return;open=true;if(typeof unlock==='function')unlock();document.body.classList.add('wedit');root.style.display='block';
  ren=new THREE.WebGLRenderer({canvas:root.querySelector('canvas'),antialias:true});ren.setSize(520,320,false);ren.setClearColor(0x2c3238,1);ren.outputEncoding=THREE.sRGBEncoding;
  sc=new THREE.Scene();sc.add(new THREE.HemisphereLight(0xffffff,0x778899,1.3));const dl=new THREE.DirectionalLight(0xffe2b0,1.1);dl.position.set(2,3,2);sc.add(dl);
  cam=new THREE.PerspectiveCamera(32,520/320,.05,20);id=WEAP.gunFor(P);att=(P.att||[]).slice();rebuild();ui();frame()}
 function close(){if(!open)return;open=false;cancelAnimationFrame(raf);root.style.display='none';document.body.classList.remove('wedit');if(ren){ren.dispose();ren.forceContextLoss&&ren.forceContextLoss();ren=null}sc=null;gun=null}
 addEventListener('keydown',e=>{if(e.repeat)return;if(e.code==='KeyO'&&(open||!anyUI())){e.preventDefault();open?close():openE()}else if(e.code==='Escape'&&open)close()},true);
 return {open:openE,close,get isOpen(){return open}}})();
