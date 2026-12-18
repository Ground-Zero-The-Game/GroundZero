'use strict';
/* ================= colonist economy ================= */
const eff=e=>clamp(Math.min(e.hun,e.thi,e.ene)/35,.3,1)*(.6+.4*((e.home&&e.home.cap?e.home.morale:60)/100))*(e.hp<e.max*.5?.7:1);
function addStock(b,r,v){const a=Math.min(v,Math.max(0,b.cap[r]-b.stock[r]));b.stock[r]+=a;return a}
function deposit(e,b){let moved=0;for(const r of RES){if(e.inv[r]<=0)continue;const a=addStock(b,r,e.inv[r]);e.inv[r]-=a;moved+=a*RI[r].w}return moved}
function takeInto(e,src,order){const cap=carryCap(e);let got=0;
 for(const r of order){if(src[r]<=0)continue;if(e===P&&r==='ammo'){const a=Math.min(src.ammo,P.amax-P.ammo);P.ammo+=a;src.ammo-=a;got+=a*RI.ammo.w}
  const room=(cap-wt(e.inv))/RI[r].w;const a=Math.min(src[r],Math.floor(room+1e-6));if(a<=0)continue;src[r]-=a;e.inv[r]+=a;got+=a*RI[r].w}return got}
function needs(e,dt){const k=dt/DAYLEN;
 e.hun-=70*k*(e.trait==='Light eater'?.6:1)*(e.sleeping?.5:1);e.thi-=100*k*(e.sleeping?.5:1);
 if(e.sleeping)e.ene+=(e.bed?300:150)*k;else e.ene-=75*k*(e.trait==='Insomniac'?.6:1);
 e.hun=clamp(e.hun,0,100);e.thi=clamp(e.thi,0,100);e.ene=clamp(e.ene,0,100);
 const b=baseAt(e),carry=e.task&&e.task.k==='haul'?e.task.r:null;
 if(e.hun<55){if(b&&b.stock.food>=1){b.stock.food--;e.hun+=45;S.today.eaten++}else if(e.inv.food>=1&&carry!=='food'){e.inv.food--;e.hun+=45;S.today.eaten++}}
 if(e.thi<55){if(b&&b.stock.water>=1){b.stock.water--;e.thi+=45;S.today.drunk++}else if(e.inv.water>=1&&carry!=='water'){e.inv.water--;e.thi+=45;S.today.drunk++}}
 if(e.hun<=0||e.thi<=0)hurt(e,dt*.35,null);
 if(e!==P)e.amax=e.order?40:{guard:60,scav:30,haul:30,follow:40}[e.job]||10;
 if(b){if(e.ammo<e.amax&&b.stock.ammo>=1){const a=Math.min(e.amax-e.ammo,Math.floor(b.stock.ammo));e.ammo+=a;b.stock.ammo-=a}
  e.hp=Math.min(e.max,e.hp+dt*(b.medic?6:1));if(b.medic&&e.hp<e.max)b.medUse+=dt*6;
  if(e===P){if(P.inside!==b){P.inside=b;const keep={food:Math.min(P.inv.food,3),water:Math.min(P.inv.water,3),meds:Math.min(P.inv.meds,2)};
    for(const r in keep)P.inv[r]-=keep[r];const m=deposit(P,b);for(const r in keep)P.inv[r]+=keep[r];if(m>=1)log(`Unloaded your pack at ${b.name}.`,'#6fd36a')}}
  else if(b===e.home&&!carry)deposit(e,b)}
 else{if(e===P)P.inside=null;e.hp=Math.min(e.max,e.hp+dt*.15)}
 if(e===P&&e.hp<e.max*.4&&P.inv.meds>=1&&S.clock>(P.medT||0)){P.inv.meds--;P.hp=Math.min(P.max,P.hp+40);P.medT=S.clock+3;log('You patched yourself up (1 meds).')}}
