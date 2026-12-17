'use strict';
// Weapons thread: the rest of the Quaternius gun pack. Every model in assets/quaternius/guns is a weapon here (40 guns, 15 attachments).
// Variants use the model file name as their id (e.g. 'AssaultRifle_3'). Stats are [dmg, rng, rpm, mag, spr, pel, w] per gun; slots come from the class.
(function(){
 const SL={
  rifle:['scope','muzzle','grip','light','bayonet'],smg:['scope','muzzle','grip','light'],pistol:['scope','muzzle','light'],
  shotgun:['muzzle','grip','light','bayonet'],sniper:['muzzle','bipod','light']};
 // id: [name, class, dmg, rng, rpm, mag, spread, pellets, weight, hands]
 const G={
  AssaultRifle_2:['AK Carbine','rifle',30,40,480,30,2.4,1,3.2,2],
  AssaultRifle_3:['AK Marksman','rifle',46,62,300,20,1.2,1,4.2,2],
  AssaultRifle_4:['AK Folding','rifle',52,54,280,20,1.8,1,4.6,2],
  AssaultRifle_5:['AK Long','rifle',28,42,520,40,2.8,1,3.8,2],
  AssaultRifle2_2:['M4 Carbine','rifle',42,44,520,30,2.5,1,3.9,2],
  AssaultRifle2_3:['M4 Compact','rifle',36,34,620,30,3.4,1,3.2,2],
  AssaultRifle2_4:['M4 Heavy','rifle',38,52,600,45,2.8,1,5.0,2],
  Bullpup_2:['Bullpup Marksman','rifle',36,50,560,25,1.6,1,3.6,2],
  Bullpup_3:['Compact Bullpup','rifle',28,38,720,30,2.2,1,3.0,2],
  SubmachineGun_2:['Machine Pistol','smg',16,22,1000,20,4.8,1,1.6,2],
  SubmachineGun_4:['Heavy SMG','smg',24,30,700,30,3.0,1,3.0,2],
  SubmachineGun_5:['PDW','smg',22,34,750,40,2.8,1,2.4,2],
  Pistol_2:['Compact Pistol','pistol',20,24,320,12,3.0,1,.8,1],
  Pistol_4:['Service Pistol','pistol',26,32,280,17,2.4,1,1.0,1],
  Pistol_5:['Auto Pistol','pistol',18,26,700,20,4.0,1,1.1,1],
  Pistol_6:['Magnum Pistol','pistol',44,36,150,7,2.0,1,1.5,1],
  Revolver_2:['Snub Revolver','pistol',36,22,130,5,2.4,1,.8,1],
  Revolver_3:['Hunting Revolver','pistol',58,44,90,6,1.2,1,1.6,1],
  Revolver_4:['Service Revolver','pistol',42,34,120,6,1.8,1,1.1,1],
  Revolver_5:['Magnum Revolver','pistol',68,40,75,6,1.5,1,1.9,1],
  Shotgun_2:['Pump Shotgun','shotgun',11,18,60,8,6.5,8,3.6,2],
  Shotgun_3:['Combat Shotgun','shotgun',10,15,110,10,7.5,8,4.0,2],
  Shotgun_4:['Hunting Shotgun','shotgun',14,20,55,4,5.5,8,3.4,2],
  Shotgun_ShortStock:['Short Shotgun','shotgun',13,12,80,5,8.5,8,2.4,2],
  SniperRifle_2:['Hunting Rifle','sniper',80,75,70,6,.6,1,4.0,2],
  SniperRifle_3:['Bolt Sniper','sniper',130,100,35,5,.35,1,5.2,2],
  SniperRifle_4:['Semi Sniper','sniper',85,80,110,10,.7,1,5.0,2],
  SniperRifle_5:['Heavy Sniper','sniper',160,110,25,4,.3,1,8.0,2],
  SniperRifle_6:['Scout Rifle','sniper',70,70,85,8,.7,1,3.8,2]};
 for(const k in G){const g=G[k];WEAP.W[k]={n:g[0],m:k,cls:g[1],dmg:g[2],rng:g[3],rpm:g[4],mag:g[5],spr:g[6],pel:g[7],w:g[8],hand:g[9],slots:SL[g[1]]}}
 // class slot lists for the original 11 guns: give them the new slot types too
 for(const k in WEAP.W){const d=WEAP.W[k];if(d.slots.length&&!d.slots.includes('light'))d.slots=SL[d.cls].filter(s=>d.slots.includes(s)||s==='light'||(s==='bayonet'&&d.cls!=='pistol'&&d.cls!=='smg'))}
 // only guns the pack ships WITHOUT a stock can take the Stock part
 for(const k of ['ak','AssaultRifle_3','AssaultRifle2_3','smg','SubmachineGun_4']){const d=WEAP.W[k];if(!d.slots.includes('stock'))d.slots=[...d.slots,'stock']}
 // the rest of the accessories
 Object.assign(WEAP.A,{
  sil2:    {n:'Suppressor II',  m:'Accessories/Silencer_2',    slot:'muzzle',loud:.22,rng:.95},
  sil3:    {n:'Suppressor III', m:'Accessories/Silencer_3',    slot:'muzzle',loud:.3, rng:.97},
  silShort:{n:'Short Suppressor',m:'Accessories/Silencer_Short',slot:'muzzle',loud:.4, rng:.98},
  light:   {n:'Flashlight',     m:'Accessories/Flashlight',    slot:'light', light:1},
  bayonet: {n:'Bayonet',        m:'Accessories/Bayonet',       slot:'bayonet',melee:12},
  bayonet2:{n:'Combat Bayonet', m:'Accessories/Bayonet_2',     slot:'bayonet',melee:16},
  tripod:  {n:'Tripod',         m:'Accessories/Tripod',        slot:'bipod', spr:.55,rng:1.05}});
 // Loot: spread each class's weight over its variants (rarer = heavier / longer-ranged); loadouts get the new guns too.
 const add=(tab,id,w)=>tab.push([id,w]);
 for(const [id,w] of [['AssaultRifle_2',1.2],['AssaultRifle_3',.5],['AssaultRifle_4',.4],['AssaultRifle_5',1],['AssaultRifle2_2',1.2],['AssaultRifle2_3',1],['AssaultRifle2_4',.3],['Bullpup_2',.6],['Bullpup_3',.8],
  ['SubmachineGun_2',1.5],['SubmachineGun_4',1],['SubmachineGun_5',.8],['Pistol_2',3],['Pistol_4',3],['Pistol_5',1],['Pistol_6',.7],['Revolver_2',2],['Revolver_3',.8],['Revolver_4',2],['Revolver_5',.4],
  ['Shotgun_2',1.5],['Shotgun_3',.8],['Shotgun_4',1.5],['Shotgun_ShortStock',1.2],['SniperRifle_2',.8],['SniperRifle_3',.3],['SniperRifle_4',.25],['SniperRifle_5',.1],['SniperRifle_6',.4]])add(WEAP.LOOT,id,w);
 const L=WEAP.LOADOUT;
 for(const [a,id,w] of [['soldier','AssaultRifle_2',2],['soldier','AssaultRifle_3',1],['soldier','AssaultRifle_4',.6],['soldier','Bullpup_3',1],['soldier','SubmachineGun_5',.6],['soldier','SniperRifle_3',.3],
  ['raider','AssaultRifle2_2',2],['raider','AssaultRifle2_3',1.2],['raider','Shotgun_3',1],['raider','SubmachineGun_4',1],['hooded','SubmachineGun_2',1],['hooded','Pistol_5',1],['hooded','Revolver_4',1],
  ['scav','Shotgun_4',1.5],['scav','Revolver_3',.7],['scav','SniperRifle_2',.4],['scav','Pistol_2',2],['civil','Pistol_4',2],['civil','Revolver_2',1.5],['civil','Shotgun_ShortStock',.5],['tee','Pistol_2',1.5],['tee','Revolver_4',1]])L[a].g.push([id,w]);
 // attachments roll: any compatible muzzle/scope may appear
 WEAP.ATT_MUZZLE=['sil','sil2','sil3','silShort','silLong'];WEAP.ATT_SCOPE=['scope1','scope2','scope3'];
})();
