'use strict';
// Loads the JSON rule files: weapons, sounds, zombie rules, map, dialogue. Node reads them from disk; the browser fetches them.
globalThis.BRAIN=globalThis.BRAIN||{};
if(typeof require!=='undefined'){const d=n=>require('./data/'+n+'.json');BRAIN.WEAPONS=d('weapons');BRAIN.SOUNDS=d('sounds');BRAIN.ZCFG=d('zombie');BRAIN.STANCE=d('stance');BRAIN.SCENARIOS=d('scenarios');BRAIN.GHOST=d('ghost')}
BRAIN.loadData=async function(base=''){const j=u=>fetch(base+u).then(r=>r.json());
 [BRAIN.MAP,BRAIN.WEAPONS,BRAIN.SOUNDS,BRAIN.ZCFG,BRAIN.STANCE,BRAIN.SCENARIOS,BRAIN.GHOST]=await Promise.all([j('data/map.json'),j('data/weapons.json'),j('data/sounds.json'),j('data/zombie.json'),j('data/stance.json'),j('data/scenarios.json'),j('data/ghost.json')]);
 BRAIN.TALK.parse(await(await fetch(base+'data/lines.txt')).text())};
