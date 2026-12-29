# A scene file into a lit picture: `tools/scene`

You write a short text file, and get a well-lit picture of it in seconds, or a window to fly through it. The program and its shaders are built once; a new scene only sends a few dozen kilobytes to the card: no compile, no bake. View only: nothing of it enters the sim or `world_hash`.

```sh
./build-scene.sh                                          # -> ./scene (and its shaders, and the window program)
./scene check  tools/scene/example/office.scene           # parse only, no card
./scene render tools/scene/example/office.scene -o a.jpg --quality draft
```

To make a picture from a reference: read the reference, write the file, render a `draft`, look, edit, and repeat; render `good` or `best` at the end. `scene parts` lists the ready-made parts, `scene guide` the format, `scene help-json` the commands and exit codes. A wrong line is named: `office.scene: line 12: desk does not take 'colour'`.

## On a test PC with a graphics card

```sh
export SCENE_SSH=user@testpc  SCENE_DIR=C:/Users/NAME/scene    # never in a repo
TARGET=windows ./build-scene.sh                                # needs zig
./scene push                                                   # once per build
./scene render my.scene -o a.jpg                               # from then on: only the scene travels, only a JPEG returns
./scene view my.scene                                          # a window on that PC; run again after an edit: it takes it
./scene view --shot now.jpg                                    # what the window shows
./scene view --stop
```

`render` needs no window and runs over plain ssh. `view` starts the window with a scheduled task that is deleted at once, so somebody must be logged in. Unset `SCENE_SSH` (or give `--local`) and everything runs on this machine; with only a software driver a still takes minutes.

## The file

One thing per line, `#` starts a comment. Metres, y up. x grows to the right (east) and z away (north) from a camera that looks north. Headings grow to the right: 0 north, 90 east.

