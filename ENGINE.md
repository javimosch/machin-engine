# machin-engine: architecture and API note

Goal: a game engine whose development loop is cheap for AI agents (tokens x tries), written in machin (MFL). Headless, deterministic,
software-rendered first; Vulkan would be a second renderer behind the same snapshot contract.

## Layers (src/, concatenated by `machin encode src/*.src`, no module system needed)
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
- new prop kind: a branch in `load_alley` (70_alley.src) + `place prop KIND at=x,y ...` lines in alley/alley.dec (generator: alley/gen_alley.py).
- new input: a bit in 95_replay.src (`IN_*`, `cam_step`, `in_names`) and a bot/policy that uses it.
- new invariant: `violation()` in 97_swarm.src. New collision rule: `step_ev` / colliders in `load_alley`.
- after any visible change: `tests/run.sh ./eng-read`; re-record `tests/walk.rr` and `golden update` only when the change is intended.