function assignFac(e,b,type){if(e.facRef&&e.facRef.built&&e.facRef.t===type&&b.fac.includes(e.facRef))return e.facRef;e.facRef=null;
 for(const f of b.fac)if(f.t===type&&f.built&&f.wk<FT[type].slots){f.wk++;e.facRef=f;return f}return null}
function work(e,b,job,dt){const k=dt/DAYLEN*eff(e);
 if(job==='farm'){const m=(1+e.sk.farm*.08)*(e.trait==='Green thumb'?1.4:1),wn=1.5*k;const wet=b.stock.water>=wn;if(wet)b.stock.water-=wn;
  S.today.grown+=addStock(b,'food',5*k*m*(wet?1:.4));e.sk.farm+=k*.5;e.status=wet?'Farming':'Farming, no water'}
 else if(job==='water'){S.today.water+=addStock(b,'water',8*k);e.status='Collecting water'}
 else if(job==='craft'){const m=(1+e.sk.craft*.08)*(e.trait==='Tinkerer'?1.4:1);e.sk.craft+=k*.5;
  if(b.recipe==='ammo'){const s=10*k*m;if(b.stock.scrap>=s&&b.stock.ammo<b.cap.ammo){b.stock.scrap-=s;S.today.crafted+=addStock(b,'ammo',s*8);e.status='Crafting ammo'}else e.status=b.stock.scrap<s?'Crafting: no scrap':'Crafting: ammo full'}
  else{const s=2*k*m;if(b.stock.scrap>=s*2&&b.stock.water>=s){b.stock.scrap-=s*2;b.stock.water-=s;S.today.crafted+=addStock(b,'meds',s);e.status='Making meds'}else e.status='Meds: needs scrap and water'}}
 else if(job==='medic'){b.medic=true;e.status=b.medUse>0?'Treating the wounded':'Medic on call'}}
const bedPos=(e,b)=>{const p={x:b.x+Math.cos(e.id*2.4)*(2+e.id%4),z:b.z+Math.sin(e.id*2.4)*(2+e.id%4)};return solid(p.x,p.z,.6)?freePt(b.x,b.z,6):p};
const busyTrip=e=>e.task&&((e.task.k==='haul'&&e.task.st==='go')||(e.task.k==='scav'&&e.task.st!=='out'));
// a hauler with a route only works that line, and will push surplus down it even when the far end is not short yet
function pickHaul(e){let best=null,bs=0;const cap=carryCap(e),rt=e.route;
 const tos=rt&&rt.to?[rt.to]:bases,frs=rt&&rt.fr?[rt.fr]:bases,rs=rt&&rt.r?[rt.r]:RES,min=r=>r==='ammo'?10:1;
 for(const to of tos)for(const r of rs){const need=to.tgt[r]-to.stock[r]-to.inbound[r],room=to.cap[r]-to.stock[r]-to.inbound[r];
  const want=rt?Math.min(room,Math.max(need,0)+(need<1?room*.4:0)):need;if(want<min(r))continue;
  const urg=((need>0?need:0)/(to.tgt[r]+1)+.2)*to.pri;
  for(const fr of frs){if(fr===to||(fr.lock[r]&&!rt))continue;const sur=fr.stock[r]-fr.tgt[r]*(rt?.6:1)-fr.reserved[r];if(sur<min(r))continue;
   const amt=Math.floor(Math.min(want,sur,cap/RI[r].w));if(amt<Math.min(r==='ammo'?20:4,want))continue;const sc=urg*amt*RI[r].w/(dist(e,fr)+dist(fr,to)+30)*(typeof LOG!=='undefined'&&!rt&&LOG.focus===r?2.5:1);if(sc>bs){bs=sc;best={k:'haul',st:'to',fr,to,r,amt}}}}
 if(best){best.fr.reserved[best.r]+=best.amt;best.to.inbound[best.r]+=best.amt}return best}
