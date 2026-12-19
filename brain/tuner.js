'use strict';
// Self-tuning loop (runs by itself, no AI needed overnight). Evolution strategy over the knobs in params.js:
// each generation samples candidate worlds around the current best guess, runs each on FRESH seeds (so it never replays
// the same runs and cannot overfit), scores them against targets.json, and moves toward the winners. If progress stalls
// it widens the search or restarts from somewhere new (loop protection). Everything is logged for the morning review.
//   node brain/tuner.js --hours 8 --pop 16 --seeds 4 --days 3 --people 40 [--workers N] [--out brain/out/tune] [--resume]
const {Worker,isMainThread,parentPort}=require('worker_threads'),fs=require('fs'),path=require('path'),os=require('os');
function load(){for(const f of['rng','data','datafiles','world','talk','perc','act','mind','zombie','squad','scenarios','lab','params'])require('./'+f)}
if(!isMainThread){load();BRAIN.PARAMS.mode(require('worker_threads').workerData.mode);BRAIN.PARAMS.save();
 parentPort.on('message',m=>{BRAIN.PARAMS.reset();BRAIN.PARAMS.apply(m.values);const r=BRAIN.LAB.run(m.seed,m.opts);BRAIN.PARAMS.reset();
  parentPort.postMessage({id:m.id,cand:m.cand,r})});return}
const a=process.argv.slice(2),g=(k,d)=>{const i=a.indexOf(k);return i<0?d:a[i+1]};
const MODE=g('--mode','world');load();BRAIN.PARAMS.mode(MODE);BRAIN.PARAMS.save();const score=require(MODE==='squad'?'./objective-squad':'./objective'),P=BRAIN.PARAMS;
// world mode: whole-world survival tuning. squad mode: a bot squad (same orders as the player) fights through a zombie town for --sim-hours.
const SIMH=+g('--sim-hours',4),OPTS=MODE==='squad'?{days:SIMH/24,dt:.25,people:20,zombies:true,squad:4,bot:true,t0:.3*86400}:null;
const HOURS=+g('--hours',1),GENS=+g('--gens',1e9),POP=+g('--pop',16),SEEDS=+g('--seeds',4),DAYS=+g('--days',3),PEOPLE=+g('--people',40),NW=+g('--workers',os.cpus().length),OUT=g('--out',path.join(__dirname,'out','tune'));
fs.mkdirSync(OUT,{recursive:true});
// seeded RNG for the tuner itself (the tuner's own choices are repeatable too)
const trng=BRAIN.RNG.make(+g('--tseed',12345)),gauss=()=>{let u=0,v=0;while(!u)u=trng();while(!v)v=trng();return Math.sqrt(-2*Math.log(u))*Math.cos(6.283185*v)};
const D=P.spec.length,defaults=P.encode(P.defaults);
const workers=Array.from({length:NW},()=>new Worker(__filename,{workerData:{mode:MODE}})),idle=[...workers],queue=[],pending=new Map();let jid=0;
for(const w of workers)w.on('message',m=>{const p=pending.get(m.id);pending.delete(m.id);idle.push(w);p(m);pump()});
function pump(){while(idle.length&&queue.length){const w=idle.pop(),t=queue.shift();pending.set(t.id,t.done);const{done,...msg}=t;w.postMessage(msg)}}
const runOne=(values,seed)=>new Promise(res=>{const id=++jid;queue.push({id,values,seed,opts:OPTS||{days:DAYS,people:PEOPLE},done:res});pump()});
async function evaluate(genome,seedBase){const values=P.decode(genome);const rs=await Promise.all(Array.from({length:SEEDS},(_,i)=>runOne(values,seedBase+i)));return{...score(rs.map(m=>m.r)),values}}
const clamp01=x=>Math.max(0,Math.min(1,x));
(async()=>{
 const SF=path.join(OUT,'state.json');let st=fs.existsSync(SF)&&process.argv.includes('--resume')?JSON.parse(fs.readFileSync(SF)):{gen:0,mean:defaults.slice(),sigma:.25,best:null,stall:0,hist:[]};
 const t0=Date.now(),hist=fs.createWriteStream(path.join(OUT,'history.jsonl'),{flags:'a'});
 console.log(`tuner (${MODE} mode): ${D} knobs, pop ${POP} x ${SEEDS} seeds x ${DAYS} days, ${NW} workers, ${HOURS}h budget`);
 while(st.gen<GENS&&(Date.now()-t0)/3600000<HOURS){
  const seedBase=100000+st.gen*1000;                   // fresh seeds every generation: no loops, no overfitting
  const cands=[];if(st.best)cands.push(st.best.genome);cands.push(st.mean.slice());   // re-test the champion on the new seeds too
  while(cands.length<POP)cands.push(st.mean.map(m=>clamp01(m+st.sigma*gauss())));
  const evals=await Promise.all(cands.map(c=>evaluate(c,seedBase).then(e=>({genome:c,...e}))));
  evals.sort((x,y)=>x.loss-y.loss);const top=evals[0],champ=st.best?evals.find(e=>e.genome===st.best.genome):null;
  const improved=!champ||top.loss<champ.loss-1e-9&&top!==champ;
  if(!st.best||top.loss<(champ?champ.loss:1e9)){st.best={genome:top.genome,loss:top.loss,parts:top.parts,stats:top.stats,values:top.values,gen:st.gen}}else if(champ){st.best.loss=champ.loss;st.best.parts=champ.parts;st.best.stats=champ.stats}
  const mu=Math.max(2,Math.floor(POP/3)),w=[...Array(mu)].map((_,i)=>mu-i),ws=w.reduce((x,y)=>x+y,0);
  st.mean=st.mean.map((_,d)=>evals.slice(0,mu).reduce((s,e,i)=>s+e.genome[d]*w[i]/ws,0));
  st.sigma=Math.max(.03,Math.min(.4,st.sigma*(improved?1.08:.88)));
  const prev=st.hist.length?st.hist[st.hist.length-1].best:1e9;st.stall=st.best.loss<prev*.99?0:st.stall+1;
  let note='';if(st.stall>=6){note='STALLED: restarting from a fresh random point with wide search';st.mean=st.mean.map((m,d)=>clamp01(.5*m+.5*trng()));st.sigma=.35;st.stall=0}
  const h={gen:st.gen,best:+st.best.loss.toFixed(3),genBest:+top.loss.toFixed(3),genMean:+(evals.reduce((s,e)=>s+e.loss,0)/evals.length).toFixed(3),sigma:+st.sigma.toFixed(3),stats:st.best.stats,note};
  st.hist.push(h);hist.write(JSON.stringify(h)+'\n');st.gen++;fs.writeFileSync(SF,JSON.stringify(st));
  fs.writeFileSync(path.join(OUT,'best.json'),JSON.stringify({loss:st.best.loss,gen:st.best.gen,params:P.names(st.best.values),parts:st.best.parts,stats:st.best.stats},null,1));
  writeReport(st);console.log(`gen ${h.gen}: best ${h.best} (this gen ${h.genBest}, mean ${h.genMean}) sigma ${h.sigma} | survivors ${st.best.stats.survivors} hunger ${st.best.stats.hungerShare} groups ${st.best.stats.groups} ${note}`);
 }
 // final check: the best world on 24 brand-new seeds
 const fin=await evaluate(st.best.genome,900000);fs.writeFileSync(path.join(OUT,'final-validation.json'),JSON.stringify({loss:fin.loss,parts:fin.parts,stats:fin.stats,params:P.names(fin.values)},null,1));
 writeReport(st,fin);console.log('final validation on fresh seeds:',JSON.stringify(fin.stats),'loss',fin.loss);process.exit(0)})();
