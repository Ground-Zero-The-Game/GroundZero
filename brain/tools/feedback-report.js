// Summarises the thumbs up/down log saved from play.html (the "save log" button -> feedback.json).
// Usage: node brain/tools/feedback-report.js path/to/feedback.json
const f=JSON.parse(require('fs').readFileSync(process.argv[2]||'feedback.json','utf8'));
const by=(k)=>{const o={};for(const r of f){const key=typeof k==='function'?k(r):r[k]||'-';(o[key]=o[key]||{good:0,bad:0})[r.vote>0?'good':'bad']++}return o};
const show=(t,o)=>{console.log('\n'+t);for(const[k,v]of Object.entries(o).sort((a,b)=>(b[1].bad-b[1].good)-(a[1].bad-a[1].good)))console.log(`  ${String(k).padEnd(14)} good ${v.good}  bad ${v.bad}`)};
console.log(f.length+' votes, '+f.filter(r=>r.vote>0).length+' good, '+f.filter(r=>r.vote<0).length+' bad');
show('By order',by('order'));show('By action',by('act'));show('By building',by('building'));show('Night or day',by(r=>r.night>.5?'night':'day'));show('Zombies near',by(r=>r.zedsNear>10?'many (>10)':r.zedsNear>3?'some':'few'));show('Unit health',by(r=>r.hp<.4?'hurt (<40%)':'healthy'));
console.log('\nUse: the worst-rated rows show which behaviours to change; the next step is adding them as score terms in objective-squad.js.');
