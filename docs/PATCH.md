# A patch of a world: `planet patch` and `patch-walk`
`planet patch` cuts a square out of a procedural world (`games/planet`) and writes it as plain files, so that a program with everyday
meshes can show it and let somebody walk on it. `patch-walk` is such a program, over the raster layer ([RASTER.md](RASTER.md)).

    ./build-planet.sh && ./planet patch --world dry --seed 2 -o dry2       # about 3 seconds, 42 MB
    ./build-patch.sh  && ./patch-walk walk dry2                            # a window; or: patch-walk shot dry2 out.png

## planet patch
`-o DIR` and `--world earth|dry|ice|jungle` or a record of your own, `FILE.world` ([WORLDS.md](WORLDS.md)) (default dry; `--kind` is the same), `--seed N`, `--place 0..6` (default 4, dry land),
`--turn N` (another spot of that sort), `--even R` (the middle goes to the nearest dry spot, within 600 m, where the ground inside R metres differs by at
most R / 20; if there is none, to the evenest; `patch.json` then says `even`), `--hour H` (default 16.8), `--size` 64 to 2048 in whole 64s (default 512),
`--texture` (default 2048), `--threads`. The same words give the same bytes, with any number of threads. The last line has one hash over all files.

Metres; x east, y up, z south; 0 0 0 is on the ground in the middle. The planet's curve is in the heights.

| File | What |
| --- | --- |
| `patch.json` | format, size, sun (a direction towards it), a good heading to start with, temperature, the world's `look` (light, sky, mist, ground materials: [WORLDS.md](WORLDS.md)), the grids, SHA-256 of each file |
| `terrain.glb` | the square, 1 m between points, with `ground.png` as its one colour picture |
| `mid.glb`, `far.glb` | the scenery: 8 m and 64 m between points, empty in the middle where the finer one lies |
| `near.height`, `mid.height`, `far.height` | heights in millimetres, 32-bit little endian, west to east, rows north to south |
| `near.ground` and so on | 8 bytes a point: colour (sRGB), water, then the parts of soil, rock, scree and sand (0 to 255) |
| `ground.png`, `material.png` | the square's colour; the four parts as red, green, blue, alpha (alpha is never 0) |
| `instances.json` | what stands on it, one a line |

Nothing stands outside the square. Where a wood would, the colour of `mid` and `far` (also in their `.glb`) is that of its crowns, darker and uneven.
Water: 0 dry, 1 fresh, 2 bank, 3 sea. The grids are `size / step + 1` points wide for the near one; `patch.json` has all three.
Each square metre is cut into two triangles from its north-west to its south-east corner; heights read any other way are off by some centimetres.

An instance: `kind`, `at`, `size` (metres), `yaw` (degrees), `seed` (choose a shape with it), `solid` (radius that stops a walker, 0: none),
`top` (height above which he passes over it), `own`: 0 when it stands there in the planet's own picture too, 1 when it was added for the
close view (`stone`, `dead_tree`, `dead_bush`).

## patch-walk
`walk PATCH`: W A S D, shift runs, a click takes the mouse (or use the arrows), Esc lets it go, Esc again closes. `--seconds N` closes by itself and
prints the pictures a second. `shot PATCH OUT.png` needs no window. `time PATCH` draws 200 without a window and prints what one costs, and how much of it goes into saying what to draw (`--seconds N`: fewer pictures). All three take `--x --z --heading --pitch --eye --width --height --data`.
`--net` draws the ground within about 12 m from a small neural net ([NET-GROUND.md](NET-GROUND.md)); without it nothing changes.
`again PATCH OUT.png` opens the place 12 times and tells the memory held.
`check PATCH` needs no graphics card: 96 walks out of the middle. Patches up to 512 m.

