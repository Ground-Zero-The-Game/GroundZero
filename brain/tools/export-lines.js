// Dumps the whole dialogue bank for text-to-speech: brain/out/lines.csv (id,situation,mood,text).
// One audio file per id (e.g. ask_food.desperate.2.mp3); the game plays by id. Usage: node brain/tools/export-lines.js
const fs=require('fs'),path=require('path');global.BRAIN={};require('../talk.js');
const out=path.join(__dirname,'..','out');fs.mkdirSync(out,{recursive:true});
const rows=['id,situation,mood,text'];for(const s in BRAIN.TALK.bank)for(const m in BRAIN.TALK.bank[s])BRAIN.TALK.bank[s][m].forEach((t,i)=>rows.push(`${s}.${m}.${i},${s},${m},"${t.replace(/"/g,'""')}"`));
fs.writeFileSync(path.join(out,'lines.csv'),rows.join('\n')+'\n');console.log(rows.length-1,'lines ->',path.join(out,'lines.csv'));
