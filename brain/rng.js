'use strict';
// Seeded random numbers (mulberry32). One stream per run; each mind gets its own so runs replay exactly.
globalThis.BRAIN=globalThis.BRAIN||{};
BRAIN.RNG={
 make(seed){let s=seed>>>0;const r=()=>{s=(s+0x6D2B79F5)>>>0;let t=s;t=Math.imul(t^t>>>15,t|1);t^=t+Math.imul(t^t>>>7,t|61);return((t^t>>>14)>>>0)/4294967296};
  r.range=(a,b)=>a+(b-a)*r();r.int=(a,b)=>Math.floor(r.range(a,b+1));r.pick=a=>a[Math.floor(r()*a.length)];r.fork=k=>BRAIN.RNG.make((seed*2654435761+k*40503)>>>0);return r}
};