function pickSite(e,b){let best=null,bs=0;const pri=b?b.scavPri:'any',o=b||e;
 for(const s of sites){const left=siteLeft(s);if(left<.5)continue;const d=dist(s,o);if(d>170)continue;
  const val=pri==='any'?left:s.stock[pri]*RI[pri].w*3+left*.15;if(val<.5)continue;const sc=Math.min(val,15)/(d+25)/(1+s.claim*.7);if(sc>bs){bs=sc;best=s}}return best}
function endLoot(e){if(e===P)e.order={t:'hold',x:e.x,z:e.z,lv:e.lv};else e.order=null}
function lootOrder(e,o,Rr){Rr.chase=false;const s=o.s,nm=SITE[s.t].n;
 if(!o.st){if(siteLeft(s)<.5)o.st='next';else{Rr.g=s;e.status=`Looting: ${nm.toLowerCase()}`;if(at(e,s,1.8)){o.st='search';o.tm=4}}}
 if(o.st==='search'){o.tm-=DT*eff(e);e.status=`Searching the ${nm.toLowerCase()}`;if(o.tm<=0){const got=takeInto(e,s.stock,['meds','ammo','food','water','scrap']);siteUpdate(s);s.known=true;S.today.looted+=got;e.sk.scav+=.05;o.st='next'}}
 if(o.st==='next'){const q=e.oq||[];while(q.length&&siteLeft(q[0])<.5)q.shift();
  if(q.length&&wt(e.inv)<carryCap(e)*.85){e.order={t:'loot',s:q.shift()};return}
  e.oq=[];if(e.home&&e.home.cap&&wt(e.inv)>=1)o.st='home';else{endLoot(e);return}}
 if(o.st==='home'){Rr.g=e.home;e.status=`Bringing loot to ${e.home.name}`;if(dist(e,e.home)<brad(e.home)-1){deposit(e,e.home);endLoot(e)}}}
