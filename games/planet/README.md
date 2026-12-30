# games/planet: an Earth-sized planet on the CPU

Two software renderers of one procedural planet (6,371 km radius): a per-pixel **ray march** (orbit to ground, 0.1-3 s/frame) and a **splat cache** (ground flight, 8-25 ms/frame, desktop app on all cores, no GPU). Programs: `./build-planet.sh native|windows|app` -> `./planet`, `./planet.exe`, `./planet-app.exe`. Tests: `tests/planet.sh` (pinned frame hashes, thread-count independence, `--safe` run). The generic parts live in the opt-in engine modules **engine/splat** (vector maths, LRU brick pool, draw/merge/shade pipeline, trace) and **engine/winapp** (Win32 window shim); this folder keeps the planet itself (`planet.src` height field + ray march, `chart.src` chart, bricks, trees, planner and the hooks the splat module calls, `cli.src`, `app.src`). The notes below were written during the spike and still use the old stage names.

# planet spike A: an Earth-sized planet by software ray marching

Standalone program (no Jolt, no HTTP): `planet.src` + engine/10_png + engine/20_soft. Build: `./build-planet.sh [native|windows]` (windows = `machin build --target windows`, needs zig).
Run: `planet shot --s 0.5 -o x.png` (s = 0 orbit .. 1 ground), `planet flight --out DIR --frames 240 [--from I --to J] [--scale 2]` (one PNG per frame + a hash line each). `viewer.html` plays `out/f_NNNN.png`.

What it does: one procedural height field over a 6,371 km sphere (continents, mountain belts, fine octaves), ray marched per pixel at 352x192 with a slope-safe step. Mote techniques used: one field at every scale, detail added one octave at a time and faded in only while it is larger than a pixel, integer-hash noise, camera position in integer mm (f64 relative maths). Stage A2 added: large continents, soft terrain shadows, a cloud layer. No splats yet (that is stage C).
Measured: 0.1 s/frame in orbit to ~3 s/frame near the ground on one rbm4 core; the Windows exe gives bit-identical frame hashes (checked on ordi-jla: s=0.5 -> d6555c58ecb8595b on both).

## Stage C: splats (splat.src)
`planet splat-shot --s S -o x.png`, `planet splat-flight --out DIR ...` (ground flight: 600 m down to eye height over land, forward 900 m). The planet surface is a cache of splats: bricks of 32x32 points generated on demand in a tangent-plane chart, one level per distance ring (spacing doubles per ring from 5 cm to 100 m, so a splat stays ~2 px), baked with sun and a soft terrain shadow, drawn with a z buffer, 1-pixel hole closing, haze, sky behind. Trees are splat clusters (trunk + ellipsoid canopy) per 12 m cell, cached too. The frame is a pure function of the camera.
Measured (rbm4, one core): cold cache 4-7 s (generate ~1M splats), then **35-55 ms per frame** with the cache, against 1-3 s per frame for the ray march of the same view. ordi-jla: 116 ms cached. Hash of s=1.0 identical on rbm4 and ordi-jla (release and `--safe` builds).
Bug class to remember: `--safe` Windows build caught two things the Linux release build hid (an int64 overflow in the cache hash, and a loop bound reading past a slice); always run a `--safe` build before trusting a new spike.

