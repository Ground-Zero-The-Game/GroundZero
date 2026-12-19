'use strict';
// The shared action API. Player and NPC call the same ACT.do(w, actor, name, args).
// Returns {ok, reason, ongoing?}. No tool makes resources or teleports. Long actions finish in ACT.step.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.ACT=(()=>{
 const D=()=>BRAIN.DATA,W=()=>BRAIN.WORLD,P=()=>BRAIN.PERC;
 const no=r=>({ok:false,reason:r}),yes=(o)=>Object.assign({ok:true},o);
 const has=(e,k)=>(e.inv[k]||0)>0;
 const give=(e,k,n=1)=>{e.inv[k]=(e.inv[k]||0)+n};
 const take=(e,k,n=1)=>{e.inv[k]-=n;if(e.inv[k]<=0)delete e.inv[k]};
 const reach=(a,o)=>W().dist(a,o)<=D().reach;
 const clamp=(v)=>Math.max(0,Math.min(1,v));
 const find=(list,id)=>list.find(x=>x.id===id);
 const bestWeapon=e=>{const WP=BRAIN.WEAPONS||{};let b='fist';for(const k in e.inv)if(WP[k]&&WP[k].dmg>WP[b].dmg)b=k;return Object.assign({kind:b},WP[b])};
 const meleeOf=e=>{const WP=BRAIN.WEAPONS||{};let b=null;for(const k in e.inv)if(WP[k]&&WP[k].class==='melee'&&k!=='fist'&&(!b||WP[k].dmg>WP[b].dmg))b=k;return b?Object.assign({kind:b},WP[b]):null};
 const targetOf=(w,id)=>find(w.ents,id)||(w.zeds&&find(w.zeds,id));
 // tool table: pre(w,a,args)->null|reason ; done(w,a,args)->effects applied when the action finishes
 const T={
  go_to:{pre:(w,a,g)=>g.x===undefined?'no_target':null,start:(w,a,g)=>{a.move={x:g.x,z:g.z,run:!!g.run}},dur:0},
  pick_up:{pre:(w,a,g)=>{const it=find(w.items,g.item);if(!it)return'no_item';if(!reach(a,it))return'too_far';return null},
   done:(w,a,g)=>{const it=find(w.items,g.item);if(!it)return'gone';if(it.owner&&it.owner!==a.id){W().ev(w,'steal',a);W().metric(w,'theft',a.id);P().remember(a,w,'crime',{who:a.id,t:w.t})}
    give(a,it.kind,it.n);w.items.splice(w.items.indexOf(it),1)}},
  drop:{pre:(w,a,g)=>has(a,g.kind)?null:'no_item',done:(w,a,g)=>{take(a,g.kind);W().item(w,g.kind,a.x,a.z,1,null)}},
  eat:{pre:(w,a,g)=>{const d=D().items[g.kind];return d&&d.food&&has(a,g.kind)?null:'no_food'},done:(w,a,g)=>{take(a,g.kind);a.needs.hunger=clamp(a.needs.hunger-D().items[g.kind].food)}},
  drink:{pre:(w,a,g)=>{if(g.place){const p=find(w.places,g.place);if(!p||!p.offers.includes('drink'))return'no_water';return reach(a,p)?null:'too_far'}
    const d=D().items[g.kind];return d&&d.drink&&has(a,g.kind)?null:'no_water'},
   done:(w,a,g)=>{if(g.place)a.needs.thirst=clamp(a.needs.thirst-.6);else{take(a,g.kind);a.needs.thirst=clamp(a.needs.thirst-D().items[g.kind].drink)}}},
  rest:{pre:(w,a,g)=>{const p=find(w.places,g.place);if(!p)return'no_place';if(!(p.rect?W().sheltered(w,a)===p:reach(a,p)))return'too_far';if(a.needs.safety>.6)return'unsafe';return p.offers.includes(g.sleep?'sleep':'rest')||p.offers.includes('sleep')?null:'not_offered'},
   done:(w,a,g)=>{a.needs.sleep=clamp(a.needs.sleep-(g.sleep?.5:.1));a.hp=Math.min(1,a.hp+.05)}},
  loot:{pre:(w,a,g)=>{const o=find(w.ents,g.target);if(!o)return'no_target';if(o.alive)return'not_dead';return reach(a,o)?null:'too_far'},
   done:(w,a,g)=>{const o=find(w.ents,g.target);for(const k in o.inv){give(a,k,o.inv[k])}o.inv={};W().ev(w,'loot_body',a,o)}},
  talk:{pre:(w,a,g)=>{const o=find(w.ents,g.target);if(!o||!o.alive)return'no_target';return W().dist(a,o)<=D().talkR?null:'too_far'},
   done:(w,a,g)=>{const o=find(w.ents,g.target);W().noise(w,a.x,a.z,'voice',a);W().metric(w,'talk',a.id);{const met=a.rel[o.id];SAY(w,a,P().armed(o)?'greet_stranger_armed':met?'small_talk':'greet',o);SAY(w,o,'greet',a);if(a.mem.length>3&&w.rng()<.5)SAY(w,a,w.rng()<.5?'gossip_help':'share_location',o)}
    // share what I know (hearsay, tagged with source); both feel less alone; trust moves by first impression + reciprocity
    for(const m of a.mem.slice(-6))if(m.type==='item'||m.type==='place')P().remember(o,w,m.type,Object.assign({},m,{src:a.id,id:m.id}));
    for(const m of o.mem.slice(-6))if(m.type==='item'||m.type==='place')P().remember(a,w,m.type,Object.assign({},m,{src:o.id,id:m.id}));
    const rel=(x,y)=>x.rel[y.id]||(x.rel[y.id]={trust:.3,fear:0,debt:0});
    const A=a.traits.A,s=1+(A-.5);rel(a,o).trust=clamp(rel(a,o).trust+.05*s);rel(o,a).trust=clamp(rel(o,a).trust+.05*(1+(o.traits.A-.5)));
    for(const x of[a,o])x.needs.belonging=clamp(x.needs.belonging-.25)}},
  trade:{pre:(w,a,g)=>{const o=find(w.ents,g.target);if(!o||!o.alive)return'no_target';if(W().dist(a,o)>D().talkR)return'too_far';if(!has(a,g.give)||!has(o,g.want))return'no_item';
    const r=a.rel[o.id]||{trust:.3};const orel=o.rel[a.id]||{trust:.3};const need=o.needs.hunger>.7&&D().items[g.want].food?.9:.35;return orel.trust>=need?null:'refused'},
   done:(w,a,g)=>{const o=find(w.ents,g.target);if(!has(a,g.give)||!has(o,g.want))return'gone';take(a,g.give);give(o,g.give);take(o,g.want);give(a,g.want);
    for(const[x,y]of[[a,o],[o,a]]){const r=x.rel[y.id]||(x.rel[y.id]={trust:.3,fear:0,debt:0});r.trust=clamp(r.trust+.1)}W().metric(w,'trade',a.id);w.metrics.trades++;SAY(w,a,'trade_accept',o);SAY(w,o,'trade_accept',a);W().ev(w,'trade',a,o,{give:g.give,want:g.want})}},
  team_up:{pre:(w,a,g)=>{const o=find(w.ents,g.target);if(!o||!o.alive)return'no_target';if(W().dist(a,o)>D().talkR)return'too_far';const r=o.rel[a.id];return r&&r.trust>=.6?null:'refused'},
   done:(w,a,g)=>{const o=find(w.ents,g.target);const id=a.grp||o.grp||('g'+a.id);a.grp=o.grp=id;(w.groups[id]=w.groups[id]||{id,members:[]});for(const x of[a,o])if(!w.groups[id].members.includes(x.id))w.groups[id].members.push(x.id);W().metric(w,'group',a.id);W().ev(w,'group',a,o,{grp:id});{const G=w.groups[id];G.leader=G.members.map(i=>w.ents.find(x=>x.id===i)).filter(x=>x&&x.alive).sort((x,y)=>y.traits.Ld-x.traits.Ld)[0].id}SAY(w,a,'invite_group',o);SAY(w,o,'accept_group',a);feel(a,'joy',.3);feel(o,'joy',.3)}},
  attack:{pre:(w,a,g)=>{const o=targetOf(w,g.target);if(!o||!o.alive)return'no_target';return W().dist(a,o)<=bestWeapon(a).range?null:'too_far'},
   done:(w,a,g)=>{const o=targetOf(w,g.target);if(!o||!o.alive)return'gone';const wp=bestWeapon(a),d=W().dist(a,o);
    W().noise(w,a.x,a.z,wp.noise,a);if(w.fx)w.fx.push({x1:a.x,z1:a.z,x2:o.x,z2:o.z,t:w.t});
    if(w.rng()>(wp.acc+(a.inCover?BRAIN.STANCE.cover.accBonus:0))*(1-.5*d/wp.range))return'miss';
    const dmg=wp.dmg*(.8+.4*w.rng());o.hp-=dmg;o.lastHitBy=a.zed?'zed':'person';
    if(o.zed){if(o.hp<=0){o.alive=false;W().ev(w,'zed_killed',a,o);w.metrics.zedKills=(w.metrics.zedKills||0)+1}else if(o.state!=='chase'){o.last={x:a.x,z:a.z};o.state='search';o.age=0}return}
    const r=o.rel[a.id]||(o.rel[a.id]={trust:.3,fear:0,debt:0});r.trust=0;r.fear=Math.min(1,r.fear+.4);o.needs.safety=1;P().remember(o,w,'attacker',{who:a.id,t:w.t,id:'att'+a.id});
    feel(o,'fear',.5*(.5+o.traits.N));feel(o,'anger',.5*(1-.5*o.traits.A));SAY(w,a,'attack_cry',o);SAY(w,o,o.hp<.3?'plead_for_life':'hurt',a);if(o.hp<=0)SAY(w,a,'gloat_kill',o);
    for(const x of W().near(w,a.x,a.z,18,w.ents))if(x!==a&&x!==o)feel(x,'fear',.2*(.5+x.traits.N));W().metric(w,'fight',a.id);W().ev(w,'attack',a,o)}},
  flee:{pre:(w,a,g)=>g.x===undefined?'no_target':null,start:(w,a,g)=>{a.move={x:g.x,z:g.z,run:true};SAY(w,a,'flee_scream',null)},dur:0},
  treat:{pre:(w,a,g)=>{const o=find(w.ents,g.target||a.id);if(!o||!o.alive)return'no_target';if(!has(a,'bandage'))return'no_item';return W().dist(a,o)<=D().reach?null:'too_far'},
   done:(w,a,g)=>{const o=find(w.ents,g.target||a.id);take(a,'bandage');o.hp=Math.min(1,o.hp+D().items.bandage.heal)}},
  wear:{pre:(w,a,g)=>{const d=D().items[g.kind];if(!d||!d.warmth)return'not_clothing';if(!has(a,g.kind))return'no_item';return a.worn.includes(g.kind)?'already_worn':null},done:(w,a,g)=>{take(a,g.kind);a.worn.push(g.kind)}},
  take_off:{pre:(w,a,g)=>a.worn.includes(g.kind)?null:'not_worn',done:(w,a,g)=>{a.worn.splice(a.worn.indexOf(g.kind),1);give(a,g.kind)}},
  light_fire:{pre:(w,a,g)=>{if(!has(a,'wood'))return'no_fuel';if(w.rain&&!W().sheltered(w,a))return'too_wet';return W().fireNear(w,a)?'fire_here':null},
   done:(w,a,g)=>{take(a,'wood');const p=W().place(w,'fire',a.x,a.z);p.fuel=D().temp.fireBurn;W().metric(w,'fire',a.id);W().ev(w,'fire',a);SAY(w,a,'light_fire',null)}},
  // search a building: stand at its door, takes time and makes noise; yields what is left in its stock. Once per building (it stays empty).
  search:{pre:(w,a,g)=>{const p=find(w.places,g.place);if(!p||!p.rect)return'no_building';if(Math.hypot(a.x-p.door.x,a.z-p.door.z)>D().reach+1)return'too_far';return p.stock&&p.stock.length?null:'empty'},
   done:(w,a,g)=>{const p=find(w.places,g.place);const take1=p.stock.splice(0,3);for(const s of take1)give(a,s.kind,s.n);p.searched=true;W().noise(w,a.x,a.z,'search',a);w.metrics.searches++;W().metric(w,'search',a.id);W().ev(w,'search',a,null,{place:p.kind,got:take1.length});if(take1.length)SAY(w,a,'find_loot',null);
    P().remember(a,w,'place',{kind:p.kind,x:p.x,z:p.z,id:p.id,offers:p.offers,door:p.door,bld:true,left:p.stock.length})}},
  forage:{pre:(w,a,g)=>{const p=find(w.places,g.place);if(!p||!p.offers.includes('forage'))return'no_site';if(!reach(a,p))return'too_far';return p.food>0?null:'barren'},
   done:(w,a,g)=>{const p=find(w.places,g.place);if(p.food<=0)return'gone';p.food--;give(a,'berries',1);if(p.food<D().forage.yield&&!(p.next>w.t))p.next=w.t+D().forage.regrowHours*3600;w.metrics.forages=(w.metrics.forages||0)+1}},
  open_container:{pre:(w,a,g)=>{const p=find(w.places,g.place);if(!p||!p.rect)return'no_building';const c=W().containers(p)[g.c];if(!c)return'no_container';if(Math.hypot(a.x-c.x,a.z-c.z)>2.4)return'too_far';return(p.stock||[]).some(s=>s.c===g.c)?null:'empty'},
   done:(w,a,g)=>{const p=find(w.places,g.place);const rows=p.stock.filter(s=>s.c===g.c);p.stock=p.stock.filter(s=>s.c!==g.c);let n=0;for(const s of rows){give(a,s.kind,s.n);n+=s.n}w.metrics.sqLoot=(w.metrics.sqLoot||0)+n;W().noise(w,a.x,a.z,'search',a);W().ev(w,'loot_container',a,null,{place:p.kind,items:n})}},
  barricade:{pre:(w,a,g)=>{const p=find(w.places,g.place);if(!p||!p.rect)return'no_building';const o=W().openings(p)[g.i];if(!o)return'no_opening';if(!has(a,'wood'))return'no_wood';return Math.hypot(a.x-o.x,a.z-o.z)<=2.6?null:'too_far'},
   done:(w,a,g)=>{const p=find(w.places,g.place);if(!has(a,'wood'))return'no_wood';take(a,'wood');p.barr=p.barr||[];p.barr[g.i]=Math.min(D().barricade.max,(p.barr[g.i]||0)+D().barricade.hp);w.barrBld=w.barrBld||[];if(!w.barrBld.includes(p))w.barrBld.push(p);w.metrics.barricades=(w.metrics.barricades||0)+1;W().noise(w,a.x,a.z,'door',a);W().ev(w,'barricade',a,null,{place:p.kind,opening:g.i})}},
  takedown:{pre:(w,a,g)=>{const z=w.zeds&&find(w.zeds,g.target);if(!z||!z.alive)return'no_target';if(!meleeOf(a))return'no_melee';return W().dist(a,z)<=2.3?null:'too_far'},
   done:(w,a,g)=>{const z=find(w.zeds,g.target);if(!z||!z.alive)return'gone';const m=meleeOf(a);let d=Math.atan2(a.z-z.z,a.x-z.x)-(z.face||0);d=Math.abs(((d+Math.PI*3)%(Math.PI*2))-Math.PI);
    const behind=d>BRAIN.STANCE.stealth.takedownBehindAngle&&z.state!=='chase';   // from behind and unaware: one quiet strike
    if(behind){z.hp=0;z.alive=false;W().noise(w,a.x,a.z,'melee_quiet',a);w.metrics.takedowns=(w.metrics.takedowns||0)+1;w.metrics.zedKills=(w.metrics.zedKills||0)+1;W().ev(w,'takedown',a,z)}
    else{z.hp-=m.dmg;W().noise(w,a.x,a.z,'melee',a);z.state='chase';z.target=a;z.last={x:a.x,z:a.z};W().ev(w,'takedown_struggle',a,z);if(z.hp<=0){z.alive=false;w.metrics.zedKills=(w.metrics.zedKills||0)+1}}}},
  // give: hand an item to someone nearby, free. Builds trust and a debt of gratitude (the seed of reciprocity and groups).
  give:{pre:(w,a,g)=>{const o=find(w.ents,g.target);if(!o||!o.alive)return'no_target';if(!has(a,g.kind))return'no_item';return W().dist(a,o)<=D().talkR?null:'too_far'},
   done:(w,a,g)=>{const o=find(w.ents,g.target);if(!has(a,g.kind))return'gone';take(a,g.kind);give(o,g.kind);
    const r=o.rel[a.id]||(o.rel[a.id]={trust:.3,fear:0,debt:0});r.trust=clamp(r.trust+.25);r.debt=clamp(r.debt+.3);
    const s=a.rel[o.id]||(a.rel[o.id]={trust:.3,fear:0,debt:0});s.trust=clamp(s.trust+.05);W().metric(w,'share',a.id);w.metrics.shares++;feel(o,'joy',.4);feel(o,'fear',-.2);SAY(w,a,D().items[g.kind].drink?'offer_water':'offer_food',o);SAY(w,o,'thank',a);W().ev(w,'give',a,o,{kind:g.kind});P().remember(o,w,'helped',{who:a.id,t:w.t,id:'help'+a.id})}},
  // registered but not built yet (honest failures show in metrics)
  open_door:{pre:()=>'not_built'},build:{pre:()=>'not_built'},repair:{pre:()=>'not_built'},claim_base:{pre:()=>'not_built'},join_group:{pre:()=>'not_built'}
 };
 const SAY=(w,e,sit,t,h)=>BRAIN.TALK&&BRAIN.TALK.say(w,e,sit,t,h);
 const feel=(e,k,d)=>{e.emo[k]=Math.max(0,Math.min(1,e.emo[k]+d))};
 const api={
  tools:Object.keys(T),
  can(w,a,name,g={}){const t=T[name];if(!t)return no('unknown_tool');if(!a.alive)return no('dead');const r=t.pre(w,a,g);return r?no(r):yes()},
  do(w,a,name,g={}){
   const m=w.metrics,c=api.can(w,a,name,g);
   if(!c.ok){m.fails[name+':'+c.reason]=(m.fails[name+':'+c.reason]||0)+1;if(c.reason==='refused'){const o=find(w.ents,g.target);if(o)SAY(w,o,name==='team_up'?'decline_group':'trade_decline',a)}else if(c.reason==='empty'&&name==='search')SAY(w,a,'empty_building',null);return c}
   const t=T[name];m.acts[name]=(m.acts[name]||0)+1;{const o=g.target&&find(w.ents,g.target);if(o){if(name==='trade')SAY(w,a,D().items[g.want]&&D().items[g.want].drink?'ask_water':'ask_food',o);else if(name==='attack'&&a.ctrl!=='player'&&!(a.rel[o.id]&&a.rel[o.id].asked)){(a.rel[o.id]=a.rel[o.id]||{trust:.3,fear:0,debt:0}).asked=1;SAY(w,a,Object.keys(o.inv).length?'demand_loot':'threaten',o)}}}
   if(t.start){t.start(w,a,g);a.act={name,g,left:0,moving:true};return yes({ongoing:true})}
   a.act={name,g,left:name==='attack'?bestWeapon(a).rate:(D().durations[name]||2)};return yes({ongoing:true})},
  // advance the current action; call every tick
  step(w,a,dt){
   const x=a.act;if(!x)return;
   if(x.moving){ if(!a.move)a.act=null; return }
   x.left-=dt;if(x.left>0)return;
   a.act=null;const t=T[x.name];const r=t.pre(w,a,x.g);   // re-check: the world may have changed
   if(r){const k=x.name+':'+r;w.metrics.fails[k]=(w.metrics.fails[k]||0)+1;return}
   t.done(w,a,x.g)},
  weapon:bestWeapon,melee:meleeOf
 };
 return api})();
