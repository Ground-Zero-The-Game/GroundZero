'use strict';
// Loadout slots: what each person wears and carries, as plain data. Nothing here changes how a person looks yet;
// Gear (head/body/vest/pack art) and Weapons (primary/secondary/melee) read e.kit when they draw. Item ids are strings from the item database.
const LOADOUT=(()=>{
 const SLOTS=['head','face','shirt','jacket','pants','boots','vest','bandolier','pack','primary','secondary','melee','utility'];
 const SLOT_NAMES={head:'Head',face:'Face',shirt:'T-shirt',jacket:'Jacket',pants:'Pants',boots:'Boots',vest:'Vest / plate carrier',bandolier:'Bandolier',pack:'Backpack',primary:'Primary gun',secondary:'Sidearm',melee:'Melee',utility:'Utility'};
 // item ids per slot (placeholders, drawn as simple shapes by dollmenu.js until real art arrives). Colour items are ids like 'olive'.
 const CATALOG={
  head:['cap','beanie','boonie','helmet','tachelm'],face:['balaclava','goggles','gasmask','bandana'],
  shirt:['grey','olive','navy','red','tan','black'],jacket:['denim','leather','field','parka'],
  pants:['jeans','khaki','olive','black','camo'],boots:['brown','black','tan','white'],
  vest:['vest','carrier','heavy'],bandolier:['rifle','shotgun'],pack:['day','hiking','tactical'],
  primary:['rifle','carbine','shotgun','smg','lmg'],secondary:['pistol','revolver'],melee:['knife','bat','axe','machete'],utility:['grenade','bandage','radio','binoculars']};
 // squad presets: a role name and what it carries. null = empty slot.
 const PRESETS={
  rifleman:{n:'Rifleman',head:'helmet',face:null,shirt:'olive',jacket:null,pants:'camo',boots:'black',vest:'carrier',bandolier:null,pack:'day',primary:'rifle',secondary:'pistol',melee:null,utility:'grenade'},
  medic:{n:'Medic',head:'cap',face:null,shirt:'grey',jacket:null,pants:'khaki',boots:'tan',vest:null,bandolier:null,pack:'hiking',primary:null,secondary:'pistol',melee:null,utility:'bandage'},
  scout:{n:'Scout',head:'boonie',face:'bandana',shirt:'tan',jacket:'field',pants:'olive',boots:'brown',vest:null,bandolier:null,pack:null,primary:'carbine',secondary:null,melee:'knife',utility:'binoculars'},
  heavy:{n:'Heavy',head:'tachelm',face:'balaclava',shirt:'black',jacket:null,pants:'black',boots:'black',vest:'heavy',bandolier:'rifle',pack:'tactical',primary:'lmg',secondary:null,melee:null,utility:null},
  civilian:{n:'Civilian',head:null,face:null,shirt:'grey',jacket:'denim',pants:'jeans',boots:'brown',vest:null,bandolier:null,pack:null,primary:null,secondary:null,melee:'bat',utility:null}};
 // ---- squad sets: a saved template of several outfits. Applying one to a group hands each person one of the outfits, then swaps some slots for other pieces
 // from the set so nobody is a clone. The library is kept in localStorage so sets can be reused on other squads.
 const KEY='gz_sets',COLOURS=['shirt','jacket','pants','boots'];
 let lib=null;
 const clone=k=>JSON.parse(JSON.stringify(k));
 const hash=(a,b)=>{let h=2166136261^a;for(let i=0;i<b.length;i++){h=Math.imul(h^b.charCodeAt(i),16777619)}h^=h>>>13;h=Math.imul(h,1274126177);return((h^h>>>16)>>>0)/4294967296};
 const empty=()=>{const k={};for(const s of SLOTS)k[s]=null;return k};
 const LOADOUT_FILLED=k=>SLOTS.some(s=>k[s]);
 const load=()=>{if(lib)return lib;try{lib=JSON.parse(localStorage.getItem(KEY)||'null')}catch(e){}
  if(!lib||typeof lib!=='object'){lib={};for(const k in PRESETS){const k0=empty();for(const s of SLOTS)k0[s]=PRESETS[k][s]||null;lib[PRESETS[k].n+' set']={variants:[k0]}}}return lib};
 const save=()=>{try{localStorage.setItem(KEY,JSON.stringify(lib))}catch(e){}};
 return {SLOTS,SLOT_NAMES,CATALOG,PRESETS,
  sets(){return load()},
  saveSet(name,variants){load()[name]={variants:variants.map(clone)};save()},
  deleteSet(name){delete load()[name];save()},
  // build a set from the outfits a group is wearing right now (identical outfits count once)
  capture(list){const seen=new Set(),out=[];for(const e of list){const k=this.get(e),j=JSON.stringify(k);if(!seen.has(j)&&LOADOUT_FILLED(k)){seen.add(j);out.push(clone(k))}}return out},
  // give every person one of the set's outfits, then with chance `mix` (0..1) swap each slot for another piece the set uses (or a spare colour)
  applySet(list,variants,mix=.35){if(!variants.length)return 0;const pool={};for(const s of SLOTS){pool[s]=[...new Set(variants.map(v=>v[s]||null))]}
   list.forEach((e,i)=>{const base=variants[(i+Math.floor(hash(e.id||0,'v')*variants.length))%variants.length],k=this.get(e);
    for(const s of SLOTS){let v=base[s]||null;if(hash(e.id||i,s)<mix){const alt=pool[s];v=alt[Math.floor(hash(e.id||i,s+'x')*alt.length)];if(COLOURS.includes(s)&&hash(e.id||i,s+'c')<.4){const c=CATALOG[s];v=c[Math.floor(hash(e.id||i,s+'y')*c.length)]}}k[s]=v}e.role='set'});return list.length},
  // a person's kit, created on first use
  get(e){return e.kit||(e.kit=empty())},
  set(e,slot,item){if(!SLOTS.includes(slot))return false;this.get(e)[slot]=item||null;return true},
  // give a person a whole preset (squad loadout); returns false for an unknown name
  apply(e,name){const p=PRESETS[name];if(!p)return false;const k=this.get(e);for(const s of SLOTS)k[s]=p[s]||null;e.role=name;return true},
  // same preset for a list of people, e.g. the current selection
  applyAll(list,name){let n=0;for(const e of list)if(this.apply(e,name))n++;return n}};
})();
