# machin-engine: architecture and API note

Goal: a game engine whose development loop is cheap for AI agents (tokens x tries), written in machin (MFL). Headless, deterministic,
software-rendered first; Vulkan would be a second renderer behind the same snapshot contract.

## Layers (see README Layout: engine/, engine/world/, games/flight, games/alley, app/; `build.sh` concatenates every *.src, no module system; the numbered names below are file names)
| file | role | synced? |
|---|---|---|
| 10_png, 20_soft | PNG encode/decode, integer framebuffer, hashing (two-lane, no signed overflow) | pure |
| 30_scene | decor plan.json + DECB bulk reader, weather keyframes, game clock | pure |
| 40_render | top-down map renderer (v0, kept for `shot`/`run`) | unsynced |
| 60_r3d | software 3D: flat-shaded tris, integer edge functions + depth, near clip, mirror pass, affine UV textures | unsynced |
| 70_alley | scene builder: reads a decor source (`place prop ...`), emits mesh, lights, colliders, walkers | synced data |
| 80_street | frame pipeline: shading, mirror, bloom, fog, steam flipbook, rain, CRT. A pure function of (scene, plan, tick, camera) | unsynced |
| 90_glb | glTF 2.0 binary loader (rest pose, flat or UV-textured) | pure |
| 95_replay | input journal, `step_ev` (camera sim with collision + refusal causes), record / verify / golden | synced |
| 96_explain | introspection queries over a recording | read-only |
| 97_swarm | seeded random-policy runs, invariants, parallel via exec | read-only |

## The contract
A run = f(scene text, plan text, input bitmasks). Camera state is integers (1/16 cm, 1/100 degree). Frames render only at checkpoints,
so verify, explain and swarm do not need a GPU or a window. Nothing in the sim reads a clock or an unseeded random source.
Gotchas learned: anything allocated inside `arena {}` (strings, slices, caches assigned into outer slices) is freed at its end: hash outside, and prewarm caches at load (a lazily filled skinned-pose cache inside render corrupted frames until prewarmed); `:=` is function-scoped (no redeclare with another type);
no nested slice literals; struct params are copies (return the struct).

## CLI (see README for the full list)
street, record, verify, golden, explain, diff, snapshot, resume, shot-at, profile, swarm. Exit codes: 0 ok, 90 diverged / violation, 1 usage or IO.

## Extending
- new prop kind: a branch in `load_alley` (70_alley.src) + `place prop KIND at=x,y ...` lines in games/alley/alley.dec (generator: games/alley/gen_alley.py).
- new input: a bit in 95_replay.src (`IN_*`, `cam_step`, `in_names`) and a bot/policy that uses it.
- new invariant: `violation()` in 97_swarm.src. New collision rule: `step_ev` / colliders in `load_alley`.
- after any visible change: `tests/run.sh ./eng-read`; re-record `tests/walk.rr` and `golden update` only when the change is intended.

## Flight scene (games/flight + engine/world) and Jolt
Procedural snow/mountain planet (flat patch, infinite noise terrain): `100_terrain` (height, albedo, shadows, clouds), `101_clipmap`
(7-level geometry clipmap, cached), `102_sky` (sky, clouds, haze, bloom, grade), `109_terrtex` (256x256 detail textures, sun relief baked),
`104_font`, `105_flight` (ship + Jolt), `106_flightrender` (particles, cockpit, HUD), `107_flightcli` (fly-* verbs), `108_flyserve`, `130_observe` (state and events in text), `131_check` (fly-check), `132_bots`. `*_view.src` files hold drawing; `headless/sources.txt` lists the sim, which builds without them.
Physics: JoltPhysics v5.2.0 (rigid body + heightfield terrain tile), built deterministic (cross-platform, SSE2 only, no FMA):
`sh jolt/build-jolt.sh` (clones ../jolt-src, builds ../jolt-build/libJolt.a), `sh jolt/build-shim.sh` (the C shim `jx_shim.cpp`), then `./build.sh`.
Forces come from MFL: thrusters, aerodynamics (lift/drag/stall/sideslip, density by altitude, wind), RCS-limited rate controller.
Replays hash the body state; a recording made on one machine verifies on another (tested across two x86-64 machines, builds done independently).
Gotcha: the Jolt world is a process singleton: simulate sequentially from `ship_start()`; render never touches it.
