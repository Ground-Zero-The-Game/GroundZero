'use strict';
/* ================= voice and typed orders ================= */
const norm=t=>' '+String(t).toLowerCase().replace(/[’']/g,'').replace(/[^a-z0-9 ]+/g,' ').replace(/\s+/g,' ').trim()+' ';
const has=(s,re)=>re.test(s);
function findBase(s){if(!s)return null;let best=null,bl=0;for(const b of bases){const n=norm(b.name).trim();if(s.includes(' '+n+' ')&&n.length>bl){best=b;bl=n.length}}if(best)return best;
 for(const b of bases){const n=norm(b.name).trim();if(n.startsWith('fob ')){const k=n.slice(4);if([' f o b ',' fab ',' fob ',' forward base ',' forward operating base ',' outpost '].some(p=>s.includes(p+k+' ')))return b}}
 if(/ (home base|home|hq|headquarters|main base|the fort|fort|base|the base|camp) /.test(s))return homeBase();return null}
const RESW={food:/ (food|grub|rations|meals?|cans) /,water:/ (water|h2o|drinks?) /,scrap:/ (scrap|materials|parts|metal) /,ammo:/ (ammo|bullets|rounds|ammunition|mags?) /,meds:/ (meds|medicine|medkits?|bandages|pills|medical) /};
const resOf=s=>RES.find(r=>RESW[r].test(s))||null;
const SITEW={apartment:/ (apartment|apartments|apartment block|flats|tower block) /,grocery:/ (grocery|groceries|supermarket|store|market) /,pharmacy:/ (pharmacy|drugstore|drug store|clinic) /,gunshop:/ (gun ?shop|gun store|gunshop|armory) /,hardware:/ (hardware) /,warehouse:/ (warehouse|warehouses) /};
const LINES={follow:['On you.','Right behind you.','Got your six.',"Let's roll."],guard:['Holding down {b}.','{b} is covered.',"Nobody's getting into {b}."],hold:['Holding here.','Not moving.','Locked down.'],
 haul:['Running supplies, {fr} to {to}.','On the supply run to {to}.','Copy. Logistics to {to}.'],scav:['Heading out to scavenge.','Going looting.',"I'll bring back what I find."],loot:["Hitting the {t}.","On my way to the {t}.","I'll clear out that {t}."],
 job:['On it.','Copy that.','You got it.'],goto:['Heading to {b}.','Moving to {b}.','On my way to {b}.'],ammo:['Grabbing ammo at {b}.','Restocking at {b}.'],attack:['Engaging!','Lighting them up.','Going loud.'],
 back:['Back to it.','As you were.','Back to work.'],team:['Team {tm}, copy.','Joining Team {tm}.'],none:['No targets near me.'],rest:['Taking five.','Resting up.']};
const say=(k,v)=>pick(LINES[k]).replace(/\{(\w+)\}/g,(_,x)=>v[x]||'');
const VOICES=['buttery','airy','glassy','rounded'];
let TTS=null,DICT=null,fromVoice=false;
function speakReply(text,who){if(!TTS||!SET.voice||!fromVoice)return;TTS.speak(text,{voice:VOICES[(who?who.id:0)%4],rate:1.1}).catch(()=>{})}
function reply(who,txt,label){const nm=label||first(who[0]);log(`${nm}: “${txt}”`,'#9fe08f',true);speakReply(txt,who[0])}
function subjects(s){const col=COL.filter(e=>e!==P);let who=[],label='';
 const tm=s.match(/ (?:team|squad|group|fireteam) (alpha|bravo|charlie|delta) /);
 for(const e of col){const n=first(e).toLowerCase();if(n!=='you'&&(s.includes(' '+n+' ')||s.includes(' '+n+'s ')))who.push(e)}
 // a name can belong to several people: take crew first, then whoever is nearest
 const byName={};for(const e of who){const n=first(e);(byName[n]=byName[n]||[]).push(e)}
 who=Object.values(byName).map(g=>g.sort((a,b)=>((b.crew?1:0)-(a.crew?1:0))||dist(a,P)-dist(b,P))[0]);
 const assignTeam=!!tm&&/ (youre|you are|yall are|you guys are|your on|ur|are now|is now|join|joins|joining|be|make (him|her|them)|put (him|her|them) on|now on) (team|squad|group|fireteam) /.test(s);
 if(tm&&!assignTeam){who=who.concat(col.filter(e=>e.team===tm[1]));label='Team '+tm[1][0].toUpperCase()+tm[1].slice(1)}
 else if(/ (everyone|everybody|all of you|all hands|yall|ya ll|whole colony|all units) /.test(s)){who=col;label='Everyone'}
 else if(!who.length&&/ (crew|squad|boys|fellas|homies|my guys|team) /.test(s)){who=col.filter(e=>e.crew);label='Crew'}
 if(!who.length){const sl=sel.filter(e=>e!==P);who=(S.mode==='rts'&&sl.length)?sl:col.filter(e=>e.crew);if(!label)label='Crew'}
 who=[...new Set(who)];return{who,label:who.length>1?label||'Squad':'',tm,assignTeam}}
function clearFor(e){cancelTask(e);e.order=null;e.facRef=null;e.oq=[];e.sleeping=false;e.route=null}
function runCommand(text){const s=norm(text);if(s.trim().length<2)return null;log('You: “'+text.trim()+'”','#d8d2c2');
 const{who,label,tm,assignTeam}=subjects(s);const b=findBase(s);
 if(/ (switch to|take control of|play as|let me be|lemme be|i wanna be|swap to|jump into|jump in as|become) /.test(s)){const n=who[0];if(n&&n!==P){possess(n);if(S.mode==='rts')toggleMode();log(`You are now ${n.name}.`,'#6fd36a');return'control'}}
 if(/ rename /.test(s)){const m=s.match(/ rename (.+?) (?:to|as) (.+) $/);const rb=m&&findBase(' '+m[1]+' ');if(rb){rb.name=m[2].trim().replace(/\b\w/g,c=>c.toUpperCase());log(`Renamed to ${rb.name}.`,'#6fd36a');return'rename'}}
 if(!who.length){log('Nobody to give that order to yet. Recruit survivors first.');return null}
 if(assignTeam){const t=tm[1];who.forEach(e=>e.team=t);reply(who,say('team',{tm:t[0].toUpperCase()+t.slice(1)}),label);return'team'}
 const r=resOf(s);
 // logistics: "supply runs from home base to FOB Alpha"
 if(has(s,/ (logistic|logistics|supply run|supply runs|supplies run|run supplies|haul|hauling|ferry|deliver|delivery|deliveries|transport|supply line|move supplies|convoy|courier) /)){
  const m=s.match(/ from (.+?) (?:to|over to|into) (.+)$/);let fr=null,to=null;
  if(m){fr=findBase(' '+m[1]+' ');to=findBase(' '+m[2]+' ')}else{const m2=s.match(/ (?:to|over to|for) ((?:(?!to ).)+)$/);to=m2?findBase(' '+m2[1]+' '):null;if(to)fr=to===homeBase()?null:homeBase()}
  if(fr===to)fr=null;who.forEach(e=>{clearFor(e);e.job='haul';e.route=to?{fr,to,r}:null;e.home=fr||to||(e.home&&e.home.cap?e.home:homeBase())});
  reply(who,to?say('haul',{fr:fr?fr.name:'anywhere',to:to.name}):'Copy. Hauling wherever it is needed.',label);return'haul'}
 // looting a kind of building: "loot the nearest pharmacy"
 const bkW=Object.keys(SITEW).find(k=>SITEW[k].test(s))||(/ (house|houses) /.test(s)?'house':null);
 const rmW=([['kitchen',/ (kitchen|kitchens) /],['bath',/ (bathroom|bathrooms|restroom) /],['bedroom',/ (bedroom|bedrooms) /],['garage',/ (garage|garages) /]].find(([,re])=>re.test(s))||[])[0];
 if(has(s,/ (loot|scav|scavenge|scavenging|search|forage|raid|clear out|hit the|hit up|go find|find us|check) /)&&(bkW||rmW||/ (nearest|closest|that|this|nearby|next door|around) /.test(s))){
  const used=new Set();let ok=0;who.forEach(e=>{let q=[];
   if(rmW){for(let i=0;i<3;i++){let best=null,bd=1e9;for(const x of sites){if(used.has(x)||x.t!==rmW||siteLeft(x)<.5)continue;const d=dist(x,e);if(d<bd){bd=d;best=x}}if(best){used.add(best);q.push(best)}}}
   else{let best=null,bd=1e9;for(const B of houses){if(used.has(B)||(bkW&&B.kind!==bkW)||!B.rooms.some(x=>siteLeft(x)>=.5))continue;const d=dist(B,e);if(d<bd){bd=d;best=B}}
    if(best){used.add(best);q=best.rooms.filter(x=>siteLeft(x)>=.5).sort((a,b)=>dist(a,e)-dist(b,e))}}
   if(q.length){clearFor(e);e.order={t:'loot',s:q[0]};e.oq=q.slice(1);ok++}});
  const what=rmW?SITE[rmW].n.toLowerCase():bkW?BK[bkW].n.toLowerCase():'house';
  if(ok){reply(who,say('loot',{t:what}),label);return'loot'}log(`No ${what} with anything left in it.`);return null}
 if(has(s,/ (scav|scavenge|scavenging|loot|looting|forage|go find|find us) /)){const hb=b||homeBase();if(hb&&r)hb.scavPri=r;who.forEach(e=>{clearFor(e);e.job='scav';e.home=hb||e.home});reply(who,say('scav',{}),label);return'scav'}
 // follow: "on me"
 if(has(s,/ (on me|follow|with me|come here|come on|come to me|come with|fall in|regroup|form up|lets go|lets roll|stick with|back me up|on my six|cover me|roll with me|ride with me|get over here|over here) /)){
  who.forEach(e=>{clearFor(e);e.job='follow'});reply(who,say('follow',{}),label);return'follow'}
 const ammo=has(s,/ (ammo|reload|resupply|restock|re up|stock up|grab supplies|get supplies|bullets|rounds) /);
 // guard a base, or hold position
 if(has(s,/ (hold down|hold the fort|hold it down|guard|guarding|defend|protect|post up|watch over|man the|secure|lock down|lockdown|fort) /)){
  const gb=b||(ammo?homeBase():null);if(gb){who.forEach(e=>{clearFor(e);e.job='guard';e.home=gb});reply(who,say('guard',{b:gb.name}),label);return'guard'}
  who.forEach(e=>{clearFor(e);e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}});reply(who,say('hold',{}),label);return'hold'}
 const JW=[['farm',/ (farm|farming|farmer|grow|garden|crops|plant) /],['water',/ (water duty|collect water|get water|water collector|water work|on water) /],['craft',/ (craft|crafting|workshop|make ammo|build ammo|make bullets|make meds|craft meds) /],
  ['medic',/ (medic|doctor|heal|infirmary|nurse) /],['build',/ (build|building|repair|fix|construct|builder) /],['idle',/ (rest|chill|relax|take a break|take five|sleep|stand down|idle) /]];
 const jw=JW.find(([,re])=>re.test(s));
 if(jw){who.forEach(e=>{clearFor(e);e.job=jw[0];if(b)e.home=b;else if(!e.home||!e.home.cap)e.home=homeBase();if(jw[0]==='craft'&&e.home){if(/ meds /.test(s))e.home.recipe='meds';else if(/ (ammo|bullets) /.test(s))e.home.recipe='ammo'}});
  reply(who,jw[0]==='idle'?say('rest',{}):say('job',{}),label);return jw[0]}
 if(has(s,/ (back to work|as you were|carry on|resume|go back to (your|ya) (job|work)|dismissed|you know what to do|do your thing) /)){who.forEach(e=>{e.order=null;e.oq=[];if(e.job==='follow'&&e.home&&e.home.cap)e.job='idle'});reply(who,say('back',{}),label);return'back'}
 if(ammo){const ab=b||homeBase();if(!ab){log('No base to restock at.');return null}who.forEach(e=>{const keep=e.job;clearFor(e);e.order={t:'goto',b:ab,ammo:1,then:keep,back:keep==='follow'}});reply(who,say('ammo',{b:ab.name}),label);return'ammo'}
 if(b&&has(s,/ (go|head|move|get|run|return|fall back|retreat|back|roll|bounce|move out|send|over) /)){who.forEach(e=>{clearFor(e);e.home=b;e.order={t:'goto',b}});reply(who,say('goto',{b:b.name}),label);return'goto'}
 if(has(s,/ (fall back|retreat|go home|head home|get home) /)){const hb=homeBase();if(hb){who.forEach(e=>{clearFor(e);e.order={t:'goto',b:hb}});reply(who,say('goto',{b:hb.name}),label);return'goto'}}
 if(has(s,/ (attack|kill|wreck|smoke|light (em|them) up|take (em|them) out|engage|clear|get (em|them)|go get|shoot|waste|fight|open fire|weapons free) /)){let ok=0;who.forEach(e=>{let best=null,bd=60;for(const o of hQuery(e.x,e.z,60)){if(o.dead||!hostile(e,o))continue;const d=dist(o,e);if(d<bd){bd=d;best=o}}if(best){clearFor(e);e.order={t:'attack',tg:best};ok++}});reply(who,ok?say('attack',{}):say('none',{}),label);return'attack'}
 if(has(s,/ (stop|halt|freeze|wait|hold up|hold position|stay here|stay put|stay|hold) /)){who.forEach(e=>{clearFor(e);e.order={t:'hold',x:e.x,z:e.z,lv:e.lv}});reply(who,say('hold',{}),label);return'hold'}
 log('No order heard in that. Try “Zed, on me” or “Team Alpha, hold down the fort”.');return null}
// the command bar: Enter to type, hold R (or the MIC button) to talk
const cmd=$('cmd'),cmdi=$('cmdi');
function openCmd(){cmd.classList.add('show');unlock();setTimeout(()=>cmdi.focus(),0)}
function closeCmd(){cmd.classList.remove('show');cmdi.value='';cmdi.blur()}
$('cmdf').addEventListener('submit',ev=>{ev.preventDefault();const v=cmdi.value;fromVoice=false;closeCmd();runCommand(v)});
cmdi.addEventListener('keydown',ev=>{ev.stopPropagation();if(ev.code==='Escape')closeCmd()});
let dBuf='',talking=false;
const micIdle=()=>{$('mic').classList.remove('live');cmdi.placeholder='Tell your people what to do…'};
function micStart(){if(!DICT){openCmd();$('cmdtip').textContent='Voice is not available here (it needs Chrome, Edge or the Claude desktop app). Type your order and press Enter.';return}
 if(talking)return;dBuf='';talking=true;cmd.classList.add('show');cmdi.value='';cmdi.placeholder='Listening… let go of R when done';$('mic').classList.add('live');unlock();
 DICT.start().catch(err=>{talking=false;micIdle();$('cmdtip').textContent=err&&err.code==='not_granted'?'The microphone is off for this game. Type instead, or allow it from the artifact menu.':'Voice did not start. Try again, or type.'})}
function micStop(){if(!DICT||!talking)return;talking=false;DICT.stop().catch(()=>{}).then(()=>{micIdle();const t=(dBuf||cmdi.value).trim();cmdi.value='';cmd.classList.remove('show');if(t){fromVoice=true;runCommand(t)}})}
$('mic').addEventListener('pointerdown',ev=>{ev.preventDefault();if(talking)micStop();else micStart()});
(async()=>{try{if(window.claude&&claude.use){DICT=await claude.use('dictation');if(DICT){DICT.onPartial(({text})=>{if(talking)cmdi.value=(dBuf+text).trim()});DICT.onFinal(({text})=>{dBuf+=text;cmdi.value=dBuf.trim()})}}}catch(e){DICT=null}
 try{if(window.claude&&claude.use)TTS=await claude.use('tts')}catch(e){TTS=null}})();

