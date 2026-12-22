# machin-engine (eng-read): headless deterministic software-3D engine seed, in machin
A decor-plan reader and software renderer written in machin (MFL, >= 0.153). 352x192, integer pixel path, no GPU.
Scene source of truth: `alley/alley.dec` (decor source; `place prop ...` lines, composed plan in `alley/out`).

    ./build.sh                                   # -> ./eng-read (about 1 s)
    eng-read street alley/alley.dec alley/out [--tick N] [--cam x,y,z,yaw,pitch] [--scale 4] -o out.png
    eng-read street ... run --ticks N --hash-every K      # headless, frame hash every K ticks
    eng-read record alley/alley.dec alley/out -o run.rr [--ticks N] [--every K]   # scripted bot -> input journal + checkpoints
    eng-read verify run.rr alley/alley.dec alley/out       # exit 0 verified / 90 diverged (first_divergent_tick, what)
    eng-read golden update|check tests/golden alley/alley.dec alley/out   # golden PNGs + hashes; exit 90 + diff_*.png on mismatch
    tests/run.sh ./eng-read                                # 7 checks: record, verify, committed recording, tamper input, tamper scene, golden ok, golden failure report

    eng-read explain run.rr ALLEY PLAN --tick N [--window W] [--why FWD|STRAFE_L|...] [--entities 1]   # state, refusals, causal log
    eng-read diff run.rr ALLEY PLAN --from A --to B     # camera and entity deltas
    eng-read snapshot run.rr ALLEY PLAN --tick N -o s.txt; eng-read resume s.txt run.rr ALLEY PLAN   # rewind point, checked against checkpoints
    eng-read shot-at run.rr ALLEY PLAN --tick N -o out.png   # screenshot at a replay point
    eng-read profile run.rr ALLEY PLAN --tick N           # per-stage ms
    eng-read swarm ALLEY PLAN --seeds N --ticks T --procs P --out DIR   # parallel seeded runs, invariants, failing seeds saved as .rr (exit 90 on violation)

The agent loop in one go: `swarm` reports seed 28 walked out of the lane at tick 1057 and saves seed_28.rr -> `explain` shows the
camera and that no collider was near -> fix the scene (end caps) -> `swarm` is clean (this is how the lane's open ends were found and closed).

A run is a pure function of (scene text, plan text, input bitmasks): camera state is integers, frames render only at checkpoints.
Replay file: text, run-length input bitmasks, scene/plan text hashes, a camera-state hash and a 64-bit frame hash per checkpoint.
Determinism: same results on different x86-64 machines (goldens recorded on one pass on another).
Needs `./data` -> a dir containing world/ (terroir world), fx/smoke_a.png(+json), glb/{ped_coat,shop_a,shop_b}.glb (not committed; MT-tool outputs, noncommercial licences).

Benchmark: bench/RESULTS.md. Architecture: ENGINE.md.

Flight: `eng-read fly-shot --tick N -o f.png`, `fly-trace --bot follow|land|stall`, `fly-record/fly-verify/fly-golden`, `fly-serve` (live, parallel renderers). Needs Jolt (ENGINE.md).

## Setup (fresh machine)
1. machin >= 0.153 on PATH, a C/C++ compiler, cmake, git.
2. Clone next to other repos, e.g. `~/ai/machin-engine`.
3. Physics (needed by the flight/FPS game, not by the alley reader): `sh jolt/build-jolt.sh` once. It clones JoltPhysics v5.2.0 into `../jolt-src` and builds `../jolt-build/libJolt.a` (cross-platform deterministic). Override with `JOLT_SRC` / `JOLT_BUILD` if you already have them.
4. `./build.sh` -> `./eng-read` (the C shim `jolt/libjxshim.a` is built on first use).
5. Data (not committed): `./data` must hold `world/` (terroir world), `fx/smoke_a.png`(+json) and `glb/{ped_coat,shop_a,shop_b}.glb`. Only the alley tests need it; link or copy it in (`ln -s /path/to/data data`).
6. `tests/run.sh ./eng-read` -> all checks pass (alley checks need `./data`; the flight/FPS ones do not).
7. Live viewer: `./eng-read fly-serve x y --port 8821` then open http://127.0.0.1:8821/ (Esc = menu: Start -> Land spike / Air spike).

## Licence and third-party
Code: MIT (see LICENSE). `assets/skin/humanoid.skin`: from machin-carto-bauges (MIT). `assets/fx/*` are flipbooks baked with etincelle (PolyForm Noncommercial; sources in `assets/fx/land.fx`). Physics: JoltPhysics v5.2.0 (MIT), fetched by `jolt/build-jolt.sh`, not vendored. The two sample scenarios under `scenarios/` are demos of the `.dec` scenario format (decor).
