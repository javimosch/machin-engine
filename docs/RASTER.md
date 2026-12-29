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
| `mesh/NAME.swm`, `mesh/NAME.tab` | shapes (`gp_mesh`) and rows of 8 numbers (`gp_table`) |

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
- `w=N`: how long it takes to build against the others; the slowest are built first.

Single lines: `font FILE.ttf` (letters; needs a build with `STB=`), `surfaces FILE LAYERS` (square RGBA8 layers, one file,
binding 7), `more FILE` (a second such file, at binding 9), `data FILE` (32-bit words, a read-only storage buffer at binding 8 for fragment shaders; read again by
`gp_reload`), `grid X Y` (the grid's size, default 150 190).

Bindings, set 0: 0 the program's numbers, 1 the sky, 2 the small (moving) shadow map, 3 the large (still) one, 4 and 5 the
second sky and shadows (`gp_second`), 6 the letter sheet, 7 the surfaces, 8 the data, 9 the more data.

## A frame
`gp_begin`, `gp_pass(0|1|2)` with `gp_set` / `gp_draw` / `gp_puffs`, letters
and boxes, `gp_end(path or "")`. `tools/raster/50_main.src` is the worked example.

## Limits
32 programs, 32 numbers a program, 96 meshes.
Tried: the off-screen path on llvmpipe. Not yet tried here: a window, Windows, FSR, the `strip` and `points` kinds.
