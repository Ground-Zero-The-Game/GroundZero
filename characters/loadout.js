'use strict';
// Loadout slots: what each person wears and carries, as plain data. Nothing here changes how a person looks yet;
// Gear (head/body/vest/pack art) and Weapons (primary/secondary/melee) read e.kit when they draw. Item ids are strings from the item database.
const LOADOUT=(()=>{
 const SLOTS=['head','body','vest','pack','primary','secondary','melee','utility'];
 // squad presets: a role name and what it carries. null = empty slot.
 const PRESETS={
  rifleman:{n:'Rifleman',head:'helmet',body:null,vest:'vest',pack:'smallpack',primary:'rifle',secondary:'pistol',melee:null,utility:'grenade'},
  medic:{n:'Medic',head:null,body:null,vest:null,pack:'medpack',primary:null,secondary:'pistol',melee:null,utility:'bandage'},
  scout:{n:'Scout',head:'cap',body:null,vest:null,pack:null,primary:'carbine',secondary:null,melee:'knife',utility:'binoculars'},
  heavy:{n:'Heavy',head:'helmet',body:'armour',vest:'vest',pack:'smallpack',primary:'lmg',secondary:null,melee:null,utility:null},
  civilian:{n:'Civilian',head:null,body:null,vest:null,pack:null,primary:null,secondary:null,melee:'bat',utility:null}};
 const empty=()=>{const k={};for(const s of SLOTS)k[s]=null;return k};
 return {SLOTS,PRESETS,
  // a person's kit, created on first use
  get(e){return e.kit||(e.kit=empty())},
  set(e,slot,item){if(!SLOTS.includes(slot))return false;this.get(e)[slot]=item||null;return true},
  // give a person a whole preset (squad loadout); returns false for an unknown name
  apply(e,name){const p=PRESETS[name];if(!p)return false;const k=this.get(e);for(const s of SLOTS)k[s]=p[s]||null;e.role=name;return true},
  // same preset for a list of people, e.g. the current selection
  applyAll(list,name){let n=0;for(const e of list)if(this.apply(e,name))n++;return n}};
})();
