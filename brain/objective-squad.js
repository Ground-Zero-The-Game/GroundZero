'use strict';
// Scores squad-scenario runs against targets-squad.json: 0 = perfect. Same shape as objective.js.
const T=require('./targets-squad.json');
const out=(v,lo,hi)=>v<lo?(lo-v)/Math.max(1e-9,hi-lo):v>hi?(v-hi)/Math.max(1e-9,hi-lo):0;
module.exports=function score(res){
 const n=res.length,avg=f=>res.reduce((s,r)=>s+f(r),0)/n,parts={};
 const surv=avg(r=>r.squad.alive/r.squad.size);parts.survival=T.survival.weight*out(surv,T.survival.min,T.survival.max);
 parts.wipeout=T.wipeoutWeight*Math.max(0,res.filter(r=>r.squad.alive===0).length/n-T.wipeoutMax);
 parts.cleared=T.cleared.weight*out(avg(r=>r.cleared),T.cleared.min,T.cleared.max)/2;
 parts.kills=T.zedKillsPerUnit.weight*out(avg(r=>r.zedKills/r.squad.size),T.zedKillsPerUnit.min,T.zedKillsPerUnit.max)/2;
 parts.loot=T.lootItems.weight*out(avg(r=>r.sqLoot),T.lootItems.min,T.lootItems.max)/2;
 parts.barricades=T.barricades.weight*out(avg(r=>r.barricades),T.barricades.min,T.barricades.max)/2;
 let loss=0;for(const k in parts){parts[k]=+parts[k].toFixed(3);loss+=parts[k]}
 return{loss:+loss.toFixed(4),parts,stats:{survivors:+surv.toFixed(3),hungerShare:0,kills:+avg(r=>r.zedKills).toFixed(1),groups:+avg(r=>r.cleared).toFixed(1),idle:+avg(r=>r.sqLoot).toFixed(1),cleared:+avg(r=>r.cleared).toFixed(1),loot:+avg(r=>r.sqLoot).toFixed(1),barricades:+avg(r=>r.barricades).toFixed(1)}}};
