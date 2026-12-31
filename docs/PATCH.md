# A patch of a world: `planet patch` and `patch-walk`
`planet patch` cuts a square out of a procedural world (`games/planet`) and writes it as plain files, so that a program with everyday
meshes can show it and let somebody walk on it. `patch-walk` is such a program, over the raster layer ([RASTER.md](RASTER.md)).

    ./build-planet.sh && ./planet patch --world dry --seed 2 -o dry2       # about 3 seconds, 42 MB
    ./build-patch.sh  && ./patch-walk walk dry2                            # a window; or: patch-walk shot dry2 out.png

## planet patch
`-o DIR` and `--world earth|dry|ice|jungle` (default dry; `--kind` is the same), `--seed N`, `--place 0..6` (default 4, dry land),
`--turn N` (another spot of that sort), `--hour H` (default 16.8), `--size` 64 to 2048 in whole 64s (default 512),
`--texture` (default 2048), `--threads`. The same words give the same bytes, with any number of threads. The last line has one hash over all files.

Metres; x east, y up, z south; 0 0 0 is on the ground in the middle. The planet's curve is in the heights.

| File | What |
| --- | --- |
| `patch.json` | format, size, sun (a direction towards it), a good heading to start with, temperature, the grids, SHA-256 of each file |
| `terrain.glb` | the square, 1 m between points, with `ground.png` as its one colour picture |
| `mid.glb`, `far.glb` | the scenery: 8 m and 64 m between points, empty in the middle where the finer one lies |
| `near.height`, `mid.height`, `far.height` | heights in millimetres, 32-bit little endian, west to east, rows north to south |
| `near.ground` and so on | 8 bytes a point: colour (sRGB), water, then the parts of soil, rock, scree and sand (0 to 255) |
| `ground.png`, `material.png` | the square's colour; the four parts as red, green, blue, alpha (alpha is never 0) |
| `instances.json` | what stands on it, one a line |

Water: 0 dry, 1 fresh, 2 bank, 3 sea. The grids are `size / step + 1` points wide for the near one; `patch.json` has all three.
Each square metre is cut into two triangles from its north-west to its south-east corner; heights read any other way are off by some centimetres.

An instance: `kind`, `at`, `size` (metres), `yaw` (degrees), `seed` (choose a shape with it), `solid` (radius that stops a walker, 0: none),
`top` (height above which he passes over it), `own`: 0 when it stands there in the planet's own picture too, 1 when it was added for the
close view (`stone`, `dead_tree`, `dead_bush`).

## patch-walk
`walk PATCH`: W A S D, shift runs, a click takes the mouse (or use the arrows), Esc lets it go, Esc again closes. `--seconds N` closes by itself and
prints the pictures a second. `shot PATCH OUT.png` needs no window. `time PATCH` draws 200 without a window and prints what one costs. All three take `--x --z --heading --pitch --eye --width --height --data`.
`check PATCH` needs no graphics card: 96 walks out of the middle. Patches up to 512 m.

- `land.src` reads a patch and holds the walker's rules, those of `games/planet/walk.src` on the plane. It can be used without the rest.
- `shapes.src` makes the meshes at the start: the square in 16 pieces, scenery, boulders, stones, dead trees and bushes, small stones near the eye.
- `materials/*.mat` are programs for [machin-texgen](https://github.com/javimosch/machin-texgen); `build-patch.sh` runs them. There are no photographs.
- `shaders/`: the ground's colour comes from the patch, its detail from the four materials; the higher material wins where two meet.

Not there yet: the depth of water (every lake and sea counts as deep), living trees (drawn as dead ones), a horizon beyond 8 km.