- `land.src` reads a patch and holds the walker's rules, those of `games/planet/walk.src` on the plane. It can be used without the rest.
- `place.src` puts things on it (below).
- `view.src` draws it: a game of its own can take `land.src`, `shapes.src`, `plants.src` and `view.src` and add its own things to the picture.
  To go to another place, between two pictures: `land_open(dir)`, then `open_land_view()`. Both give back what they had taken: do not `free` `ld_h` and
  `ld_g` yourself, and make your own shapes again afterwards (those made after the land's go too).
  Boulders, trees and bushes are drawn with one call a shape (`gp_draw_many`), if the pack has the programs `many` and `manydeep`; else, or with
  `--one-by-one`, one by one: the same picture. After changing `ld_kind` or `ld_t` behind an open view, call `land_rows()`.
- `plants.src` makes the living trees and bushes (conifer, broadleaf, jungle tree, umbrella tree, palm, bush) in three grades: full close by, simpler from
  5 times its height, a few cards from 16 times. Leaves are cards; `shaders/leaf.glsl` cuts them out, for the shadows too. A game with its own copy of the
  shaders needs `leaf.glsl`, `thing.vert`, `thing.frag` and `thingdeep.frag` from here before it shows a green world.
- `shapes.src` makes the meshes at the start: the square in 16 pieces, scenery, boulders, stones, dead trees and bushes, small stones near the eye.
- The ground's four pictures are those the world's record names (`gp_surfaces`, from `ground/` in the data folder); a pack without that folder keeps its `surf.rgba`.
- `materials/*.mat` are programs for [machin-texgen](https://github.com/javimosch/machin-texgen); `build-patch.sh` runs them. There are no photographs.
- `shaders/`: the ground's colour comes from the patch, its detail from the four materials; the higher material wins where two meet.

## Putting things on a patch
`games/patch/place.src`, with `land.src`; no graphics needed. All lengths in metres, `yaw` in degrees as an instance has it.

| Call | What |
| --- | --- |
| `land_ray(px, py, pz, dx, dy, dz, far) (t, what, which)` | how far along a line (direction of length 1) to the first thing. `what`: 0 nothing, 1 ground, 2 a solid thing of the patch (`which`: its place in `ld_kind`), 3 a solid of the game's own (`which`: its id). About 7 us for 150 m |
| `land_ray_ground(...) (t)`, `land_sees(ax, ay, az, bx, by, bz)` | the same against the bare ground; whether the straight way between two points is free |
| `land_even(x, z, reach, r, most) (ex, ez, rise)` | the nearest dry spot where the ground inside `r` differs by at most `most`; if there is none, the evenest. `rise` below 0: no dry spot |
| `land_rise(x, z, r)` | by how much the ground inside `r` differs; below 0: water, too near the edge, or a solid of the game's own is there |
| `land_level(x, z, r, bank) (y)` | makes the disc flat, with a bank round it; gives its height. Rock and scree there become earth, the things there move with the ground |
| `land_clear(x, z, r) (n)` | takes away what stands or lies there; it is kept in `ld_gone_kind` and `ld_gone` until the next call |
| `land_round(x, z, r, top) (id)`, `land_box(x, z, wide, deep, yaw, top) (id)` | a solid that stops the walker (`land_walk`, `land_inside`) and lines; `top`: metres above the ground at its middle |
| `land_unsolid(id)` | takes it away, also while playing; the id is given out again |

A camp, before the picture is made (`open_land_view` builds the ground from the heights, so level and clear first; solids can change at any time):

    land_open(dir)
    x, z, rise := land_even(0.0, 0.0, 100.0, 8.0, 0.6)
    y := land_level(x, z, 8.0, 5.0)
    n := land_clear(x, z, 8.0)
    hut := land_box(x, z, 5.0, 3.0, 30.0, 2.4)      // draw the hut's shape at x, y, z
    open_land_view()

On a whole planet `world_even(u, reach, r, most) (b, rise)` (games/planet/walk.src) finds such a spot from a direction `u`.
Solids are upright and as wide at the top as at the foot: a line can meet a boulder a little beside its drawn edge. `tests/place.sh` checks all this.

Not there yet: the depth of water (every lake and sea counts as deep), living trees (drawn as dead ones), a horizon beyond 8 km.
