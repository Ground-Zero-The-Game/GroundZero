'use strict';
/* Browser voice fallback. The game asks window.claude.use('dictation'|'tts') for voice, which only exists inside the Claude app.
   In a normal browser (Chrome, Edge, Safari) this file supplies the same two services from the Web Speech API.
   Loaded before command/orders.js, which does not need to change. Owned by Quality of Life. */
const VOX=(()=>{
const SR=window.SpeechRecognition||window.webkitSpeechRecognition,hasTTS='speechSynthesis' in window;
const native=!!(window.claude&&window.claude.use);
const dictation=()=>{let rec=null,pc=()=>{},fc=()=>{},endCb=null,running=false;
 return{onPartial(f){pc=f},onFinal(f){fc=f},
  start(){return new Promise((res,rej)=>{if(running)return res();
   rec=new SR();rec.continuous=true;rec.interimResults=true;rec.lang=navigator.language||'en-US';
   let settled=false;
   rec.onstart=()=>{running=true;settled=true;res()};
   rec.onresult=ev=>{let part='';for(let i=ev.resultIndex;i<ev.results.length;i++){const r=ev.results[i],t=r[0].transcript;if(r.isFinal)fc({text:t+' '});else part+=t}pc({text:part})};
   rec.onerror=ev=>{if(!settled){settled=true;running=false;rej({code:ev.error==='not-allowed'||ev.error==='service-not-allowed'?'not_granted':ev.error})}};
   rec.onend=()=>{running=false;if(endCb){const f=endCb;endCb=null;f()}};
   try{rec.start()}catch(e){settled=true;rej({code:'start_failed'})}})},
  stop(){return new Promise(res=>{if(!rec||!running)return res();endCb=res;try{rec.stop()}catch(e){running=false;endCb=null;res()}setTimeout(()=>{if(endCb){const f=endCb;endCb=null;f()}},1500)})}}};
const tts=()=>({speak(text,o){return new Promise(res=>{if(!hasTTS)return res();const u=new SpeechSynthesisUtterance(text),vs=speechSynthesis.getVoices().filter(v=>/^en/i.test(v.lang)),i=typeof o.voice==='number'?o.voice:0;
  if(vs.length)u.voice=vs[i%vs.length];u.rate=o&&o.rate||1;u.pitch=.85+(i%4)*.15;u.volume=SET.vol;u.onend=u.onerror=()=>res();speechSynthesis.speak(u)})}});
if(!native)window.claude={use:async k=>k==='dictation'&&SR?dictation():k==='tts'&&hasTTS?tts():null};
return{native,mic:native||!!SR,speak:native||hasTTS}})();
