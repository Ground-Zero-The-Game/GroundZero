'use strict';
/* ================= AI ================= */
function zAI(e){const t=e.tgt,sp=e.spd*(NIGHT?1.3:1);
 if(e.bash&&!e.bash.broken&&(t||e.raid)&&e.cd<=0){e.cd=1.1;bashHit(e.bash,e);return}
 if(e.wallB&&S.clock-e.wallT<.5&&e.cd<=0){const g=t||e.raid,p=e.wallB.wallP;   // prey right behind the wall, or stuck on it: beat through
  if(g&&g.lv===e.lv&&dist(e,g)<25){const sd=v=>p.horiz?v.z-p.fixed:v.x-p.fixed;if(e.stk>=3||(sd(e)*sd(g)<0&&dist(e,g)<9&&e.id%3!==0)){e.cd=1.1;batter(e,p);return}}}
 if(e.blk&&(t||e.raid)&&e.cd<=0){const{b,i}=e.blk;e.cd=1.1;b.wall[i]-=9;wallDirty=true;e.face=Math.atan2(b.x-e.x,b.z-e.z);if(b.wall[i]<=0){b.wall[i]=0;if(S.clock>(b.brT||0)){b.brT=S.clock+20;log(`${b.name}: the wall is breached!`,'#e0573f')}}return}
 if(t){const d=dist(e,t);if(d<1.5&&t.lv===e.lv){e.face=Math.atan2(t.x-e.x,t.z-e.z);if(e.cd<=0){e.cd=1.1;hurt(t,9,e)}}
  else{if(S.clock>(e.sgT||0)){e.sgT=S.clock+.35;e.sees=d<10&&t.lv===e.lv&&los(e,t)}   // in sight: straight at them, through the glass if need be
   if(e.sees)moveTo(e,t.x,t.z,sp);else nav(e,t.x,t.z,sp,t.lv)}}
 else if(e.raid){if(e.horde)nav(e,e.raid.x,e.raid.z,sp,e.raid.lv||0);else moveTo(e,e.raid.x,e.raid.z,sp);if(dist(e,e.raid)<5)e.raid=null}
 else{const g=wgoal(e,e.home.x,e.home.z,e.wr||35);if(g)moveTo(e,g.x,g.z,sp*.45)}}
function hAI(e){const t=e.tgt,d=t?dist(e,t):0,you=e.fac==='you';
 if(you){const b=baseAt(e);e.rng=RNG+(b&&b.tower?7:0)}
 if(t&&!e.sleeping&&e.cd<=0){
  const crowd=you&&t.zed&&d<1.9?zNear(e,4):9;
  if(you&&(e.ammo<=0||crowd<=1)){if(d<1.9&&t.lv===e.lv){e.cd=.9;hurt(t,22,e)}}
  else if(t.lv===e.lv&&d<(you&&e.job!=='guard'&&!e.order?Math.min(14,e.rng):(e.rng||RNG))){e.cd=R(.75,1.15);if(you){e.ammo--;e.sk.shoot+=.01}
   const acc=you?.6+Math.min(e.sk.shoot,5)*.04+(e.trait==='Sharpshooter'?.15:0):e.fac==='reavers'?.5:.62;fire(e,t,you?24:e.fac==='reavers'?12:16,acc)}}
 let g=null,sp=e.spd,chase=true,anc=e.home,leash=30,o=e.order;
 if(you){const r=colGoal(e);g=r.g;chase=r.chase;anc=r.anc;leash=r.leash;sp*=r.spm}
 else{if(o&&o.until&&S.clock>o.until)o=e.order=null;
  switch(o&&o.t){
   case'raid':g=o;leash=99;anc=e;if(dist(e,o)<4){if(o.b&&!e.stole){e.stole=1;const df=COL.some(c=>dist(c,o.b)<brad(o.b)+4);
     if(!df){for(const r of RES)o.b.stock[r]-=Math.floor(o.b.stock[r]*.3);log(`Reavers looted the undefended ${o.b.name}.`,'#e0573f')}}
    e.order={t:'hold',x:o.x,z:o.z,until:S.clock+45}}break;
   case'hold':if(!at(e,o,1.5))g=o;anc=o;leash=12;break;
   case'wander':g=wgoal(e,e.home.x,e.home.z,o.r);break;
   default:g=wgoal(e,e.home.x,e.home.z,14)}}
 if(t&&chase&&anc&&dist(t,anc)<leash+RNG){const melee=you&&(e.ammo<=0||zNear(e,4)<=1);if((d>RNG*.8||t.lv!==e.lv)&&!(you&&e.ammo<=0&&d>12))g={x:t.x,z:t.z,lv:t.lv};if(t.zed&&d<2.6&&!melee&&t.lv===e.lv)g={x:e.x+(e.x-t.x)/d*3,z:e.z+(e.z-t.z)/d*3,lv:e.lv}}
 if(g&&!e.sleeping)nav(e,g.x,g.z,sp,g.lv||0);if(t&&!e.sleeping)e.face=Math.atan2(t.x-e.x,t.z-e.z)}

