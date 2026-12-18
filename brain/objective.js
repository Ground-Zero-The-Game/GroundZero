'use strict';
// Scores a set of run reports against targets.json: 0 = perfect. Returns {loss, parts} so the morning report can say what is wrong.
const T=require('./targets.json');
const out=(v,lo,hi)=>v<lo?(lo-v)/Math.max(1e-9,hi-lo):v>hi?(v-hi)/Math.max(1e-9,hi-lo):0;
module.exports=function score(res){
 const n=res.length,avg=f=>res.reduce((s,r)=>s+f(r),0)/n,share=f=>res.filter(f).length/n,parts={};
 const surv=avg(r=>r.alive/r.people);parts.survivors=T.survivors.weight*out(surv,T.survivors.min,T.survivors.max);
 const causes={};let dead=0;for(const r of res)for(const k in r.causes){causes[k]=(causes[k]||0)+r.causes[k];dead+=r.causes[k]}dead=dead||1;
 parts.hunger=T.hungerWeight*Math.max(0,((causes.hunger||0)/dead-T.hungerShareMax)/(1-T.hungerShareMax));
 parts.violence=T.violenceShare.weight*out((causes.violence||0)/dead,T.violenceShare.min,T.violenceShare.max);
 parts.kills=T.killsPerRun.weight*out(avg(r=>r.kills),T.killsPerRun.min,T.killsPerRun.max)/2;
 parts.groups=T.groupsPerRun.weight*out(avg(r=>r.groups),T.groupsPerRun.min,T.groupsPerRun.max)/2;
 const fg=res.map(r=>r.first.group&&r.first.group.t/3600).filter(x=>x);parts.firstGroup=T.firstGroupHour.weight*(fg.length?out(fg.sort((a,b)=>a-b)[fg.length>>1],T.firstGroupHour.min,T.firstGroupHour.max)/2:1);
 parts.wipeout=T.wipeoutWeight*Math.max(0,share(r=>r.alive===0)-T.wipeoutShareMax);
 parts.allAlive=T.allAliveWeight*Math.max(0,share(r=>r.alive===r.people)-T.allAliveShareMax);
 parts.idle=T.idleWeight*Math.max(0,(avg(r=>r.idlePct)-T.idleMax)/20);
 const fs=avg(r=>r.forages||0),food=avg(r=>(r.acts.eat||0)+1);parts.forage=T.forageShare.weight*out(fs/(fs+food),T.forageShare.min,T.forageShare.max);
 let loss=0;for(const k in parts){parts[k]=+parts[k].toFixed(3);loss+=parts[k]}
 return{loss:+loss.toFixed(4),parts,stats:{survivors:+surv.toFixed(3),hungerShare:+((causes.hunger||0)/dead).toFixed(2),kills:+avg(r=>r.kills).toFixed(1),groups:+avg(r=>r.groups).toFixed(1),idle:+avg(r=>r.idlePct).toFixed(1),forages:+fs.toFixed(0)}}};
