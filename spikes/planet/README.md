# planet spike A: an Earth-sized planet by software ray marching

Standalone program (no Jolt, no HTTP): `planet.src` + engine/10_png + engine/20_soft. Build: `spikes/planet/build.sh [native|windows]` (windows = `machin build --target windows`, needs zig).
Run: `planet shot --s 0.5 -o x.png` (s = 0 orbit .. 1 ground), `planet flight --out DIR --frames 240 [--from I --to J] [--scale 2]` (one PNG per frame + a hash line each). `viewer.html` plays `out/f_NNNN.png`.

What it does: one procedural height field over a 6,371 km sphere (continents, mountain belts, fine octaves), ray marched per pixel at 352x192 with a slope-safe step. Mote techniques used: one field at every scale, detail added one octave at a time and faded in only while it is larger than a pixel, integer-hash noise, camera position in integer mm (f64 relative maths). Stage A2 added: large continents, soft terrain shadows, a cloud layer. No splats yet (that is stage C).
Measured: 0.1 s/frame in orbit to ~3 s/frame near the ground on one rbm4 core; the Windows exe gives bit-identical frame hashes (checked on ordi-jla: s=0.5 -> d6555c58ecb8595b on both).
