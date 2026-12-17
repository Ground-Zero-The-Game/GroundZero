'use strict';
/* Pause menu: a tabbed, game-style screen. Owned by the Quality of Life thread.
   Opened with Esc via toggleMenu() in input.js. Settings live in SET and persist through saveSet(). */
const PAUSE=(()=>{
const css=`
#menu{background:radial-gradient(ellipse at 30% 40%,rgba(30,34,26,.78),rgba(5,6,5,.96) 75%);padding:0;display:block;overflow:hidden;animation:pmIn .18s ease-out}
@keyframes pmIn{from{opacity:0}to{opacity:1}}
#menu .pm{position:absolute;inset:0;display:grid;grid-template-columns:minmax(220px,300px) 1fr;grid-template-rows:1fr auto;max-width:1180px;margin:0 auto;padding:4vh 3vw 2.5vh}
#menu .pm-side{display:flex;flex-direction:column;gap:2px;border-right:1px solid var(--line);padding-right:2vw}
#menu .pm-logo{font:700 34px/1 Oswald,Impact,sans-serif;letter-spacing:.08em;text-transform:uppercase;color:var(--bone)}
#menu .pm-logo span{color:var(--you)}
#menu .pm-sub{font:500 13px Oswald,sans-serif;letter-spacing:.35em;color:var(--rust);margin:6px 0 28px;text-transform:uppercase}
#menu .pm-tab{all:unset;cursor:pointer;font:500 19px Oswald,sans-serif;letter-spacing:.1em;text-transform:uppercase;color:var(--dim);padding:9px 14px;border-left:3px solid transparent;transition:color .1s,background .1s,border-color .1s}
#menu .pm-tab:hover{color:var(--bone);background:rgba(255,255,255,.04)}
#menu .pm-tab.on{color:var(--bone);border-left-color:var(--you);background:linear-gradient(90deg,rgba(111,211,106,.16),transparent)}
#menu .pm-tab:focus-visible{outline:2px solid var(--you);outline-offset:-2px}
#menu .pm-tab.dis{opacity:.4}
#menu .pm-spacer{flex:1}
#menu .pm-resume{all:unset;cursor:pointer;text-align:center;font:700 20px Oswald,sans-serif;letter-spacing:.15em;text-transform:uppercase;background:var(--you);color:#10200f;padding:11px;border-radius:3px;margin-top:14px}
#menu .pm-resume:hover{filter:brightness(1.12)}#menu .pm-resume:focus-visible{outline:2px solid var(--bone);outline-offset:2px}
#menu .pm-main{padding:0 0 0 3vw;overflow:auto;min-height:0}
#menu .pm-main h2{font:700 30px Oswald,sans-serif;letter-spacing:.08em;text-transform:uppercase;margin:0 0 2px}
#menu .pm-lead{color:var(--dim);margin:0 0 18px;font-size:15px}
#menu .pm-row{display:flex;align-items:center;justify-content:space-between;gap:18px;padding:11px 4px;border-bottom:1px solid rgba(255,255,255,.07)}
#menu .pm-row b{font:500 17px Oswald,sans-serif;letter-spacing:.05em;display:block}
#menu .pm-row small{color:var(--dim);font-size:13px;display:block;margin-top:1px}
#menu .pm-seg{display:flex;border:1px solid var(--line);border-radius:3px;overflow:hidden;flex:none}
#menu .pm-seg button{all:unset;cursor:pointer;padding:6px 14px;font:500 15px Oswald,sans-serif;letter-spacing:.06em;color:var(--dim);background:#1d1e1a;border-right:1px solid var(--line)}
#menu .pm-seg button:last-child{border-right:0}
#menu .pm-seg button:hover{color:var(--bone)}#menu .pm-seg button.on{background:var(--you);color:#10200f}
#menu .pm-seg button:focus-visible{outline:2px solid var(--bone);outline-offset:-2px}
#menu .pm-sl{display:flex;align-items:center;gap:10px;flex:none}
#menu .pm-sl input{width:200px;accent-color:var(--you)}#menu .pm-sl span{font:500 15px Oswald,sans-serif;min-width:3.2em;text-align:right}
#menu .pm-stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;margin:6px 0 20px}
#menu .pm-stat{background:rgba(255,255,255,.04);border:1px solid var(--line);border-radius:4px;padding:10px 12px}
#menu .pm-stat b{font:700 26px Oswald,sans-serif;display:block}#menu .pm-stat span{color:var(--dim);font-size:12px;letter-spacing:.14em;text-transform:uppercase}
#menu .pm-btns{display:flex;flex-wrap:wrap;gap:8px;margin-top:6px}
#menu .pm-btn{all:unset;cursor:pointer;font:500 16px Oswald,sans-serif;letter-spacing:.08em;text-transform:uppercase;padding:8px 18px;border:1px solid var(--line);border-radius:3px;background:#1d1e1a;color:var(--bone)}
#menu .pm-btn:hover{border-color:var(--you)}#menu .pm-btn.danger:hover,#menu .pm-btn.arm{border-color:var(--rust);background:#3a1a14}
#menu .pm-btn:focus-visible{outline:2px solid var(--you);outline-offset:2px}
#menu .pm-keys{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:6px 28px}
#menu .pm-keys h3{grid-column:1/-1;font:500 16px Oswald,sans-serif;letter-spacing:.14em;text-transform:uppercase;color:var(--you);margin:14px 0 2px;border-bottom:1px solid var(--line);padding-bottom:3px}
#menu .pm-keys h3:first-child{margin-top:0}
#menu .pm-k{display:flex;gap:10px;align-items:baseline;font-size:15px}#menu .pm-k span:first-child{min-width:128px;flex:none;text-align:right}
#menu .pm-soon{border:1px dashed var(--line);border-radius:4px;padding:26px;text-align:center;color:var(--dim)}
#menu .pm-soon b{display:block;font:500 22px Oswald,sans-serif;letter-spacing:.1em;color:var(--bone);margin-bottom:4px;text-transform:uppercase}
#menu .pm-foot{grid-column:1/-1;display:flex;justify-content:space-between;gap:14px;flex-wrap:wrap;color:var(--dim);font-size:13px;letter-spacing:.06em;border-top:1px solid var(--line);margin-top:2vh;padding-top:1.4vh}
@media(max-width:700px){#menu .pm{grid-template-columns:1fr;grid-template-rows:auto 1fr auto;overflow:auto}#menu .pm-side{border:0;flex-direction:row;flex-wrap:wrap;padding:0}#menu .pm-main{padding:12px 0 0}#menu .pm-logo,#menu .pm-sub,#menu .pm-spacer{display:none}#menu .pm-sl input{width:120px}}`;
const st=document.createElement('style');st.textContent=css;document.head.appendChild(st);
const K=(a,b)=>`<div class="pm-k"><span>${a}</span><span>${b}</span></div>`,kb=(...a)=>a.map(x=>`<kbd>${x}</kbd>`).join(' ');
const KEYS=`<div class="pm-keys">
<h3>On foot</h3>${K(kb('W','A','S','D'),'Move')}${K(kb('Shift'),'Sprint')}${K(kb('Click'),'Shoot')}${K(kb('F'),'Throw a grenade')}${K(kb('E'),'Talk, search the room, open a base')}${K(kb('B'),'Found a base')}${K(kb('T'),'Rally / hold your people')}${K(kb('V'),'Change camera')}${K(kb('G'),'Next crew member')}${K(kb('Tab'),'Command view')}
<h3>Command view</h3>${K(kb('Drag'),'Select units')}${K(kb('Right-click'),'Move, attack, loot, enter base')}${K(kb('Shift')+' + right-click','Queue orders')}${K(kb('Middle-drag'),'Pan the map')}${K(kb('W','A','S','D'),'Scroll the map')}${K('Wheel','Zoom')}${K(kb('↑','↓'),'Pick floor')}${K(kb('Q'),'Select all')}${K(kb('F'),'Follow')}${K(kb('H'),'Hold')}${K(kb('J'),'Back to job')}${K(kb('C'),'Take control')}${K(kb('K'),'Crew')}
<h3>Colony and interface</h3>${K(kb('M'),'Base ledger')}${K(kb('L'),'Supply network')}${K(kb('I'),'Detail panel')}${K(kb('N'),'Minimap')}${K(kb('Space'),'Pause time')}${K(kb('1','2','3'),'Game speed')}${K(kb('R'),'Hold to speak a command')}${K(kb('Enter'),'Type a command')}${K(kb('Esc'),'This menu')}</div>`;
const VOICE=`<p>Hold ${kb('R')} and speak, or press ${kb('Enter')} to type. Name someone (“Zed”), a team (“Team Alpha”), “crew” or “everyone”.</p><div class="pm-keys" style="margin-top:12px">
<h3>Examples</h3>${['“Zed, on me”','“Everyone hold down the fort”','“Get ammo at home base”','“Logistic runs from home base to FOB Alpha”','“Loot the nearest pharmacy”','“Check the kitchens”','“Farm at FOB Bravo”','“Back to work”','“Zed, Mara, you’re Team Bravo”','“Switch to Zed”'].map(t=>`<div class="pm-k">${t}</div>`).join('')}</div>`;
const QN={auto:'Auto',low:'Low',med:'Medium',high:'High'};
const seg=(key,opts,cur)=>`<div class="pm-seg" role="group">${opts.map(([v,l])=>`<button data-seg="${key}" data-v="${v}" class="${String(v)===String(cur)?'on':''}" aria-pressed="${String(v)===String(cur)}">${l}</button>`).join('')}</div>`;
const onoff=(key)=>seg(key,[['1','On'],['0','Off']],SET[key]?'1':'0');
const row=(t,d,ctl)=>`<div class="pm-row"><div><b>${t}</b><small>${d}</small></div>${ctl}</div>`;
const slider=(key,min,max,step,fmt)=>`<div class="pm-sl"><input type="range" data-sl="${key}" min="${min}" max="${max}" step="${step}" value="${SET[key]}" aria-label="${key}"><span>${fmt(SET[key])}</span></div>`;
const TABS=[
 {id:'game',n:'Game',html:()=>{const hh=Math.floor(S.time*24),mm=Math.floor((S.time*24-hh)*60),fps=Math.round(1000/Math.max(1,RUN.ft));
  return `<h2>Game</h2><p class="pm-lead">The world is on hold while this menu is open.</p>
  <div class="pm-stats"><div class="pm-stat"><b>${S.day}</b><span>Day</span></div><div class="pm-stat"><b>${String(hh).padStart(2,'0')}:${String(mm).padStart(2,'0')}</b><span>Time</span></div><div class="pm-stat"><b>${S.kills||0}</b><span>Kills</span></div><div class="pm-stat"><b>${COL.length}</b><span>Colonists</span></div><div class="pm-stat"><b>${fps}</b><span>FPS</span></div></div>
  <div class="pm-btns"><button class="pm-btn" data-a="resume">Resume</button><button class="pm-btn danger" data-a="restart">${armed?'Click again to restart':'Restart game'}</button></div>`}},
 {id:'gfx',n:'Graphics',html:()=>`<h2>Graphics</h2><p class="pm-lead">About ${Math.round(1000/Math.max(1,RUN.ft))} fps at ${Math.round(RUN.scale*100)}% resolution. Auto lowers the resolution by itself when frames run long.</p>
  ${row('Quality'+(SET.q==='auto'?' ('+QN[RUN.pre]+')':''),'Overall detail, shadow softness and resolution.',seg('q',[['auto','Auto'],['low','Low'],['med','Medium'],['high','High']],SET.q))}
  ${row('Frame cap','Lower caps save battery and keep a laptop cool.',seg('cap',[[60,'60'],[30,'30'],[0,'Off']],SET.cap))}
  ${row('Shadows','Turn off for a big speed-up on slow computers.',onoff('shadows'))}
  ${row('Pause in background','Stops the game while another window is in front.',onoff('bgPause'))}`},
 {id:'aud',n:'Audio',html:()=>`<h2>Audio</h2><p class="pm-lead">Sound levels and voice.</p>
  ${row('Master volume','Gunfire and explosions.',slider('vol',0,1,.05,v=>Math.round(v*100)+'%'))}
  ${row('Spoken replies','Your people answer your voice commands out loud.',onoff('voice'))}`},
 {id:'play',n:'Gameplay',html:()=>`<h2>Gameplay</h2><p class="pm-lead">Controls feel and on-screen help.</p>
  ${row('Mouse sensitivity','How fast the camera turns on foot.',slider('sens',.3,2.5,.05,v=>(+v).toFixed(2)+'×'))}
  ${row('Start view','Camera when a game starts. Shortcut to switch: V.',seg('fp',[['1','First person'],['0','Third person']],SET.fp?'1':'0'))}
  ${row('Bird’s-eye view inside buildings','In third person, lift the camera above you when you go indoors.',onoff('autoView'))}
  ${row('Colony colour','Colour of your people and buildings.',seg('fcol',FCOLS.map(c=>[c,`<span style="display:inline-block;width:14px;height:14px;border-radius:2px;background:#${c.toString(16).padStart(6,'0')}"></span>`]),SET.fcol))}
  ${row('Follow the squad','In command view, the camera follows the selected squad when zoomed in.',onoff('follow'))}
  ${row('Minimap','Top-right map. Shortcut: N.',onoff('minimap'))}
  ${row('Detail panel','Extra numbers about the selected unit. Shortcut: I.',onoff('detail'))}`},
 {id:'keys',n:'Controls',html:()=>`<h2>Controls</h2><p class="pm-lead">Every key in one place.</p>${KEYS}`},
 {id:'voice',n:'Voice orders',html:()=>`<h2>Voice orders</h2><p class="pm-lead">Talk to your people.</p>${VOICE}`},
 {id:'save',n:'Save / Load',soon:true,html:()=>`<h2>Save / Load</h2><p class="pm-lead">Not available yet.</p><div class="pm-soon"><b>Coming soon</b>Saving and loading games will arrive in a later update.</div>`}
];
let cur='game',armed=false;
const root=()=>$('menu');
function render(){const m=root(),t=TABS.find(x=>x.id===cur)||TABS[0];
 m.innerHTML=`<div class="pm" role="dialog" aria-label="Pause menu"><nav class="pm-side"><div class="pm-logo">Ground <span>Zero</span></div><div class="pm-sub">Paused</div>
 ${TABS.map(x=>`<button class="pm-tab ${x.id===t.id?'on':''} ${x.soon?'dis':''}" data-tab="${x.id}">${x.n}</button>`).join('')}<div class="pm-spacer"></div><button class="pm-resume" data-a="resume">Resume</button></nav>
 <section class="pm-main">${t.html()}</section><div class="pm-foot"><span>${kb('Esc')} resume · ${kb('↑','↓')} switch tab</span><span>Settings save automatically</span></div></div>`}
function open(){armed=false;root().hidden=false;unlock();render()}
function close(){root().hidden=true;armed=false;resume()}
function toggle(){root().hidden?open():close()}
function pick(id){cur=id;armed=false;render()}
root().addEventListener('click',ev=>{const b=ev.target.closest('button');if(!b)return;
 if(b.dataset.tab)return pick(b.dataset.tab);
 if(b.dataset.a==='resume')return close();
 if(b.dataset.a==='restart'){if(armed)return location.reload();armed=true;return render()}
 if(b.dataset.seg){const k=b.dataset.seg,v=b.dataset.v;
  if(k==='q'){SET.q=v;if(v==='auto')RUN.pre='med';RUN.scale=1;RUN.bad=9;saveSet();applyQuality()}
  else if(k==='cap'){SET.cap=+v;saveSet()}
  else if(k==='fcol'){SET.fcol=+v;saveSet();applyFacColour()}
  else if(k==='fp'){SET.fp=v==='1';S.fp=SET.fp;saveSet()}
  else{SET[k]=v==='1';saveSet();if(k==='shadows')applyQuality()}
  render()}});
root().addEventListener('input',ev=>{const s=ev.target.dataset.sl;if(!s)return;SET[s]=+ev.target.value;ev.target.nextElementSibling.textContent=s==='vol'?Math.round(SET[s]*100)+'%':SET[s].toFixed(2)+'×'});
root().addEventListener('change',ev=>{if(ev.target.dataset.sl)saveSet()});
addEventListener('keydown',ev=>{if(root().hidden||ev.target.matches&&ev.target.matches('input'))return;
 if(ev.code==='ArrowDown'||ev.code==='ArrowUp'){ev.preventDefault();const i=TABS.findIndex(x=>x.id===cur),n=(i+(ev.code==='ArrowDown'?1:TABS.length-1))%TABS.length;pick(TABS[n].id);const b=root().querySelector('.pm-tab.on');if(b)b.focus()}});
return{open,close,toggle,render}})();
