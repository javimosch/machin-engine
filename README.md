# machin-engine (eng-read): headless deterministic software-3D engine seed, in machin
A decor-plan reader and software renderer written in machin (MFL, >= 0.153). 352x192, integer pixel path, no GPU.
Scene source of truth: `games/alley/alley.dec` (decor source; `place prop ...` lines, composed plan in `games/alley/out`).

    ./build.sh                                   # -> ./eng-read (about 1 s)
    eng-read street games/alley/alley.dec games/alley/out [--tick N] [--cam x,y,z,yaw,pitch] [--scale 4] -o out.png
    eng-read street ... run --ticks N --hash-every K      # headless, frame hash every K ticks
    eng-read record games/alley/alley.dec games/alley/out -o run.rr [--ticks N] [--every K]   # scripted bot -> input journal + checkpoints
    eng-read verify run.rr games/alley/alley.dec games/alley/out       # exit 0 verified / 90 diverged (first_divergent_tick, what)
    eng-read golden update|check tests/golden games/alley/alley.dec games/alley/out   # golden PNGs + hashes; exit 90 + diff_*.png on mismatch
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

## For agents
`eng-read guide` (`--human` for markdown) explains the model and the loop; `eng-read help-json` lists every command, flag and exit code. Errors are typed JSON and the exit status equals `error.code` (80 to 95; 90 means a check failed, such as a divergence).

## Headless first
What happened is answered in text, pictures are only for how it looks:

    eng-read fly-trace --scn land --bot lswalk --ticks 401 --events   # what happened, and why
    eng-read fly-check games/flight/checks/enemy-walk-5m.check        # expectations on state and events
    ./build-headless.sh && ./eng-sim fly-check ...                     # the sim alone, no renderer

## Layout
    engine/          game-agnostic: png, software raster, r3d, glb loader, font, flipbook FX (120_fx), skinned rigs (130_skin)
    engine/world/    terrain, clipmap, sky, water, trees, grass (procedural world; the height function is still this world's)
    games/flight/    the spaceship game: Jolt ship, landing, eject, on-foot FPS, enemies/tank, C4, destruction, HUD, viewer server,
                     scenarios (games/flight/scenarios/*.dec -> plans/). Also holds the `Ship` state struct every system hangs off.
    games/alley/     the first-stage demo: decor alley scene, replay/verify/golden/swarm tools (src/), alley.dec, out/ plan
    app/50_main.src  the one CLI entry that routes to both games
    assets/ jolt/ tests/ data(not committed)
`build.sh` concatenates every `*.src` under `engine games app` (sorted by path) into one binary, `eng-read`; both games live in it.
Rule of thumb: engine/ code must not mention flight or alley names; a game may use anything in engine/. (Not enforced yet: the replay tools in games/alley/src are used by flight too, and `Ship` is a game struct.)

## Setup (fresh machine)
1. machin >= 0.153 on PATH, a C/C++ compiler, cmake, git.
2. Clone next to other repos, e.g. `~/ai/machin-engine`.
3. Physics (needed by the flight/FPS game, not by the alley reader): `sh jolt/build-jolt.sh` once. It clones JoltPhysics v5.2.0 into `../jolt-src` and builds `../jolt-build/libJolt.a` (cross-platform deterministic). Override with `JOLT_SRC` / `JOLT_BUILD` if you already have them.
4. `./build.sh` -> `./eng-read` (the C shim `jolt/libjxshim.a` is built on first use).
5. Data (not committed): `./data` (and the link `games/data -> ../data`, already in git) must hold `world/` (terroir world), `fx/smoke_a.png`(+json) and `glb/{ped_coat,shop_a,shop_b}.glb`. Only the alley tests need it; link or copy it in (`ln -s /path/to/data data`).
6. `tests/run.sh ./eng-read` -> all checks pass (alley checks need `./data`; the flight/FPS ones do not).
7. Audio (not committed, 8 wav loops): `assets/audio/render.sh` renders them from `flight.ref` with refrain; without them the viewer plays only its procedural SFX. The FX flipbooks (`assets/fx/*.png`) are committed.
8. Live viewer: `./eng-read fly-serve x y --port 8821` then open http://127.0.0.1:8821/ (Esc = menu: Start -> Land spike / Air spike).

## Licence and third-party
Code: MIT (see LICENSE). `assets/skin/humanoid.skin`: from machin-carto-bauges (MIT). `assets/fx/*` are flipbooks baked with etincelle (PolyForm Noncommercial; sources in `assets/fx/land.fx`). Physics: JoltPhysics v5.2.0 (MIT), fetched by `jolt/build-jolt.sh`, not vendored. The two sample scenarios under `games/flight/scenarios/` are demos of the `.dec` scenario format (decor). AMD FSR (optional): `engine/vk/fsr.h` is ours, AMD's libraries are fetched by `tools/fsr/fetch.sh` and carry their own licence (`tools/fsr/NOTICE.md`).
