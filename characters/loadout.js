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
 const empty=()=>{const k={};for(const s of SLOTS)k[s]=null;return k};
 return {SLOTS,SLOT_NAMES,CATALOG,PRESETS,
  // a person's kit, created on first use
  get(e){return e.kit||(e.kit=empty())},
  set(e,slot,item){if(!SLOTS.includes(slot))return false;this.get(e)[slot]=item||null;return true},
  // give a person a whole preset (squad loadout); returns false for an unknown name
  apply(e,name){const p=PRESETS[name];if(!p)return false;const k=this.get(e);for(const s of SLOTS)k[s]=p[s]||null;e.role=name;return true},
  // same preset for a list of people, e.g. the current selection
  applyAll(list,name){let n=0;for(const e of list)if(this.apply(e,name))n++;return n}};
})();
