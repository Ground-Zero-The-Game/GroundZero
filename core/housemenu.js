'use strict';
// RTS house menu (Core thread): right-click a building with a squad selected.
// Quick click = default order. Hold right mouse = a list of options appears; release over one (or click one) to run it.
// No enemies inside: Loot, Barricade, Start base / Move in, Garrison. Enemies inside: combat options only, until they are dead.
const HM={el:null,down:null,open:false,jobs:[],B:null,items:[]};
const hmEnemies=B=>ents.filter(e=>!e.dead&&hostile(P,e)&&Math.abs(e.x-B.x)<B.hw+1.2&&Math.abs(e.z-B.z)<B.hd+1.2);
const hmSquad=()=>sel.filter(e=>!e.dead);
const hmName=B=>B.kind==='house'||B.kind==='apartment'?(B.model||'House'):(BK[B.kind]?BK[B.kind].n:'Building');
const hmSpread=(B,i,n,r)=>{const a=i/n*Math.PI*2;return{x:B.x+Math.cos(a)*r,z:B.z+Math.sin(a)*r}};
function hmOpenings(B){const f=o=>Math.abs(o.x-B.x)<B.hw+1.3&&Math.abs(o.z-B.z)<B.hd+1.3;return doors.filter(f).concat(wins.filter(f))}
function hmLoot(B,ev){const rooms=B.rooms.filter(x=>siteLeft(x)>=.5);const n=hmName(B).toLowerCase();
 if(!rooms.length)return log(`The ${n} is picked clean.`);
 const c=hmSquad();rooms.sort((a,b)=>dist(a,c[0]||P)-dist(b,c[0]||P));
 c.forEach(e=>{cancelTask(e);if(ev&&ev.shiftKey&&e.order&&e.order.t==='loot')(e.oq=e.oq||[]).push(...rooms);else{e.oq=rooms.slice(1);e.order={t:'loot',s:rooms[0]}}});
 marker(B,0xd8b25a);log(`Looting the ${n}, ${rooms.length} room${rooms.length>1?'s':''}.`)}
function hmBarricade(B){const c=hmSquad();c.forEach(e=>{cancelTask(e);e.oq=[];e.order={t:'move',x:B.x,z:B.z+B.hd+2,lv:0}});
 HM.jobs.push({k:'barr',B,units:c,t0:S.clock});marker(B,0xc9a24a);log(`Squad moving to barricade the ${hmName(B).toLowerCase()}.`)}
function hmGarrison(B){const c=hmSquad(),n=c.length;c.forEach((e,i)=>{cancelTask(e);e.oq=[];const p=hmSpread(B,i,Math.max(n,1),Math.min(B.hw,B.hd)*.45);e.order={t:'move',x:p.x,z:p.z,lv:0}});marker(B,0x6fd36a);log(`${n} garrisoning the ${hmName(B).toLowerCase()}.`)}
function hmBase(B){const ex=bases.find(b=>b.hq===B);
 if(ex){const m=hmSquad().filter(e=>e!==P);m.forEach(e=>{e.order=null;cancelTask(e);e.facRef=null;e.home=ex;if(e.job==='follow')e.job='idle'});marker(ex,0x6fd36a);return log(`${m.length} moved into ${ex.name}.`,'#6fd36a')}
 if(bases.length>=5)return log('Five bases is the most one colony can hold.');
 if(bases.some(b=>dist(b,B)<60))return log('Too close to another base. Spread out.');
 if(P.inv.scrap<10)return log('Claiming a building needs 10 scrap in your pack to fortify it.');
 P.inv.scrap-=10;const b=newBase(B.x,B.z,B);log(`Claimed the ${hmName(B).toLowerCase()} as ${b.name}. Your people board it up and fence the yard.`,'#6fd36a');
 COL.forEach(e=>{if(!e.home)e.home=b});hmGarrison(B)}
function hmAssault(B,breach){const c=hmSquad();c.forEach(e=>{cancelTask(e);e.oq=[];e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}});
 if(breach){const mid=c.reduce((a,e)=>({x:a.x+e.x/c.length,z:a.z+e.z/c.length}),{x:0,z:0}),op=hmOpenings(B).filter(o=>!o.broken&&o.lv===0).sort((a,b)=>dist(a,mid)-dist(b,mid))[0];
  if(op){if(P.gren>0){P.gren--;explode(op.x,1.2,op.z,0,3.2,P);log('Breaching charge!','#e0573f')}else{op.hp=0;bashHit(op,{x:op.x-1,z:op.z});log('Breaking in.','#e0573f')}}}
 HM.jobs.push({k:'clear',B,units:c,t0:S.clock,go:S.clock+(breach?1.6:0),tick:0});marker(B,0xe0573f);log(`${breach?'Breaching':'Assaulting'} the ${hmName(B).toLowerCase()}.`,'#e0573f')}