function writeReport(st,fin){const def=P.names(P.defaults),b=P.names(st.best.values),L=[];
 L.push(`# Tuner progress: generation ${st.gen}, best loss ${st.best.loss.toFixed(3)} (0 = perfect)`,'',
  `Mode: ${MODE}. Target: ${MODE==='squad'?'a dangerous but doable squad scenario (targets-squad.json)':'a barely livable apocalypse (targets.json)'}. Best so far: survivors ${(100*st.best.stats.survivors).toFixed(0)}%, hunger share of deaths ${(100*st.best.stats.hungerShare).toFixed(0)}%, kills/run ${st.best.stats.kills}, groups/run ${st.best.stats.groups}, idle ${st.best.stats.idle}%.`,
  fin?`**Final validation on fresh seeds:** loss ${fin.loss}, survivors ${(100*fin.stats.survivors).toFixed(0)}%, hunger ${(100*fin.stats.hungerShare).toFixed(0)}%, kills ${fin.stats.kills}, groups ${fin.stats.groups}.`:'','',
  '## What is still wrong (loss parts, biggest first)',...Object.entries(st.best.parts).sort((x,y)=>y[1]-x[1]).filter(e=>e[1]>0).map(([k,v])=>`- ${k}: ${v}`),'',
  '## Knobs: default -> best','',...Object.keys(b).map(k=>`- ${k}: ${+def[k].toPrecision(3)} -> ${b[k]}`),'',
  '## Last 12 generations','','| gen | best | this gen | mean | sigma | note |','|---|---|---|---|---|---|',...st.hist.slice(-12).map(h=>`| ${h.gen} | ${h.best} | ${h.genBest} | ${h.genMean} | ${h.sigma} | ${h.note||''} |`));
 fs.writeFileSync(path.join(OUT,'progress.md'),L.join('\n')+'\n')}
