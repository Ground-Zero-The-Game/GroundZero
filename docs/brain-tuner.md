# Self-tuning simulator (Dec 18)

**What runs overnight:** `node brain/tuner.js --hours 8` (or `bash brain/tools/runpod.sh 8` on a RunPod CPU pod). No AI is needed while it runs; it is a cheap automatic search.
1. Each round it makes ~24 slightly different worlds (food values, hunger speed, loot amount, how often buildings restock, how many foraging spots and how fast they regrow, starting food, sight range, rain, how many predators...). The knobs are in `brain/params.js`.
2. It runs each on **fresh seeds** (never the same runs twice), so it can't loop or overfit.
3. It scores each world against `brain/targets.json` ("barely livable": 35-65% survive, hunger not the only killer, some violence, groups form by day 1-3, little idle).
4. It moves toward the best worlds. If it stalls 6 rounds it restarts from a new point (loop protection).
5. Morning: read `brain/out/tune/progress.md` (best world, what is still wrong, knob defaults vs best) and `final-validation.json` (best world re-tested on 24 unseen seeds). Then Claude reviews and proposes **structural** changes the search can't invent (new rules, new systems).

**Honest limits:** this tunes numbers. It does not yet invent new behaviours or train neural networks.

**Expanding the game** (how every new system joins the loop): add the mechanism to the simulator (a tool in `act.js`, data in `data.js`), expose its numbers as knobs in `params.js`, and add what "good" looks like in `targets.json` + `objective.js`. The tuner then balances it together with everything else. Planned in this order: renewable food and an economy (prices, jobs, trade between groups), bases and group claims, zombies with genes (a small evolved brain per zombie fits here), then bigger map/more people. Neural nets come in where we want learned behaviour (zombie tactics), trained by the same loop.
