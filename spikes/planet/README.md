# planet spike A: an Earth-sized planet by software ray marching

Standalone program (no Jolt, no HTTP): `planet.src` + engine/10_png + engine/20_soft. Build: `spikes/planet/build.sh [native|windows]` (windows = `machin build --target windows`, needs zig).
Run: `planet shot --s 0.5 -o x.png` (s = 0 orbit .. 1 ground), `planet flight --out DIR --frames 240 [--from I --to J] [--scale 2]` (one PNG per frame + a hash line each). `viewer.html` plays `out/f_NNNN.png`.

What it does: one procedural height field over a 6,371 km sphere (continents, mountain belts, fine octaves), ray marched per pixel at 352x192 with a slope-safe step. Mote techniques used: one field at every scale, detail added one octave at a time and faded in only while it is larger than a pixel, integer-hash noise, camera position in integer mm (f64 relative maths). Stage A2 added: large continents, soft terrain shadows, a cloud layer. No splats yet (that is stage C).
Measured: 0.1 s/frame in orbit to ~3 s/frame near the ground on one rbm4 core; the Windows exe gives bit-identical frame hashes (checked on ordi-jla: s=0.5 -> d6555c58ecb8595b on both).

## Stage C: splats (splat.src)
`planet splat-shot --s S -o x.png`, `planet splat-flight --out DIR ...` (ground flight: 600 m down to eye height over land, forward 900 m). The planet surface is a cache of splats: bricks of 32x32 points generated on demand in a tangent-plane chart, one level per distance ring (spacing doubles per ring from 5 cm to 100 m, so a splat stays ~2 px), baked with sun and a soft terrain shadow, drawn with a z buffer, 1-pixel hole closing, haze, sky behind. Trees are splat clusters (trunk + ellipsoid canopy) per 12 m cell, cached too. The frame is a pure function of the camera.
Measured (rbm4, one core): cold cache 4-7 s (generate ~1M splats), then **35-55 ms per frame** with the cache, against 1-3 s per frame for the ray march of the same view. ordi-jla: 116 ms cached. Hash of s=1.0 identical on rbm4 and ordi-jla (release and `--safe` builds).
Bug class to remember: `--safe` Windows build caught two things the Linux release build hid (an int64 overflow in the cache hash, and a loop bound reading past a slice); always run a `--safe` build before trusting a new spike.

## Live viewer (stage C)
`planet splat-serve --port 8841` (run from the repo root; machin's Windows target has no networking, so the server is a native build) serves `live.html`: WASD move, Space/C up/down, Shift fast, mouse look (click to capture), arrows look. The page keeps the camera as integers and asks `/f?x=&z=&a=&y=&p=`; the splat cache stays warm in the server (frame ~20-30 ms, ~1 s when entering unseen ground). Perf in this pass: shading moved to one pass per pixel from an id buffer, tone-map table, sky shaded per 2x2 block, cache reset at 3.2M splats. Plan for far-field and orbit: `docs/planet-impostors.md`.