| Line | Meaning |
| --- | --- |
| `room W D H` | a room centred on 0 0, floor at y 0. Without it: an endless floor under the sky |
| `wall COLOUR [plain\|brick\|wood\|tiles] [north\|south\|east\|west]` | all walls, or one |
| `floor COLOUR [planks\|tiles\|carpet\|wood\|plain] [gloss G]`, `ceiling COLOUR` | |
| `window WALL at A size W H sill S [light K] [frame off]` | a hole that lets the sky in; `at` is x on north and south walls, z on east and west |
| `sun AZIMUTH ELEVATION STRENGTH [COLOUR]` | azimuth is the heading towards the sun. In a room it comes in through windows only. 5 to 12 is usual |
| `sky COLOUR [STRENGTH]` | what the windows see and give (default strength 4) |
| `light area at X Y Z size W H [face down\|up\|north\|...] [power P] [color C]` | a soft panel |
| `light point at X Y Z [power P] [color C]` | a small ball of light (default power 3) |
| `camera eye X Y Z look X Y Z [level] [lens MM] [exposure STOPS]` | or `heading H pitch P` instead of `look`. `level` keeps verticals upright. Lens in mm on a 36 mm wide frame, default 28 |
| `PART at X Z` or `at X Y Z` `[on PART] [turn DEG] [size W H D] [color C] [color2 C] [style S] [seed N]` | `at` is the middle of the part's foot. At turn 0 its front faces south, towards a camera that looks north. `on desk` puts it on the last desk above |
| `mesh FILE.obj at X Y Z [scale K] [turn DEG] [color C] [gloss G]` | your own triangles, flat shaded; the path is from the scene file's folder |
| `bloom [STRENGTH] [threshold N] [radius N]` | bright light bleeds softly (see [Bloom](#bloom)). Off without the line |

Parts: `desk table chair monitor laptop keyboard shelf plank lamp plant sofa armchair bed cabinet rug picture door curtain mug books box cylinder sphere tower tree`. `lamp` takes `style floor|desk|ceiling|pendant` and `power P`; `shelf` and `plank` take `fill 0..1`; `box`, `cylinder` and `sphere` take `gloss G`, `emit E` (it glows), and `round R` with `tilt DEG` (box) or `top D` (cylinder). Colours are `#rrggbb` or a name from `scene parts`.

Exposure is automatic; `exposure` moves it by stops.

## Shapes and copies

```
define stool
  cylinder at 0 0 size 0.34 0.04 color oak
  box at 0 0 size 0.05 0.45 0.05 color charcoal
end
place stool at -1 0.5
place stool at 0.6 0.5 turn 60 scale 1.2
mug on stool at 0.6 0.5
```

`define NAME`, part and `mesh` lines around the shape's own 0 0 0 (`on desk` works among them), `end`. Then:

| Line | Meaning |
| --- | --- |
| `place NAME at X Z \| at X Y Z [on ground\|PART] [turn DEG] [scale S]` | a copy; `S` from 0.01 to 100 |
| `scatter NAME COUNT [near X Z [RADIUS]] [scale SMALLEST LARGEST] [seed N]` | outdoors: copies on the ground, each turned its own way (`scale 0.85 1.15`); not in water, on bare rock or on a face |

A shape is defined above the lines that place it. `place`, `scatter`, `light`, `window`, `tower`, `on ground` and another `define` cannot stand inside; a shape's lamps come with every copy, and a `tree` inside one is built into it. Materials, patterns and shadows are those of the same parts written out by hand; wood grain turns with the copy.

A room with no copy in it is drawn by the same walk as before; one with copies by a second build of the shaders. A shape is kept once, with its own tree of boxes, and a copy is one record of 64 bytes among the other things of the world (the ray is turned into the shape's coordinates and walks its tree). The same is done, without asking, for repeated `.glb` meshes (one shape a file and colour), scattered rocks (one a mesh, stone and tint), and trees: three ready shapes a kind, detail and tint (more for a tree several times taller or shorter than usual), scaled to each tree's height. Two trees of a scatter may therefore share their leaves; their places, heights, widths and turns are their own.

The limits, each named with its line when a file passes it: **300,000 pieces** (a part's box, a mesh triangle, a copy; a shape's own pieces count once however often it stands), **100,000 copies**, **1000 shapes**. A `scatter` line places at most 4000.

## Materials

```
material oak   planks.mat
material wall  brick.mat seed 3 tile 1.2 set soot=0.6
floor oak
wall wall north
table at 0 1 top oak color charcoal
```

`material NAME FILE.mat [seed N] [tile M] [size N] [set k=v ...]`, then `NAME` goes wherever a colour goes: `floor`, `wall`, `ceiling`, `color`, `color2`, `top` (the top of a desk or table), a mesh's `color`, a window frame's. Outdoors also `grass NAME [DRY] [BROWN]` (the turf, tinted dry and brown in patches) and `rock NAME` (outcrops and scattered rocks). A lamp's `color` is its light and takes no material; nor does a thing with `emit`.

A `.mat` file is a [machin-texgen](https://github.com/javimosch/machin-texgen) program (`texgen guide` has the language), looked for beside the scene file and then among ME's own in `tools/scene/materials`: `planks.mat`, `brick.mat`, `rock.mat`, `turf.mat`. `tile` is how many metres one repeat covers (default: the file's `tile`), `size` the picture's side in points (1024). `set` changes a `param` of the file.

The machine that reads the scene renders each material once per file (and the files it includes or reads), seed, parameters and size, packs colour, roughness, normal, occlusion and height with their smaller levels into one file under `~/.cache/scene/tex` (11 MB at 1024), and names it in the snapshot by hash. A test PC is sent each file once, into `SCENE_DIR/tex`; a later edit sends the scene only. Nothing is compiled or baked per scene. `texgen` must be installed where the scene is read (`SCENE_TEXGEN` names it). Caches are not cleared by the tool.

The shaders lay a texture by world metres from three sides, so parts and meshes need no UVs. Wood follows the part it is on, with the grain along the longer side of each face, and so does anything on a turned or leaned part. On the land and on the endless floor a second, much larger laying of the same picture breaks the repeats. Smaller levels are chosen by how much of the surface a pixel covers.

## Bloom

`bloom` on its own line makes what is very bright, a window, a lamp, a glowing thing, bleed into what is around it. It is off unless the line is there, and a scene without it is read and drawn by the same code as before.

| | default | |
| --- | --- | --- |
| `STRENGTH` | 0.25 | how much of the blurred light is added, 0 to 4 (0: off) |
| `threshold` | 1.5 | only light above this bleeds, after exposure and before the tone curve (1 shows as near white), 0 to 100. Lower it and pale sunlit surfaces start to glow too |
| `radius` | 2 | how far, in percent of the picture's height, so `draft` and `best` look alike; 0.2 to 15 |

The light above the threshold is averaged into a smaller picture, blurred twice (a narrow and a wide glow), added to the linear picture, and then the tone curve runs (`engine/vk/bloom.comp`). Indoors and outdoors, in stills (`bloom_ms` in the reply) and in the window, which has its own shaders for it; adding or removing the line under an open window starts the window again.

What it costs, measured once on a Windows PC with a Radeon RX 6600: on a still, `bloom_ms` 15 to 33 at 1280x720 and 1920x1080 (106 on the first one, which compiled the shader), next to 2 to 9 s of drawing indoors and 0.7 to 3 s outdoors. In the window it is the raster layer's cost ([RASTER.md](RASTER.md#bloom-opt-in)).

## Outdoors

A `land` line makes the file an outdoor scene, with no `room`, `wall`, `floor`, `ceiling`, `window` or `light` lines. The example is `tools/scene/example/glen.scene`.

| Line | Meaning |
| --- | --- |
| `land valley\|hills\|flat [width W] [side DEG] [rise H] [fall F] [mouth Z] [bend B] [rough R] [rock 0..1] [seed N]` | the ground. A valley runs north: floor `width` (30), sides at `side` degrees (30) up to `rise` m (140), the floor drops `fall` m per 100 m, the sides end near z = `mouth`, the floor wanders by `bend`. `hills`: `width` is their size (400), `rise` their height (60). `rock` is the share of outcrops (0.35) |
| `ridge from X Z to X Z [height H] [width W] [rock 0..1] [seed N]` | a spur or a crest added to the land |
| `mountain at X Z [size LENGTH DEPTH] [height H] [turn DEG] [cliffs 0..1] [seed N]` | a long mass with scree, a ribbed face and a top. Turn 0: long from east to west |
| `water level Y [color C]` | a lake wherever the ground is lower. In a valley, `fall` x `mouth` / 100 should be more than -`level` |
| `grass COLOUR\|MATERIAL [DRY] [BROWN] [patch 0..1]` | the ground's three colours, or a turf material that the dry and brown colours tint |
| `blades [height H] [density D] [tussock 0..1] [range M] [seed N]` | grass blades near the camera: tufts `H` high (0.3), taller where the tussocks are (0.5), thinning into the textured ground at `range` (45 m). They stand on the turf, not on rock, and cast shade. Without the line: none |
| `shade [depth 0..1] [fill K] [clouds 0..1]` | how dark the shade is. `depth` (0.65): hollows, grass roots, under rocks and leaves. `fill` (0.65): the sky's light on what the sun misses; lower is darker. `clouds` (0.85): a cloud's shadow on the land. A low `sun` gives long cast shadows; `camera ... exposure` moves the whole picture |
| `tower at X Z [on ground] [size W H D] [ruin 0..1] [seed N] [turn DEG] [color C]` | a stone tower (8 x 15 x 7) with a stair turret, slit windows, a door and the fallen stones about it. `ruin` 0: whole, with battlements; 0.5: a breach in its front; 1: a stump. The stone is the `rock` material |
| `tree at X Z [on ground] [style pine\|birch\|bush] [size H]` | one tree or bush of that height; `color` tints the leaves |
| `scatter pines\|birches\|bushes COUNT [near X Z [RADIUS]] [size SMALLEST LARGEST] [seed N] [color C]` | sizes are heights. Without `near`, in groves over what the camera sees; never on bare rock, steep faces or water |
| `rock MATERIAL` | the stone of the outcrops and of scattered rocks |
| `clouds [cover 0..1] [height M] [size M] [seed N]` | heaps with flat bottoms (cover 0.45; 0 = clear) |
| `haze METRES [color C]` | how far one sees: smaller is thicker (11000) |
| `sun`, `sky` | as indoors; the default sun is `235 32` at about 5 |
| `camera ... on ground` | the eye height is above the ground (or water) under it; aim with `heading` and `pitch`. `check` says where the eye ended up |
| `PART ... at X Z on ground`, `mesh FILE at X Z on ground` | stands on the same heights the picture is drawn from |
| `scatter rocks\|stones COUNT [near X Z [RADIUS]] [size SMALLEST LARGEST] [seed N] [color C]` | without `near`, over what the camera sees; `rocks` gather on rocky ground |

The land lines may stand anywhere in the file; they are read first.

A `mesh` may also be a `.glb` file (indoors too): it keeps its vertex colours unless `color` is given; node transforms and textures are not read.

The compiler (`32_land.src`) turns the land lines into two height grids of 1024 x 1024 cells, 1.25 m around the camera and 12 m out to the horizon, in under a second: that is why a snapshot is at least 9 MB (the two grids) before its trees and parts. `shaders/outdoor.comp` marches them: one sun with soft shadows, light from the sky, cloud shade, water with one reflection, haze. That is `shaders/outdoor.glsl`, shared with the window. Grass blades are not stored: each cell of ground a ray crosses makes its tuft from its place. Trees and the tower are triangles in the tree of boxes; a tree near the camera (the file's in a still, the eye in the window) has small leaves strewn over the model's crown (a few thousand triangles in each ready shape; see [Shapes and copies](#shapes-and-copies)). The light is computed rather than traced by chance, so `draft`, `good`, `best` take 4, 16 and 36 samples a point and nothing is smoothed. Exposure is fixed; `exposure` moves it.

The window (`view`) draws an outdoor scene with the same shading, one ray a point, shorter walks for shadows and clouds, and blades to 0.8 of `range`: it is grainier than the still. It flies at 12 m/s.

Detail follows the flying eye. A snapshot's fine ground (1.25 m cells over 1.3 km, 12 m beyond) lies around the file's camera; when the eye comes within 180 m of its edge the window builds it again around the eye (in the background, with the compiler's own land code) and copies it to the card between two pictures, so grass, tussocks and ledges are there wherever one flies. Every ready tree and scattered rock carries three levels of detail, and the shader picks one by how far the eye is from it. What the file places stands where the compiler put it: a thing more than about 1 km ahead of the file's camera (or 200 m behind it) sits on the coarse ground's height, and may be a little high or low once the fine ground arrives there.

The trees and bush in `tools/scene/trees` (64 KB) were made with [bocage](https://github.com/javimosch/bocage) (MIT) from `trees.bg` there, and the rocks in `tools/scene/rocks` with it from `rocks.bg`; `build-scene.sh` copies them beside the shaders.

## Measured with materials

The same PC and laptop, once each, 1280x720 (`good`):

| | |
| --- | --- |
| reading the office example with a material not yet cached (texgen and packing on the laptop) | 4.2 s |
| reading the outdoor example with two materials not yet cached | 12 s |
| the same, cached | under 1 s |
| drawing on the card: office, outdoor | 7.2 s, 0.8 s |

## Measured outdoors

The example `glen.scene` (blades, a tower, woods: 175,000 primitives, an 18 MB snapshot) on the same kind of PC, once each:

| | |
| --- | --- |
| drawing on the card, `good` (1280x720) | 0.8 s |
| drawing on the card, `best` (1920x1080) | 3.6 s |
| whole command, materials cached: `good`, `best` | 11 s, 15 s (compiling the scene 2.6 s of it) |
| a frame of the window, 960x540 | 18 ms |
| the card's compiler, once after a build that changes a shader: still (at `scene push`), first `view` | 50 to 100 s, 100 to 170 s |

## How it draws

Scenes with materials use their own two still shaders (`still_tex`, `outdoor_tex`), so a scene without any is drawn by the same code as before. `tools/scene/*.src` compiles the file into one snapshot: boxes (with rounded edges), cones, ellipsoids and triangles under a tree of bounding boxes, materials, lights and windows. No ray query: plain Vulkan 1.0.

- The still (`shaders/still.comp`) traces paths: soft light from windows and panels, soft shadows, up to four bounces; then smooths the light by surface, exposes and writes a JPEG. 128 px tiles, as many samples a submit as fit in about 60 ms, so Windows' watchdog never fires.
- The window (`shaders/view.frag`, over `engine/vk/gp.h` and [the view loop](DRAW.md)) shades the same surfaces with a few shadow rays, short rays for the corners and the still's mean bounced light, taken from a tiny still made by `scene view` together with its exposure. It looks close to the still, with a fine grain and flatter indirect light. It is built twice, without and with textures, and `view` puts in the one the scene wants; a scene without materials gets the same shader as before. The card's compiler takes far longer over the textured one the first time (`view` waits for it).

`--quality`: `draft` 640x360, 32 samples; `good` (default) 1280x720, 128; `best` 1920x1080, 256. `--size` and `--spp` override.

## Measured

The example scene (452 primitives, 4 lights) on a Windows PC with a Radeon RX 6600, asked from a Linux laptop on the same network, once each:

| | drawing on the card | whole command |
| --- | --- | --- |
| `draft` | 0.5 s | 2.5 s |
| `good` | 7 s | 10 s |
| `best` | 30 s | 34 s |
| `view`, a change into the open window | | about 4 s (the reload itself 29 ms) |
| a frame of the window, 960x540 | 15 to 21 ms | |

The first still after a new shader compiles it on the PC (13 to 31 s was seen); `scene push` does that with a tiny still.

## Limits

- Indoors: one room, a plain box; no holes but windows, no second room. No glass, no water. No pictures from files as textures: materials are texgen programs. At most 16 materials a scene.
- Outdoors: no overhangs or caves (the ground is a height grid); lamps give no light; three kinds of plant (pine, birch, bush); no wind (nothing moves).
- Meshes are flat shaded: one colour each, or a colour a triangle from a `.glb`.
- The window flies through walls and things: no collision. Its picture costs four times as much maximised at 1920x1080.
- Two renders at once into one `SCENE_DIR` are not guarded against each other on the card; queue them.
- Test: `tests/scene.sh` (software driver and `texgen`; not part of `tests/run.sh`).
