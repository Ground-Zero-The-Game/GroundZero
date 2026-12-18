'use strict';
// Dialogue: NPCs pick a pre-written line by situation + mood (data/lines.txt, 50 situations x 4 moods x 5 variations).
// Speech is an action's side effect: it is logged as an event with a stable line id so audio can be generated later
// (ElevenLabs etc.) and played by id. No language model needed. Voice = e.voice (0..11) picks the voice actor.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.TALK={
 bank:{},ids:0,
 parse(text){const bank={};let cur=null;for(const l of text.split('\n')){if(l.startsWith('## ')){cur=l.slice(3).trim();bank[cur]={}}
   else if(cur){const m=l.match(/^(warm|wary|desperate|hostile):(.*)$/);if(m)bank[cur][m[1]]=m[2].split('|').map(s=>s.trim())}}BRAIN.TALK.bank=bank;return bank},
 // mood from the speaker's state (not a script): anger or a hostile nature -> hostile; fear/stress/need -> desperate; stranger -> wary; else warm
 mood(w,e,target,hint){
  if(hint&&BRAIN.TALK.bank[hint.sit]&&hint.mood)return hint.mood;
  const emo=e.emo||{fear:0,anger:0,joy:0},t=target?(e.rel[target.id]||{trust:.3}).trust:.4,hostileNature=e.arch==='predator'||e.traits.A<.25;
  if(emo.anger>.45||(hostileNature&&t<.5&&!(hint&&hint.kind)))return'hostile';
  if(emo.fear>.45||e.stress>.6)return'desperate';
  if(t<.4||(e.traits.N>.7&&t<.6))return'wary';
  return'warm'},
 say(w,e,sit,target,hint){
  const T=BRAIN.TALK,b=T.bank[sit];if(!b||!e.alive)return null;
  if(w.t<(e.sayAt||0))return null;                       // one line at a time, not a machine gun
  const mood=T.mood(w,e,target,hint),arr=b[mood];if(!arr)return null;
  e.said=e.said||[];let i=e.rng.int(0,arr.length-1);const id=sit+'.'+mood+'.'+i;
  for(let k=0;k<5&&e.said.includes(id);k++){i=(i+1)%arr.length}
  const lid=sit+'.'+mood+'.'+i;e.said.push(lid);if(e.said.length>8)e.said.shift();e.sayAt=w.t+4;
  const m=w.metrics;m.said=m.said||{};m.said[sit]=(m.said[sit]||0)+1;m.lines=m.lines||{};m.lines[lid]=1;m.moods=m.moods||{};m.moods[mood]=(m.moods[mood]||0)+1;
  BRAIN.WORLD.ev(w,'say',e,target,{id:lid,text:arr[i],mood,voice:e.voice});
  BRAIN.WORLD.noise(w,e.x,e.z,'voice',e);return arr[i]}
};
if(typeof require!=='undefined'){try{BRAIN.TALK.parse(require('fs').readFileSync(require('path').join(__dirname,'data','lines.txt'),'utf8'))}catch(e){}}