function hmSurround(B){const c=hmSquad(),n=c.length,r=Math.max(B.hw,B.hd)+6;c.forEach((e,i)=>{cancelTask(e);e.oq=[];const p=hmSpread(B,i,Math.max(n,1),r);e.order={t:'move',x:p.x,z:p.z,lv:0}});marker(B,0xe0b04a);log(`Surrounding the ${hmName(B).toLowerCase()}.`)}
function hmFallBack(B){const h=homeBase();hmSquad().forEach(e=>{cancelTask(e);e.oq=[];if(h&&e!==P)e.order={t:'goto',b:h};else e.order={t:'move',x:e.x+(e.x-B.x)*1.5,z:e.z+(e.z-B.z)*1.5,lv:e.lv}});log('Falling back.','#d8d2c2')}
function hmOptions(B){const en=hmEnemies(B);
 if(en.length)return{head:`${hmName(B)} · ${en.length} hostile${en.length>1?'s':''} inside`,items:[
  {t:'Assault building',d:'Go in and kill them',f:()=>hmAssault(B,false)},{t:'Breach & clear',d:'Blow the door, then assault',f:()=>hmAssault(B,true)},
  {t:'Surround & hold',d:'Ring the building, hold fire lines',f:()=>hmSurround(B)},{t:'Fall back',d:'Pull the squad out',f:()=>hmFallBack(B)}]};
 const ex=bases.find(b=>b.hq===B);
 const L={t:'Loot building',d:'Search every room',f:ev=>hmLoot(B,ev)},T=TKO.items(B,hmSquad());   // barricade / outpost / upgrade / walls: bases/takeover.js
 return{head:ex?`${hmName(B)} · ${ex.name} · level ${ex.lvl}`:hmName(B),items:(ex?T:[L,...T]).concat(ex?[{t:`Move into ${ex.name}`,d:'Station the squad there',f:()=>hmBase(B)},L]:[],[{t:'Garrison',d:'Hold position inside',f:()=>hmGarrison(B)}])}}
function hmTick(){const J=HM.jobs;for(let i=J.length-1;i>=0;i--){const j=J[i];j.units=j.units.filter(e=>!e.dead);
  if(!j.units.length||S.clock-j.t0>120){J.splice(i,1);continue}
  if(j.k==='barr'){if(j.units.some(e=>dist(e,j.B)<j.B.hw+j.B.hd+4)||S.clock-j.t0>40){let n=0;for(const o of hmOpenings(j.B)){if(o.broken)continue;o.barr=true;if(o.kd==='door'){o.open=false;openDoors.delete(o)}n++}doorDirty=true;
    j.B.barricaded=true;log(`${n} doors and windows barricaded on the ${hmName(j.B).toLowerCase()}.`,'#6fd36a');j.units.forEach(e=>{if(e.order&&e.order.t==='move')e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}});J.splice(i,1)}continue}
  if(j.k==='clear'){if(S.clock<j.go||S.clock<j.tick)continue;j.tick=S.clock+.5;const en=hmEnemies(j.B);
   if(!en.length){log(`The ${hmName(j.B).toLowerCase()} is clear.`,'#6fd36a');j.units.forEach(e=>{e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}});J.splice(i,1);continue}
   for(const e of j.units){const o=e.order;if(o&&o.t==='attack'&&!o.tg.dead&&en.includes(o.tg))continue;let best=null,bd=1e9;for(const x of en){const d=dist(e,x);if(d<bd){bd=d;best=x}}if(best)e.order={t:'attack',tg:best}}}}}
function hmClose(){HM.open=false;HM.el.hidden=true}
function hmShow(){const{head,items}=hmOptions(HM.down.B);HM.items=items;HM.open=true;HM.B=HM.down.B;
 HM.el.innerHTML=`<h4>${head}</h4>`+items.map((o,i)=>`<div class="rmi${i===0?' def':''}" data-i="${i}"><b>${o.t}</b><span>${i===0?'click · ':''}${o.d}</span></div>`).join('');
 const x=Math.min(HM.down.x+6,innerWidth-250),y=Math.min(HM.down.y+6,innerHeight-30-items.length*46);HM.el.style.left=x+'px';HM.el.style.top=y+'px';HM.el.hidden=false}
function hmRun(i,ev){const o=HM.items[i];hmClose();if(o)o.f(ev)}
// called from input.js on right mouse down in RTS with a squad: returns true when a building was hit
function hmPress(ev){if(!sel.length)return false;const st=siteAtScreen(ev.clientX,ev.clientY),g=groundAt(ev.clientX,ev.clientY),B=(st&&st.B)||houseAt(g.x,g.z);if(!B||!B.rooms)return false;
 if(HM.open)hmClose();HM.down={B,x:ev.clientX,y:ev.clientY,ev,timer:setTimeout(()=>{if(HM.down)hmShow()},220)};return true}
function hmRelease(ev){const d=HM.down;if(!d)return;clearTimeout(d.timer);HM.down=null;
 if(!HM.open){const o=hmOptions(d.B).items[0];if(o.t==='Loot building'&&d.ev&&d.ev.shiftKey)hmLoot(d.B,d.ev);else o.f(d.ev);return}
 const it=ev.target&&ev.target.closest&&ev.target.closest('.rmi');if(it)hmRun(+it.dataset.i,ev)}
(function(){const el=HM.el=document.createElement('div');el.id='rmenu';el.hidden=true;document.body.appendChild(el);
 el.addEventListener('click',ev=>{const it=ev.target.closest('.rmi');if(it)hmRun(+it.dataset.i,ev)});el.addEventListener('contextmenu',e=>e.preventDefault());
 addEventListener('mousedown',ev=>{if(HM.open&&!el.contains(ev.target))hmClose()},true);
 addEventListener('keydown',ev=>{if(ev.code==='Escape'&&HM.open)hmClose()});
 const css=document.createElement('style');css.textContent='#rmenu{position:fixed;z-index:20;width:236px;background:rgba(18,19,16,.94);border:1px solid #55564c;border-radius:6px;padding:4px;box-shadow:0 6px 24px #000a}#rmenu[hidden]{display:none}#rmenu h4{margin:2px 8px 4px;font:600 13px Oswald,sans-serif;letter-spacing:.04em;color:var(--dim);text-transform:uppercase}#rmenu .rmi{padding:6px 10px;border-radius:4px;cursor:pointer}#rmenu .rmi b{display:block;font:600 16px Oswald,sans-serif}#rmenu .rmi span{font-size:12px;color:var(--dim)}#rmenu .rmi.def b{color:var(--you)}#rmenu .rmi:hover{background:#3a3b33}';document.head.appendChild(css)})();
