'use strict';
// Placeholder utility mind (C0): scores a few options from needs, traits and memory, calls ACT tools.
// Real scoring (C1/C2) replaces `options`; the contract (think -> ACT.do) stays.
globalThis.BRAIN=globalThis.BRAIN||{};
const SAY=(w,e,sit,t,h)=>BRAIN.TALK&&BRAIN.TALK.say(w,e,sit,t,h);
BRAIN.MIND={
 urgency(e,k){const n=e.needs[k];return n*n}, // squared: ignorable when low, overriding when high
 options(w,e,pc){
  const D=BRAIN.DATA,W=BRAIN.WORLD,A=BRAIN.ACT,P=BRAIN.PERC,out=[],N=e.needs,tr=e.traits;
  const nearest=(list)=>{let b=null,d=1e9;for(const o of list){const k=W.dist(e,o);if(k<d){d=k;b=o}}return b};
  const add=(score,name,args,why)=>out.push({score,name,args,why});
  // hunger
  const uH=BRAIN.MIND.urgency(e,'hunger'),uT=BRAIN.MIND.urgency(e,'thirst'),uS=BRAIN.MIND.urgency(e,'sleep');
  for(const k in e.inv){const d=D.items[k];if(d.food)add(uH*1.2,'eat',{kind:k},'hungry');if(d.drink)add(uT*1.2,'drink',{kind:k},'thirsty');if(d.heal&&e.hp<.7)add((1-e.hp)*1.5,'treat',{},'hurt')}
  const wellMem=(type,kind)=>P.recall(e,type,m=>m.kind===kind||(kind==='food'&&D.items[m.kind]&&D.items[m.kind].food)||(kind==='drink'&&D.items[m.kind]&&D.items[m.kind].drink));
  const seekItem=(kind,u,why)=>{const m=nearest(wellMem('item',kind).filter(x=>w.items.some(i=>i.id===x.id)||true));if(m){const it=w.items.find(i=>i.id===m.id);if(it){const near=W.dist(e,it)<D.reach;add(u*(1-Math.min(.5,W.dist(e,it)/200)),near?'pick_up':'go_to',near?{item:it.id}:{x:it.x,z:it.z},why)}else P.recall(e,'item').forEach(r=>{if(r.id===m.id)r.gone=true})}};
  const seekItem2=(pred,u,why)=>{const m=nearest(P.recall(e,'item',pred).map(x=>w.items.find(i=>i.id===x.id)).filter(Boolean));if(m){const near=W.dist(e,m)<D.reach;add(u*(1-Math.min(.5,W.dist(e,m)/200)),near?'pick_up':'go_to',near?{item:m.id}:{x:m.x,z:m.z},why)}};
  seekItem('food',uH,'find food');seekItem('drink',uT,'find water');
  const wells=P.recall(e,'place',m=>m.offers&&m.offers.includes('drink')).map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean),well=nearest(wells);
  if(well){const near=W.dist(e,well)<D.reach;add(uT*1.1,near?'drink':'go_to',near?{place:well.id}:{x:well.x,z:well.z},'to the well')}
  {const sites=P.recall(e,'place',m=>m.offers&&m.offers.includes('forage')).map(m=>w.places.find(p=>p.id===m.id)).filter(p=>p&&p.food>0),site=nearest(sites);
   if(site){const near=W.dist(e,site)<D.reach;add(uH*.95*(1-Math.min(.5,W.dist(e,site)/250)),near?'forage':'go_to',near?{place:site.id}:{x:site.x,z:site.z},'forage')}}
  // sleep: bed if known, else wherever safe (rest on ground not allowed: needs a place)
  const beds=P.recall(e,'place',m=>m.offers&&m.offers.includes('sleep')).map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean),bed=nearest(beds);
  if(bed){const near=W.dist(e,bed)<D.reach;add(uS*1.1,near?'rest':'go_to',near?{place:bed.id,sleep:true}:{x:bed.x,z:bed.z},'sleepy')}
  // temperature: cold -> put clothes on, get inside, light/seek a fire. hot -> take clothes off, get in the shade/house.
  {const T=D.temp,cold=e.temp<T.comfy-T.band,hot=e.temp>T.comfy+T.band,u=BRAIN.MIND.urgency(e,'temp')*1.3+(e.wet>.3&&e.temp<.5?e.wet*.15:0);
   if(cold||e.wet>.3){
    for(const k in e.inv)if(D.items[k].warmth&&!e.worn.includes(k))add(u*1.1,'wear',{kind:k},'cold: dress');
    if(e.inv.wood)add(u*.9,'light_fire',{},'cold: light fire');
    const fires=wellMem('place','fire').map(m=>w.places.find(p=>p.id===m.id)).filter(p=>p&&p.lit),fr=nearest(fires);
    if(fr&&W.dist(e,fr)>D.temp.fireR*.6)add(u,'go_to',{x:fr.x,z:fr.z},'cold: to fire');
    if(!W.sheltered(w,e)){const hs=nearest(P.recall(e,'place',m=>m.offers&&m.offers.includes('shelter')).map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean));if(hs)add(u*(w.rain?1.2:.8),'go_to',{x:hs.x,z:hs.z},'cold/wet: shelter')}
    seekItem2(m=>D.items[m.kind]&&(D.items[m.kind].warmth||D.items[m.kind].fuel),u*.7,'cold: find clothes/wood')}
   if(hot){for(const k of e.worn)add(u*1.1,'take_off',{kind:k},'hot: undress');
    if(!W.sheltered(w,e)){const hs=nearest(P.recall(e,'place',m=>m.offers&&m.offers.includes('shelter')).map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean));if(hs)add(u*.7,'go_to',{x:hs.x,z:hs.z},'hot: shade')}}
   if(w.rain&&!W.sheltered(w,e)){const hs=nearest(P.recall(e,'place',m=>m.offers&&m.offers.includes('shelter')).map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean));if(hs)add(.12+tr.N*.1,'go_to',{x:hs.x,z:hs.z},'rain: shelter')}}
  // social: talk to a person nearby (belonging). Helpers do it more.
  const ppl=pc.people.filter(p=>W.dist(e,p)<D.talkR&&p.ref.alive);const pp=nearest(ppl.map(p=>p.ref));
  const uB=BRAIN.MIND.urgency(e,'belonging')*(.6+.8*tr.E)*(.6+.8*tr.A);
  if(pp)add(uB,'talk',{target:pp.id},'lonely');
  else{const seen=P.recall(e,'person');}
  // share: a kind person with spare food or water gives it to someone who visibly needs it (not if they'd go short themselves)
  if(pp){const pcp=ppl.find(p=>p.ref===pp);for(const k in e.inv){const d=D.items[k],spare=e.inv[k]>1||(d.food?e.needs.hunger<.3:e.needs.thirst<.3);
    if(spare&&pcp&&((d.food&&pcp.hungry)||(d.drink&&pcp.thirsty)))add((.2+.6*tr.A)*(.5+.5*tr.C)*(pcp.hp<.5?1.2:1)*(1-.6*tr.Gr)*(e.grp&&pp.grp===e.grp?1+.5*tr.L:1),'give',{target:pp.id,kind:k},'share with the needy')}}
  // trade: hungry and know someone with food? ask (needs trust)
  if(pp&&uH>.25){for(const k in pp.inv)if(D.items[k].food){const give=Object.keys(e.inv).find(g=>!D.items[g].food&&!D.items[g].drink);if(give)add(uH*.9,'trade',{target:pp.id,give,want:k},'swap for food')}}
  // team up with trusted person
  if(pp&&!e.grp&&(e.rel[pp.id]||{trust:0}).trust>=.6)add(.1*tr.A+.1*tr.E+.12*tr.L+.05*tr.Ld,'team_up',{target:pp.id},'band together');
  // predators / low-A opportunists: steal or attack an armed-less neighbour when desperate
  if(pp&&tr.A<.3&&(uH>.4||uT>.4)&&!P.armed(pp))if(e.arch==='predator'||uH>.7)add((uH*(1.3-tr.A)*(1-tr.C*.5)*(1.25-.6*tr.H)*(.6+.8*tr.R)*(1-.4*tr.Pa))+tr.J*.15*(Object.keys(pp.inv).some(k=>D.items[k].food)?1:0),'attack',{target:pp.id},'desperate/predatory');
  // threat response: safe up -> flee from the person who hurt me
  const hurt=P.recall(e,'attacker',m=>w.t-m.t<120+3000*tr.G)[0];
  if(hurt){const a=w.ents.find(x=>x.id===hurt.who);if(a&&a.alive&&W.dist(a,e)<30){const dx=e.x-a.x,dz=e.z-a.z,l=Math.hypot(dx,dz)||1;add((N.safety*(.5+tr.N)+e.emo.fear*.6)*(1.3-tr.R),'flee',{x:e.x+dx/l*30,z:e.z+dz/l*30},'run')}}
  // revenge: someone who hurt me is near and I am angry (grudge decides how long it lasts)
  if(pp){const g=P.recall(e,'attacker',m=>m.who===pp.id&&w.t-m.t<300+6000*tr.G)[0];if(g&&e.emo.anger>.15){add(e.emo.anger*(.4+tr.G)*(.5+tr.R),'attack',{target:pp.id},'revenge');SAY(w,e,'hold_grudge',pp)}}
  // zombies: run from any I can see (bolder people wait longer; fear raises it)
  if(pc.zeds.length){let zn=null,zd=1e9;for(const z of pc.zeds){const d=W.dist(e,z);if(d<zd){zd=d;zn=z}}if(zn&&zd<22){const dx=e.x-zn.x,dz=e.z-zn.z,l=Math.hypot(dx,dz)||1;e.emo.fear=Math.min(1,e.emo.fear+.05);add((1.1-.5*tr.R)*(1-zd/26)+e.emo.fear*.3,'flee',{x:e.x+dx/l*40,z:e.z+dz/l*40},'zombie!')}}
  // loot the dead nearby
  for(const o of W.near(w,e.x,e.z,D.reach*2,w.ents))if(!o.alive&&Object.keys(o.inv).length)add(.2+uH*.5,'loot',{target:o.id},'loot body');
  // search buildings I have seen and not emptied. Kind hints what is inside (grocery: food, pharmacy: bandages...). Need makes it urgent; otherwise curiosity.
  {const hint={grocery:Math.max(uH,uT),pharmacy:e.hp<.7?1-e.hp:.1,hardware:Math.max(0,(.5-e.temp)*2),gunshop:tr.A<.4?.3:.1,house:.5*Math.max(uH,uT)+.1};
   for(const m of P.recall(e,'place',m=>m.bld&&!m.searched&&m.left!==0)){const p=w.places.find(q=>q.id===m.id);if(!p||!p.stock||!p.stock.length)continue;const d=W.dist(e,p.door),near=Math.hypot(e.x-p.door.x,e.z-p.door.z)<D.reach+.5;
    const sc=((hint[p.kind]||.1)+.05+.1*tr.Cu)*(1-Math.min(.6,d/400))*(.7+.6*tr.R);add(sc,near?'search':'go_to',near?{place:p.id}:{x:p.door.x,z:p.door.z},'search building')}}
  // idle-with-life: never stand still. Explore (finds things) or sit by a fire.
  const fire=nearest(wellMem('place','fire').map(m=>w.places.find(p=>p.id===m.id)).filter(Boolean));
  if(fire&&W.dist(e,fire)<D.reach)add(.05+.05*(1-tr.O),'rest',{place:fire.id},'sit by fire');
  else if(fire)add(.04*(1-tr.O),'go_to',{x:fire.x,z:fire.z},'to fire');
  add(.02+.09*tr.Cu*(1-e.emo.fear),'go_to',{x:e.x+(w.rng()-.5)*60,z:e.z+(w.rng()-.5)*60},'explore');
  return out},
 think(w,e){
  const D=BRAIN.DATA,pc=BRAIN.PERC.sense(w,e);w.metrics.thinks++;
  if(pc.heard.some(h=>h.kind==='shot'||h.kind==='fight'))e.needs.safety=Math.max(e.needs.safety,.5*(.5+e.traits.N));
  e.needs.safety=Math.max(0,e.needs.safety-.02);
  if(e.rng()<.008){const N=e.needs,sit=N.hunger>.55?'hungry_mutter':N.thirst>.55?'thirsty_mutter':e.temp<.32?'cold_mutter':e.temp>.68?'hot_mutter':N.sleep>.6?'tired_mutter':w.rain&&!BRAIN.WORLD.sheltered(w,e)?'rain_complain':N.belonging>.7?'lonely':null;if(sit)SAY(w,e,sit,null)}
  if(pc.heard.some(h=>h.kind==='shot')&&e.rng()<.3)SAY(w,e,'hear_gunshot',null);
  const opts=BRAIN.MIND.options(w,e,pc);
  // commit: keep current goal for a minimum time unless something is much more urgent
  const cur=e.goal;
  const tr=e.traits,imp=.15+.4*e.stress*(1-tr.Pa);for(const o of opts)o.score*=(1-imp/2+imp*e.rng())*(cur&&cur.name===o.name&&cur.why===o.why?1.15:1);
  opts.sort((a,b)=>b.score-a.score);
  const committed=cur&&w.t<cur.until&&(e.act||e.move);
  for(const o of opts){
   if(committed&&o.score<cur.score*2.5)return;   // keep doing the current thing unless something is much more urgent
   const r=BRAIN.ACT.can(w,e,o.name,o.args);if(!r.ok){BRAIN.MIND.fail(w,e,o,r.reason);continue}
   BRAIN.ACT.do(w,e,o.name,o.args);e.goal={name:o.name,why:o.why,score:o.score,until:w.t+D.commit*(.5+tr.Pa)};return}
 },
 fail(w,e,o,reason){ if(reason==='refused')BRAIN.PERC.remember(e,w,'refused',{who:o.args.target,t:w.t,id:'ref'+o.args.target}) }
};
