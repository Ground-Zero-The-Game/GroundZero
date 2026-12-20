# Performance rules (standing, every thread)
User, Dec 20: "look at all our files and the way we're doing things and make it as efficient as possible from the get-go. We shouldn't have to go back over it again."
Build it fast the first time. Check every new feature against this list BEFORE pushing.

1. **Budget first.** Target 60 FPS on Medium on a mid PC. Per-frame CPU budget for your area is written in docs/optimization.md; stay inside it.
2. **Nothing per-frame that can be on a timer or on change.** No group scans, tree walks, string/Array/Dictionary allocations or material writes every frame. Cache lookups. Write to materials/environment only when the value changed.
3. **Tier by distance and visibility.** Near = full, mid = low rate (4-10 Hz), far/off-screen = off (AI, animation, IK, particles, sound). Use `main.get_meta("fog_end")` as the outer limit; use AnimLod for actors.
4. **Pool, don't create.** Bullets, tracers, impacts, casings, damage numbers, sounds, ghosts, toasts are pooled and capped. No per-shot node or resource creation, no runtime `load()` in gameplay (preload).
5. **Draw calls matter more than triangles.** Share materials, merge static meshes by material and chunk, MultiMesh for repeats, no new material per instance, no shadows on small props, lights without shadows, few real lights (cap per preset).
6. **Spread heavy work over frames.** Chunk build/free, spawns, nav bakes, loot generation: a per-frame time budget (e.g. 2 ms), never a whole job in one frame. Pre-warm shaders/materials at load.
7. **Threads for IO/hash/save.** Disk, network, hashing, big saves go on WorkerThreadPool.
8. **Every preset has a cheaper path.** Anything costly (SSAO, fog quality, particles, zombie count) is a preset-scaled number, and Low must be playable on weak GPUs.
9. **Measure and record.** Add a before/after line to docs/optimization.md for anything that touches draw calls, physics, AI or per-frame code. F3 shows process/physics/render ms and worst frame.
10. **A smoke check guards it.** New expensive systems add a budget check (count, ms) to the smoke test so a regression fails CI.
11. **Far = numbers, not nodes.** Anything outside the active area is a data record simulated on a slow tick (see docs/backlog.md S3). Nodes, meshes, animation and physics exist only near the player/camera and are created from records on promotion and written back on demotion.
