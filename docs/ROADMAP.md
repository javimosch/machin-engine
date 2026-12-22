# Roadmap

Status as of 2026-12-22. Each stage ends with tests, goldens and a frame-time check. Order is intent, not a promise.

## Done
- **Engine seed:** software 3D, replay/verify/golden/explain/swarm, parallel renderers, serve-path hash test.
- **Flight:** Jolt ship, aero, VTOL, landing gear, parking brake, terrain assist, cockpit, head look, third person.
- **On foot:** eject and parachute, walk/run/crouch/jump, rifle, noise model.
- **Combat:** noise-driven soldiers, hover tank (drive, cannon, ship collision), C4, rigid-body destruction (lattice mast topple, ship breakup), etincelle FX.
- **Scenarios as data:** `.dec` -> `plan.json` -> engine, with `hovertank`, `soldier`, `mast`, `player`, `ship`.
- **Rigged humanoids:** SKN1 skins (machin-carto-bauges), soldiers and third-person player.
- **Repo:** folder split (`engine/`, `games/`, `app/`), AGENTS.md, public.

## Next (small, in order)
1. **Enemy patrols and line of sight** (soldiers walk routes from scenario data; vision cone + occlusion by terrain/structures).
2. More enemies per scenario; LOD for skinned figures (4,340 tris each today).
3. Wire scenario `hear_walk/run/shot` keys into the AI (currently reported as unused).
4. Soldier-specific model and clips (idle, aim, run, crouch) through the forma/ossature/elan pipeline.
5. Introspection API: JSON trace of any state field per tick, `why` explanations for AI decisions, per-system timings.
6. Build speed: per-file or incremental builds (the loop bottleneck).

## Then
- **World from terroir data** behind `tr_height`, with the procedural generator as detail/fallback.
- **Layering:** move replay/hash helpers to `engine/`, split `Ship` into world state and player state, then decide on two repos.
- **Hot reload** of scenarios and scripts with the journal still replaying.
- Audio from refrain recipes, replacing the procedural WebAudio placeholders.
- **More vehicle classes:** naval (buoyancy), mech, submarine.
- **Lockstep netcode spike** over the journal; input-relay server.

## Measure first, always
Token cost per task (cold agent, tokens x tries) on named tasks, with the harness and baseline stated. A first benchmark (6 tasks on the alley demo, ~50k tokens and 4-10 tool calls each, cold agent, n=1) exists; it needs repeats and a comparison stack before it supports a claim.