## Live viewer (stage C)
`planet splat-serve --port 8841` (run from the repo root; machin's Windows target has no networking, so the server is a native build) serves `live.html`: WASD move, Space/C up/down, Shift fast, mouse look (click to capture), arrows look. The page keeps the camera as integers and asks `/f?x=&z=&a=&y=&p=`; the splat cache stays warm in the server (frame ~20-30 ms, ~1 s when entering unseen ground). Perf in this pass: shading moved to one pass per pixel from an id buffer, tone-map table, sky shaded per 2x2 block, cache reset at 3.2M splats. Plan for far-field and orbit: `docs/planet-impostors.md`.

## Desktop app (Windows, CPU only, all cores)
`./build-planet.sh app` -> `planet-app.exe`: a native Win32 window (no GPU, no GL, no SDL: `win_shim.h` is ~100 lines of C with a real window procedure, a StretchDIBits blit, keyboard by polling and mouse look by recentring) around the splat renderer. Cross-built from Linux with `machin build --target windows` (zig). Keys: W A S D, Space/C up/down, Shift fast, click = mouse look (Esc releases), arrows look, 1-8 set the thread count live, H hides the HUD, P saves a PNG. Capped at 60 fps, 10 fps when not focused, so the cores are used when needed, not burned. `--threads N` (default = all logical CPUs), `--selftest N` renders N frames and prints timing + hash (works from a service session too).
Threading (also in the native `planet splat-shot --threads N`): bricks are reserved serially (stable indices) and filled in parallel; the draw runs on N threads into private depth/id buffers merged by (depth, lowest splat index); shading is split in bands. **The frame is bit-identical for any thread count** (checked 1, 2, 4, 8). Goroutines are given numbers and channels only: a struct passed by value to a goroutine arrived garbled, so the camera, sky rows and output travel in globals.
Measured on ordi-jla (i7-2700K, 4 cores / 8 threads, no GPU use): cached frame 49 ms (1 thread), 32 (2), 19 (4), 20 (8); rbm4: cold start 6.3 s -> 1.4 s with 8 threads, cached 49 -> 24 ms.

## Tracing where the time goes (and what it found)
Every frame of the splat renderer records phase times (ns, kept in `g_ph`: plan, trees, fill = brick generation, haze, draw, merge, holes, shade, copy, total, blit) and counters (bricks visible / new, tree cells new, bricks deferred by the budget, runs). Three ways to get them:
- **You play**: the desktop app writes `play-trace.csv` next to the exe every 600 frames and on exit (`--trace FILE`, `--trace ""` to turn off).
- **Scripted fast flight** (fixed 1/30 s steps, 2 m / 30 m / 150 m / 600 m / 1500 m with Shift-speed, 1140 frames): `planet splat-trace --threads 8 [--budget N] --out t.csv` (native) or `planet-app.exe --autofly 1140 --trace t.csv`.
- **Read it**: `python3 games/planet/trace-analyze.py t.csv` (percentiles, per-height table, worst frames with their phase breakdown, correlation with new bricks).
What the first traces showed (rbm4, 8 threads): every frame over 50 ms had newly generated bricks (corr 0.99 between frame time and new bricks); the 700-1700 ms stalls were whole-cache resets at 3.2M splats followed by regenerating ~1000 bricks; steady state spent 14 of 22 ms generating ~10 bricks per frame, with 5-7 shadow evaluations per splat. Fixes, in order: fixed preallocated pools with LRU eviction for bricks and trees (no reset, no growth, no allocation garbage; a brick drawn this frame is never evicted); shadows once per 2x2 / 4x4 / 8x8 block by distance; running amplitude instead of `pow()` per octave and shared lattice products in the noise; trees culled with the camera's ground height; optional **per-frame brick budget** (`--budget N`, app default 16): bricks over budget are drawn from a resident coarser brick and refine over the next frames, trees wait until the terrain under them is there. With budget 0 the frame is a pure function of the camera (same hash for any thread count); with a budget the first frames after a jump are progressively refined.
Measured (autofly script, 8 threads):

| | rbm4 mean / p99 / worst | ordi-jla mean / p99 / worst |
|---|---|---|
| before | 22.1 / 70 / 1737 ms | 25.8 / 44 / 1455 ms |
| after, budget 0 | 8.2 / 15 / 347 ms | 16.9 / 29 / 703 ms |
| after, budget 16 | 8.0 / 16 / 25 ms | 16.1 / 28 / 36 ms |
Remaining cost per frame on ordi-jla: fill 5.9 ms (~1.35 ms per brick per thread), draw 5.8, shade 2.8, merge 1.0.

### First human trace (5,670 frames, all heights 0-4000 m, ordi-jla)
mean 14.5 ms, p99 24.5, worst 65.9; no stall over 100 ms in the render phases. The only long pauses were the trace writer itself: it rebuilt the whole CSV with string concatenation every 600 frames (a visible hitch at frames 4200, 4800, 5400). Fixed: `join` + a background goroutine (flush now ~1.3 ms off the loop), and the trace has a `loop` column (wall time between frames) and `flush_us`, so stalls outside the measured phases are visible. Scripted flight on ordi-jla after the fix: 3000 frames, wall gap mean 18.9 ms, max 36.6 ms, zero stalls over 50 ms.