function colGoal(e){const b=e.home&&e.home.cap?e.home:null,o=e.order,Rr={g:null,chase:true,anc:b||P,leash:25,spm:1};
 if(o){switch(o.t){
  case'move':Rr.g=o;Rr.chase=false;if(at(e,o,1))e.order={t:'hold',x:o.x,z:o.z,lv:o.lv||0};e.status='Moving (order)';break;
  case'hold':if(!at(e,o,1.5))Rr.g=o;Rr.anc=o;Rr.leash=10;e.status='Holding position';break;
  case'attack':if(o.tg.dead)e.order={t:'hold',x:e.x,z:e.z,lv:e.lv};else{e.tgt=o.tg;if(dist(e,o.tg)>RNG*.8||!los(e,o.tg))Rr.g=o.tg}Rr.chase=false;e.status='Attacking';break;
  case'loot':lootOrder(e,o,Rr);break;
  case'goto':{Rr.g=o.b;Rr.chase=false;e.status=`Heading to ${o.b.name}${o.ammo?' for ammo':''}`;if(dist(e,o.b)<brad(o.b)-2){e.order=null;if(o.then)e.job=o.then;if(e.job==='follow'&&!o.back)e.job='idle'}break}}
  e.sleeping=false;return Rr}
 const job=e.job;
 if(job==='follow'||!b){e.sleeping=false;if(e===P)return Rr;const a=(e.slot||0)*2.4,r=2.6+Math.sqrt(e.slot||0)*1.35,gx=P.x+Math.cos(a)*r,gz=P.z+Math.sin(a)*r;
  if(Math.hypot(gx-e.x,gz-e.z)>1.2||e.lv!==P.lv)Rr.g={x:gx,z:gz,lv:P.lv};if(dist(e,P)>9)Rr.spm=1.45;Rr.anc=P;Rr.leash=14;e.status='Following '+(P.name==='You'?'you':first(P));return Rr}
 const threat=e.tgt&&dist(e,e.tgt)<10;
 const night=SLEEPT&&job!=='guard'&&!busyTrip(e),tired=e.ene<10&&!busyTrip(e);
 if(!threat&&(night||tired||(e.sleeping&&e.ene<95&&(SLEEPT||job==='guard')))){if(e.sleeping){Rr.chase=false;e.status=e.bed?'Asleep':'Asleep on the floor';return Rr}
  if(e.task)cancelTask(e);const p=bedPos(e,b);if(dist(e,p)>1.5){Rr.g=p;Rr.chase=false;e.status='Heading to bed';return Rr}
  e.sleeping=true;return Rr}
 e.sleeping=false;
 const st=STATION[job];
 if(st){Rr.chase=false;Rr.anc=b;const f=assignFac(e,b,st);
  if(!f){e.status=nBuilt(b,st)?`${FT[st].n} is full`:`No ${FT[st].n} here`;Rr.g=wgoal(e,b.x,b.z,5);return Rr}
  const p={x:f.x+Math.cos(e.id)*1.6,z:f.z+Math.sin(e.id)*1.6};if(dist(e,p)>1.2){Rr.g=p;e.status=`Walking to the ${FT[st].n}`}else work(e,b,job,DT);return Rr}
 const site=b.fac.find(f=>!f.built);
 const dmg=(job==='build'||job==='idle')&&!site?b.wall.findIndex(h=>h<wallMax(b)):-1;
 if(dmg>=0&&!threat){Rr.anc=b;Rr.chase=false;const a=(dmg+.5)/wallN(b)*6.283,r=brad(b)-1.2,p={x:b.x+Math.cos(a)*r,z:b.z+Math.sin(a)*r};
  if(dist(e,p)>1.4){Rr.g=p;e.status='Going to repair the wall';return Rr}
  const amt=Math.min(wallMax(b)-b.wall[dmg],DT*12*eff(e)),cost=amt/20;if(b.stock.scrap>=cost){b.stock.scrap-=cost;b.wall[dmg]+=amt;wallDirty=true;e.status='Repairing the wall'}else e.status='Repairs: out of scrap';return Rr}
 if(job==='build'||(job==='idle'&&site)){Rr.anc=b;if(!site){e.status='Nothing to build';Rr.g=wgoal(e,b.x,b.z,5);return Rr}
  Rr.chase=false;const p={x:site.x+Math.cos(e.id)*1.7,z:site.z+Math.sin(e.id)*1.7};if(dist(e,p)>1.2){Rr.g=p;e.status=`Going to build the ${FT[site.t].n}`;return Rr}
  if(site.paid<facCost(site)){const pay=Math.min(b.stock.scrap,facCost(site)-site.paid,DT*4);b.stock.scrap-=pay;site.paid+=pay;if(pay<=0){e.status=`Waiting for ${Math.ceil(facCost(site)-site.paid)} scrap`;return Rr}}
  const lim=FT[site.t].work*(site.paid/facCost(site));if(site.prog<lim){site.prog=Math.min(lim,site.prog+DT*eff(e)*(job==='build'?1:.6));e.status=`Building the ${FT[site.t].n}`;if(Math.random()<DT*2)facDirty=true}
  if(site.prog>=FT[site.t].work-1e-6){site.built=true;recap(b);facDirty=true;log(`The ${FT[site.t].n} at ${b.name} is finished.`,'#6fd36a')}return Rr}
 if(job==='guard'){Rr.g=wgoal(e,b.x,b.z,brad(b)-2);Rr.anc=b;Rr.leash=brad(b)+14;e.status=e.ammo>0?'Guarding':'Guarding, no ammo';return Rr}
 if(job==='scav'){Rr.chase=false;let t=e.task;
  if(t&&t.k!=='scav'){cancelTask(e);t=null}
  if(!t){if(wt(e.inv)>=1){Rr.g=b;e.status='Bringing loot home';if(dist(e,b)<brad(b)-1)deposit(e,b);return Rr}
   if(SLEEPT){Rr.g=wgoal(e,b.x,b.z,5);e.status='Waiting for daylight';return Rr}
   if(b.siege>2){Rr.g=wgoal(e,b.x,b.z,5);Rr.chase=true;e.status='Staying in: dead at the gates';return Rr}
   const s=pickSite(e,b);if(!s){e.status='No loot left in reach';Rr.g=wgoal(e,b.x,b.z,5);return Rr}s.claim++;e.task=t={k:'scav',st:'out',s}}
  if(e.hp<e.max*.35&&t.st==='out'){t.s.claim=Math.max(0,t.s.claim-1);t.st='back'}
  if(t.st==='out'){Rr.g=t.s;e.status=`Scavenging a ${BK[t.s.B.kind].n.toLowerCase()} (${SITE[t.s.t].n.toLowerCase()})`;if(at(e,t.s,1.8)){t.st='loot';t.tm=4}}
  else if(t.st==='loot'){t.tm-=DT*eff(e);e.status=`Searching the ${SITE[t.s.t].n.toLowerCase()}`;if(t.tm<=0){t.s.claim=Math.max(0,t.s.claim-1);
    const pri=b.scavPri,ord=pri==='any'?['meds','ammo','food','water','scrap']:[pri,'meds','ammo','food','water','scrap'];const got=takeInto(e,t.s.stock,ord);
    if(e.trait==='Hoarder')for(const r of RES)e.inv[r]=Math.floor(e.inv[r]*1.3);S.today.looted+=got;t.s.known=true;e.sk.scav+=.05;const nx=wt(e.inv)<carryCap(e)*.7&&nextRoom(t.s.B,t.s);if(nx){nx.claim++;t.s=nx;t.st='out'}else t.st='back'}}
  else{Rr.g=b;e.status='Carrying loot home';if(dist(e,b)<brad(b)-1){deposit(e,b);e.task=null}}
  return Rr}
 if(job==='haul'){Rr.chase=false;let t=e.task;
  if(t&&t.k!=='haul'){cancelTask(e);t=null}
  if(!t){if(SLEEPT){Rr.g=wgoal(e,b.x,b.z,5);e.status='Off shift';return Rr}
   if(b.siege>2&&dist(e,b)<brad(b)){Rr.g=wgoal(e,b.x,b.z,5);Rr.chase=true;e.status='Staying in: dead at the gates';return Rr}
   if(S.clock>(e.hT||0)){e.hT=S.clock+R(1.5,3);e.task=t=pickHaul(e)}
   if(!t){Rr.g=wgoal(e,b.x,b.z,6);e.status=e.route?`Supply line to ${e.route.to.name}: nothing spare to move`:'Waiting for supply orders';return Rr}}
  if(t.st==='to'){Rr.g=t.fr;e.status=`Picking up ${t.amt} ${t.r} at ${t.fr.name}`;
   if(dist(e,t.fr)<3){const a=Math.min(t.amt,Math.floor(t.fr.stock[t.r]));t.fr.reserved[t.r]-=t.amt;t.fr.stock[t.r]-=a;e.inv[t.r]+=a;t.got=a;t.st='go';if(a<=0){t.to.inbound[t.r]-=t.amt;e.task=null}}}
  else{Rr.g=t.to;e.status=`Hauling ${t.got} ${t.r} to ${t.to.name}`;
   if(dist(e,t.to)<3){const a=addStock(t.to,t.r,Math.min(t.got,e.inv[t.r]));e.inv[t.r]-=a;t.to.inbound[t.r]-=t.amt;S.today.hauled+=a*RI[t.r].w;e.task=null;if(e.inv[t.r]>0&&e.home)deposit(e,t.to)}}
  return Rr}
 Rr.g=wgoal(e,b.x,b.z,6);Rr.anc=b;e.status='Idle';return Rr}

