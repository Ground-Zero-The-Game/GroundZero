'use strict';
// Overnight runner: many seeded runs in parallel, aggregated into one report.
//   node brain/batch.js --runs 1000 --days 3 --people 40 [--workers 4] [--start 1] [--out brain/out]
// Writes <out>/runs.jsonl (one line per run), <out>/report.md (the analysis), and replays of the most interesting runs.
const {Worker,isMainThread,parentPort,workerData}=require('worker_threads'),fs=require('fs'),path=require('path'),os=require('os');
function load(){for(const f of['rng','data','datafiles','world','talk','perc','act','mind','zombie','squad','scenarios','lab'])require('./'+f)}
if(!isMainThread){
 load();const{seeds,days,people,out}=workerData;
 for(const s of seeds){const r=BRAIN.LAB.run(s,{days,people});parentPort.postMessage({type:'run',r})}
 parentPort.postMessage({type:'done'});return}
const a=process.argv.slice(2),g=(k,d)=>{const i=a.indexOf(k);return i<0?d:a[i+1]};
const runs=+g('--runs',100),days=+g('--days',3),people=+g('--people',40),workers=+g('--workers',Math.max(1,os.cpus().length)),start=+g('--start',1),out=g('--out',path.join(__dirname,'out'));
fs.mkdirSync(out,{recursive:true});
const res=[],stream=fs.createWriteStream(path.join(out,'runs.jsonl'));let done=0,t0=Date.now();
const chunks=Array.from({length:workers},()=>[]);for(let i=0;i<runs;i++)chunks[i%workers].push(start+i);
for(const seeds of chunks){if(!seeds.length){done++;continue}const w=new Worker(__filename,{workerData:{seeds,days,people}});
 w.on('message',m=>{if(m.type==='run'){res.push(m.r);stream.write(JSON.stringify(m.r)+'\n');if(res.length%25===0)process.stdout.write(`\r${res.length}/${runs} runs`)}else if(++done===workers)finish()});
 w.on('error',e=>{console.error(e);process.exit(1)})}
if(done===workers)finish();
function finish(){stream.end();const n=res.length,sum=f=>res.reduce((s,r)=>s+f(r),0),avg=f=>sum(f)/n,pct=(f)=>100*res.filter(f).length/n;
 const med=a=>{a=a.filter(x=>x!==undefined).sort((x,y)=>x-y);return a.length?a[a.length>>1]:null};
 const causes={};for(const r of res)for(const k in r.causes)causes[k]=(causes[k]||0)+r.causes[k];const dead=sum(r=>r.deaths)||1;
 const firsts={};for(const k of['talk','trade','share','search','group','fire','fight','theft'])firsts[k]={pct:+pct(r=>r.first[k]).toFixed(0),medianHour:(m=>m===null?null:+(m/3600).toFixed(1))(med(res.map(r=>r.first[k]&&r.first[k].t)))};
 const surv=res.map(r=>r.alive/r.people).sort((x,y)=>x-y),q=p=>+(100*surv[Math.floor(p*(n-1))]).toFixed(0);
 const L=[];L.push(`# Batch report: ${n} runs, ${days} days, ${people} people each (${((Date.now()-t0)/1000).toFixed(0)}s)`,'',
  `**Survivors at end:** average ${(100*avg(r=>r.alive/r.people)).toFixed(0)}% (worst ${q(0)}%, median ${q(.5)}%, best ${q(1)}%). Runs where everyone died: ${pct(r=>r.alive===0).toFixed(0)}%.`,
  `**Deaths by cause:** `+Object.entries(causes).sort((x,y)=>y[1]-x[1]).map(([k,v])=>`${k} ${(100*v/dead).toFixed(0)}%`).join(', '),
  `**Per run averages:** kills ${avg(r=>r.kills).toFixed(1)}, buildings searched ${avg(r=>r.searches).toFixed(1)}, gifts ${avg(r=>r.shares).toFixed(1)}, trades ${avg(r=>r.trades).toFixed(1)}, groups formed ${avg(r=>r.groups).toFixed(1)}, average trust ${avg(r=>r.avgTrust).toFixed(2)}, idle ${avg(r=>r.idlePct).toFixed(1)}%`,'',
  `**Speech:** ${avg(r=>Object.values(r.said||{}).reduce((x,y)=>x+y,0)).toFixed(0)} lines said per run, ${avg(r=>r.lines).toFixed(0)} of 1000 distinct lines used per run; moods ${Object.entries(res.reduce((o,r)=>{for(const k in r.moods||{})o[k]=(o[k]||0)+r.moods[k];return o},{})).map(([k,v])=>k+' '+v).join(', ')}`,'','**First time each thing happens** (share of runs where it did, median hour when it did):','',...Object.entries(firsts).map(([k,v])=>`- ${k}: ${v.pct}% of runs, median hour ${v.medianHour}`),'','**Problems spotted:**');
 const flags=[];
 if(avg(r=>r.alive/r.people)<.15)flags.push(`Almost everyone dies (${(100*avg(r=>r.alive/r.people)).toFixed(0)}% survive): too harsh, or too little food/water.`);
 if(avg(r=>r.alive/r.people)>.9)flags.push('Almost everyone survives: too easy.');
 for(const[k,v]of Object.entries(causes))if(v/dead>.7)flags.push(`${(100*v/dead).toFixed(0)}% of deaths are from ${k}: one cause dominates.`);
 if(pct(r=>r.groups>0)<50)flags.push(`No group forms in ${(100-pct(r=>r.groups>0)).toFixed(0)}% of runs.`);
 if(avg(r=>r.kills)<.5)flags.push('Almost no violence happens.');if(avg(r=>r.idlePct)>10)flags.push('NPCs stand idle too much.');
 L.push(...(flags.length?flags.map(f=>'- '+f):['- none']));
 fs.writeFileSync(path.join(out,'report.md'),L.join('\n')+'\n');console.log('\n'+L.join('\n'));
 // replays of the best, worst and a median run (re-run with the same seed: runs are exactly repeatable)
 load();const pick={best:res.reduce((b,r)=>r.alive>b.alive?r:b),worst:res.reduce((b,r)=>r.alive<b.alive?r:b),violent:res.reduce((b,r)=>r.kills>b.kills?r:b)};
 for(const k in pick){const r=BRAIN.LAB.run(pick[k].seed,{days,people,record:120,keep:true});fs.writeFileSync(path.join(out,`replay-${k}-seed${pick[k].seed}.json`),JSON.stringify({seed:pick[k].seed,frames:r.world.frames,events:r.world.events}))}
 console.log('replays written to',out)}
