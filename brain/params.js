'use strict';
// The knobs the tuner may turn. Each is a path into BRAIN.DATA plus a range; a genome is an array of 0..1 numbers.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.PARAMS=(()=>{
 const spec=[
  {k:'hungerRate',path:'needs.hunger.rate',min:1/160000,max:1/30000,log:1},{k:'thirstRate',path:'needs.thirst.rate',min:1/80000,max:1/15000,log:1},
  {k:'starveDmg',path:'starveDmg',min:.00005,max:.002,log:1},{k:'apple',path:'items.apple.food',min:.15,max:.6},{k:'ration',path:'items.ration.food',min:.4,max:1},{k:'berries',path:'items.berries.food',min:.08,max:.4},
  {k:'lootScale',path:'loot.scale',min:.4,max:3},{k:'restockHours',path:'loot.restockHours',min:6,max:120,log:1},{k:'restockFrac',path:'loot.restockFrac',min:0,max:.7},
  {k:'forageSites',path:'forage.sites',min:0,max:50,int:1},{k:'forageRegrow',path:'forage.regrowHours',min:2,max:48,log:1},{k:'forageYield',path:'forage.yield',min:1,max:5,int:1},
  {k:'startFood',path:'start.food',min:0,max:4,int:1},{k:'sightR',path:'sightR',min:15,max:55},{k:'rainChance',path:'temp.rainChance',min:.05,max:.5},{k:'wetChill',path:'temp.wetChill',min:.05,max:.3},{k:'predators',path:'mix.predator',min:0,max:.15}];
 const get=(o,p)=>p.split('.').reduce((x,k)=>x[k],o),set=(o,p,v)=>{const a=p.split('.');const l=a.pop();let t=o;for(const k of a)t=t[k];t[l]=v};
 const API={spec,defaults:null,
  save(){if(!API.defaults)API.defaults=spec.map(s=>get(BRAIN.DATA,s.path))},
  reset(){if(API.defaults){spec.forEach((s,i)=>set(BRAIN.DATA,s.path,API.defaults[i]));BRAIN.DATA.mix.helper=1-BRAIN.DATA.mix.opportunist-BRAIN.DATA.mix.predator}},
  decode(g){return spec.map((s,i)=>{const t=Math.max(0,Math.min(1,g[i]));let v=s.log?Math.exp(Math.log(s.min)+t*(Math.log(s.max)-Math.log(s.min))):s.min+t*(s.max-s.min);return s.int?Math.round(v):v})},
  encode(vals){return spec.map((s,i)=>{const v=vals[i];return s.log?(Math.log(v)-Math.log(s.min))/(Math.log(s.max)-Math.log(s.min)):(v-s.min)/(s.max-s.min)})},
  apply(vals){API.save();spec.forEach((s,i)=>set(BRAIN.DATA,s.path,vals[i]));BRAIN.DATA.mix.helper=1-BRAIN.DATA.mix.opportunist-BRAIN.DATA.mix.predator},
  names(vals){const o={};spec.forEach((s,i)=>o[s.k]=+(+vals[i]).toPrecision(4));return o}};
 return API})();
