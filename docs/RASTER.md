# The Vulkan raster layer

`engine/vk/gp.h` draws meshes, boxes, grids, particles and letters with two shadow maps, a sky painted once and 4x MSAA
(or AMD FSR, see [FSR.md](FSR.md)). It is optional and
view only: nothing of a picture enters a sim, and `eng-read` builds and runs without them.

```sh
./build-raster.sh example                 # ./raster and raster.d/shaders
./raster shot raster.d a.png              # one still, no window
tests/raster.sh                           # after touching the layer
```

Needs the Vulkan headers, the X11 headers on Linux, and `glslangValidator`. Every library is loaded at run time.

## What a program using it provides
A folder, given to `gp_open`:

| File | What |
| --- | --- |
| `shaders/uniforms.txt` | the programs, their kinds and their numbers |
| `shaders/NAME.vert.spv`, `NAME.frag.spv` | one pair per program; `NAME.m.*` too for the FSR way |
| `mesh/NAME.swm`, `mesh/NAME.tab` | shapes (`gp_mesh`; `gp_mesh_from(ptr, bytes)` takes the same bytes from memory) and rows of 8 numbers (`gp_table`) |

`shaders/uniforms.txt`, one program per line followed by one line per number. Names have at most 15 letters; blank lines and lines starting with `#` are comments; any other line that is not understood is an error, as is a number that does not lie wholly inside its program's block:

```
program NAME SIZE ? MOTION words...
NAME OFFSET float|vec2|vec3|vec4|mat3|mat4 COUNT        (COUNT 0: not an array)
```

SIZE is the bytes of its uniform block (at most 1600), the next field is read and unused, MOTION 1 means the block is given
twice (now and one picture ago). The words:

- what it draws: `mesh` (default) `full` (one triangle over the picture) `grid` `dust` (instanced quads, `gp_puffs`)
  `boxes` (36 vertices per row of table 0) `strip` (four corners) `points` (table 1) `text` (one program only)
- how: `depth` (shadow maps only) `bake` (paints a sky) `atopen` (painted once by `gp_open`) `glow` (blended, leaves depth)
  `cull` `nocolor`
- `bones`: its vertex shader reads the bones given by `gp_bones` (below)
- `w=N`: how long it takes to build against the others; the slowest are built first.

Single lines: `font FILE.ttf` (letters; needs a build with `STB=`), `surfaces FILE LAYERS` (square RGBA8 layers, one file,
binding 7), `more FILE` (a second such file, at binding 9), `data FILE` (32-bit words, a read-only storage buffer at binding 8 for fragment shaders; read again by
`gp_reload`), `grid X Y` (the grid's size, default 150 190).

Bindings, set 0: 0 the program's numbers, 1 the sky, 2 the small (moving) shadow map, 3 the large (still) one, 4 and 5 the
second sky and shadows (`gp_second`), 6 the letter sheet, 7 the surfaces, 8 the data, 9 the more data, 10 the bones (vertex shaders of programs with the word `bones`).

## Bones
A skinned shape's bones do not have to fit the 1600 bytes. A `mesh` program with the word `bones` reads up to **128**, 48 bytes each, from a buffer of their own:

```
program skin 144 1 0 mesh bones
```
```glsl
layout(std140, set = 0, binding = 10) uniform B_ { vec4 bone[384]; };   // three rows a bone: bone[3 * k], + 1, + 2
```

`gp_bones(ptr, n)` gives them: n bones (1 to 128) of twelve 32-bit floats, three rows of four, the place last in each row. They hold for every later `gp_draw` of a program with the word, in any pass and in the next pictures, until the next call; what several draws share is written once a picture. A mesh's weights and bone numbers are its attributes 3 and 4 (four bytes each).

- It returns -1 and keeps the old ones when n is out of range or no program has the word. `gp_draw` returns -1 when no bones were given yet, or when the picture's 4 MB are full: 681 sets of 128, more of smaller ones.
- Bones past n are not defined: a mesh must not name them.
- With MOTION 1, the `.m` shader declares `vec4 bone[768]`: from `bone[384]` on are the same thing's bones one picture ago. Each draw then writes its own set.
- `gp_override` does not reach them. Adding or removing the word wants a restart, not a reload.
- Without the word in `uniforms.txt` nothing is made and nothing changes. With it: 8 MB.

A few bones still fit among a program's own numbers (33 would fill them). The example draws a shape of 128 both ways: `./raster shot raster.d a.png --bones whole` and `--bones parts` give the same picture (`tools/raster/example/bones`).

## Bloom (opt-in)

One line in `uniforms.txt` turns it on:

```
bloom [STRENGTH [THRESHOLD [RADIUS]]] [film|gamma]      # defaults 0.25 1.5 2 film
```

The numbers are those of a scene file's `bloom` line ([SCENE.md](SCENE.md#bloom)); RADIUS is in percent of the picture's height. With the line, the program's side of the contract changes:

- **Its shaders write linear light**, above 1 where something is bright, with no tone curve or gamma of their own. That goes for the sky bake, the sky, `gp_clear` and glow (blended) programs too. The layer draws into half floats, blurs what is over the threshold, adds it and then runs the curve: `film` is the scene tool's, `gamma` only the screen's gamma (what a shader that clamped and applied `pow(c, 1.0/2.2)` showed before).
- The folder also needs `shaders/bloom.comp.spv`, compiled from `engine/vk/bloom.comp`.
- Words and boxes are drawn after it, over the finished picture: they neither bloom nor pass the curve, and are not multisampled.
- FSR is not used (`gp_smooth` stays 0).

While running, `eng draw set bloom STRENGTH [THRESHOLD [RADIUS]]` tries other numbers, `eng draw unset bloom` goes back, and `eng draw reload` takes a changed line or `bloom.comp.spv`. Adding or removing the line wants a restart. Without the line nothing changes.

Cost, the example drawn off screen on a Windows PC with a Radeon RX 6600, 2000 pictures twice over: a picture took 0.14 to 0.16 ms without and 0.40 ms with at 960x540 (+0.25 ms, +39 MB on the card), 0.25 ms without and 1.10 ms with at 1920x1080 (+0.85 ms, +111 MB). Tried with the scene tool's window (Windows), and off screen with the example (llvmpipe, Windows); not with a window of the example itself.

The example has a second folder with it, `raster.d/bloom`: `./raster shot raster.d a.png --bloom`, or `./raster draw raster.d/bloom` to stay running.

## A frame
`gp_begin`, `gp_pass(0|1|2)` with `gp_set` / `gp_draw` / `gp_puffs`, letters
and boxes, `gp_end(path or "")`. `tools/raster/50_main.src` is the worked example.

## Limits
32 programs, 32 numbers a program, 256 meshes, 128 bones a shape.
Tried: the off-screen path on llvmpipe. Not yet tried here: a window, Windows, FSR, the `strip` and `points` kinds.
