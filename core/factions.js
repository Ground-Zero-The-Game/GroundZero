'use strict';
/* ================= factions ================= */
function hostile(a,b){if(a.zed||b.zed)return a.zed!==b.zed;if(a.fac===b.fac)return false;
 if(a.fac==='you')return FAC[b.fac].rep<-25;if(b.fac==='you')return FAC[a.fac].rep<-25;return frel(a.fac,b.fac)<-25}
const status=f=>{const r=FAC[f].rep;return r<-25?'Hostile':r<FAC[f].need?'Wary':'Will recruit'};
function adjRep(f,v){if(!FAC[f]||f==='you')return;const s0=status(f);FAC[f].rep=clamp(FAC[f].rep+v,-100,100);const s1=status(f);
 if(s0!==s1)log(s1==='Hostile'?`The ${FAC[f].name} now treat you as an enemy.`:s0==='Hostile'?`The ${FAC[f].name} have lowered their guns.`:s1==='Will recruit'?`The ${FAC[f].name} trust you now.`:`The ${FAC[f].name} are cooling on you.`,FAC[f].css)}

/* ================= audio ================= */
let AC=null,NB=null;
function initAudio(){try{AC=new(window.AudioContext||window.webkitAudioContext)();NB=AC.createBuffer(1,AC.sampleRate*.25,AC.sampleRate);const d=NB.getChannelData(0);for(let i=0;i<d.length;i++)d[i]=(Math.random()*2-1)*Math.pow(1-i/d.length,3)}catch(e){AC=null}}
let bangT=0;function bang(vol){if(!AC||vol<.05||S.speed>2||S.clock<bangT)return;bangT=S.clock+.04;const s=AC.createBufferSource(),f=AC.createBiquadFilter(),g=AC.createGain();s.buffer=NB;f.type='lowpass';f.frequency.value=1400+vol*1800;g.gain.value=vol*.5*SET.vol;s.connect(f).connect(g).connect(AC.destination);s.start()}

