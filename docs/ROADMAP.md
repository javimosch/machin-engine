# Roadmap

Status as of 2026-12-28. Each stage ends with tests, goldens and a frame-time check. Order is intent, not a promise.

## Done
- **Engine seed:** software 3D, replay/verify/golden/explain/swarm, parallel renderers, serve-path hash test.
- **Flight:** Jolt ship, aero, VTOL, landing gear, parking brake, terrain assist, cockpit, head look, third person.
- **On foot:** eject and parachute, walk/run/crouch/jump, rifle, noise model.
- **Combat:** noise-driven soldiers, hover tank (drive, cannon, ship collision), C4, rigid-body destruction (lattice mast topple, ship breakup), etincelle FX.
- **Scenarios as data:** `.dec` -> `plan.json` -> engine, with `hovertank`, `soldier`, `mast`, `player`, `ship`.
- **Rigged humanoids:** SKN1 skins (machin-carto-bauges), soldiers and third-person player.
- **Repo:** folder split (`engine/`, `games/`, `app/`), AGENTS.md, public.
- **CLI for agents:** command catalog, `help-json`, embedded `guide`, typed errors.
- **Headless first:** named state, events with causes, `.check` files, sim-only build.
- **Loop:** `eng` runs a game's edit-to-see steps and times them.
- **FSR:** optional header for Vulkan renderers (Windows).
- **Vulkan stills:** `tools/still` runs a compute shader over a snapshot.
- **Phone check:** `eng phone` times a web build at a phone's size.

## Next (small, in order)
1. **Build speed:** the full build is the loop bottleneck (per-file or incremental builds; `eng` skipping unchanged steps; version stamps in builds).
2. **Enemy patrols and line of sight** (soldiers walk routes from scenario data; vision cone + occlusion by terrain/structures).
3. Wire scenario `hear_walk/run/shot` keys into the AI (currently reported as unused).
4. More enemies per scenario; LOD for skinned figures (4,340 tris each today).
5. Soldier-specific model and clips (idle, aim, run, crouch).
6. Per-system timings for the flight game, and text checks for games other than flight.

## Then
- **A shared Vulkan renderer** in `engine/`, beside the software one, view only.
- **Web packaging** and its checks (the phone timing is done, packaging is not).
- **World from terroir data** behind `tr_height`, with the procedural generator as detail/fallback.
- **Layering:** move replay/hash helpers to `engine/`, split `Ship` into world state and player state, then decide on two repos.
- **Hot reload** of scenarios and scripts with the journal still replaying.
- Audio from refrain recipes, replacing the procedural WebAudio placeholders.
- **More vehicle classes:** naval (buoyancy), mech, submarine.
- **Lockstep netcode spike** over the journal; input-relay server.

## Measure first, always
Token cost per task (cold agent, tokens x tries) on named tasks, with the harness and baseline stated. A first benchmark (6 tasks on the alley demo, ~50k tokens and 4-10 tool calls each, cold agent, n=1) exists; it needs repeats and a comparison stack before it supports a claim.
