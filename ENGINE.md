# machin-engine: architecture and API note

Goal: a game engine whose development loop is cheap for AI agents (tokens x tries), written in machin (MFL). Headless, deterministic,
software-rendered. A Vulkan renderer is planned as a second renderer behind the same snapshot contract; what is here today is
`engine/vk/fsr.h` a host for offline stills (`engine/vk/still.h`) and a first version of the raster layer (`engine/vk/gp.h`). Direction: [docs/VISION.md](docs/VISION.md), [docs/NORTH-STAR.md](docs/NORTH-STAR.md), [docs/ROADMAP.md](docs/ROADMAP.md).

## Sim and view
The sim is integer state stepped from inputs; drawing only reads it. `*_view.src` and render files hold drawing, `headless/sources.txt`
lists what builds without them (`build-headless.sh` -> `eng-sim`). Behaviour is asked in text (`games/flight/130_observe.src`,
`131_check.src`), so an agent needs a still only for how something looks.

## Layers
`build.sh` concatenates every `*.src` under `engine games app` (no module system); the numbers in file names only sort them.

| where | role |
|---|---|
| `engine/` | CLI errors, PNG, software raster and r3d, glTF loader, font, flipbook FX, skinned rigs, input journal and replay runner ([docs/JOURNAL.md](docs/JOURNAL.md)): names no game |
| `engine/world/` | terrain, clipmap, sky, water, trees, grass, terrain textures |
| `engine/vk/` | `fsr.h`, `still.h`, `gp.h`: optional, view only ([docs/FSR.md](docs/FSR.md), [docs/STILL.md](docs/STILL.md), [docs/RASTER.md](docs/RASTER.md)); `gp.h` with `engine/08_draw.src` also makes the draw loop ([docs/DRAW.md](docs/DRAW.md)) |
| `games/flight/` | the flight and on-foot game, scenarios, check files |
| `games/alley/` | the first-stage demo: decor scene reader, frame pipeline, replay, explain, swarm |
| `app/`, `headless/` | command catalog and router; the sim-only entry |
| `tools/` | `eng` (the build loop; `phone/` is its phone check) `still` (Vulkan stills) and `raster` (the layer's example scene), each its own binary; FSR fetch and test |

## The contract
A run = f(scene text, plan text, input bitmasks). Camera state is integers (1/16 cm, 1/100 degree). Frames render only at checkpoints,
so verify, explain and swarm do not need a GPU or a window. Nothing in the sim reads a clock or an unseeded random source.
Gotchas learned: anything allocated inside `arena {}` (strings, slices, caches assigned into outer slices) is freed at its end: hash outside, and prewarm caches at load (a lazily filled skinned-pose cache inside render corrupted frames until prewarmed); `:=` is function-scoped (no redeclare with another type);
no nested slice literals; struct params are copies (return the struct).

## CLI
`eng-read help-json` lists every command, flag and exit code; `eng-read guide` explains the loop. Errors are typed JSON, exit status =
`error.code` (80 to 95; 90 = divergence or failed check). Each command has a row in `app/10_catalog.src`.

## Extending the alley demo
- new prop kind: a branch in `load_alley` (70_alley.src) + `place prop KIND at=x,y ...` lines in games/alley/alley.dec (generator: games/alley/gen_alley.py).
- new input: a bit in 95_replay.src (`IN_*`, `cam_step`, `in_names`) and a bot/policy that uses it.
- new invariant: `violation()` in 97_swarm.src. New collision rule: `step_ev` / colliders in `load_alley`.
- after any visible change: `tests/run.sh ./eng-read`; re-record `tests/walk.rr` and `golden update` only when the change is intended.

## Flight scene (games/flight + engine/world) and Jolt
Procedural snow/mountain planet (flat patch, infinite noise terrain): `100_terrain` (height, albedo, shadows, clouds), `101_clipmap`
(7-level geometry clipmap, cached), `102_sky` (sky, clouds, haze, bloom, grade), `109_terrtex` (256x256 detail textures, sun relief baked),
`105_flight` (ship + Jolt), `106_flightrender` (particles, cockpit, HUD), `107_flightcli` (fly-* verbs), `108_flyserve`, `130_observe` (state and events in text), `131_check` (fly-check), `132_bots`. `*_view.src` files hold drawing; `headless/sources.txt` lists the sim, which builds without them.
Physics: JoltPhysics v5.2.0 (rigid body + heightfield terrain tile), built deterministic (cross-platform, SSE2 only, no FMA):
`sh jolt/build-jolt.sh` (clones ../jolt-src, builds ../jolt-build/libJolt.a), `sh jolt/build-shim.sh` (the C shim `jx_shim.cpp`), then `./build.sh`.
Forces come from MFL: thrusters, aerodynamics (lift/drag/stall/sideslip, density by altitude, wind), RCS-limited rate controller.
Replays hash the body state; a recording made on one machine verifies on another (tested across two x86-64 machines, builds done independently).
Gotcha: the Jolt world is a process singleton: simulate sequentially from `ship_start()`; render never touches it.
