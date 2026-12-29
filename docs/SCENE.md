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

Parts: `desk table chair monitor laptop keyboard shelf plank lamp plant sofa armchair bed cabinet rug picture door curtain mug books box cylinder sphere`. `lamp` takes `style floor|desk|ceiling|pendant` and `power P`; `shelf` and `plank` take `fill 0..1`; `box`, `cylinder` and `sphere` take `gloss G`, `emit E` (it glows), and `round R` with `tilt DEG` (box) or `top D` (cylinder). Colours are `#rrggbb` or a name from `scene parts`.

Exposure is automatic; `exposure` moves it by stops.

## How it draws

`tools/scene/*.src` compiles the file into one snapshot: boxes (with rounded edges), cones, ellipsoids and triangles under a tree of bounding boxes, materials, lights and windows. No ray query: plain Vulkan 1.0.

- The still (`shaders/still.comp`) traces paths: soft light from windows and panels, soft shadows, up to four bounces; then smooths the light by surface, exposes and writes a JPEG. 128 px tiles, as many samples a submit as fit in about 60 ms, so Windows' watchdog never fires.
- The window (`shaders/view.frag`, over `engine/vk/gp.h` and [the view loop](DRAW.md)) shades the same surfaces with a few shadow rays, short rays for the corners and the still's mean bounced light, taken from a tiny still made by `scene view` together with its exposure. It looks close to the still, with a fine grain and flatter indirect light.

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

- One room, a plain box; no holes but windows, no second room. No glass, no water, no textures from files.
- Meshes are flat shaded, one colour each.
- The window flies through walls and things: no collision. Its picture costs four times as much maximised at 1920x1080.
- Two renders at once into one `SCENE_DIR` are not guarded against each other on the card; queue them.
- Test: `tests/scene.sh` (software driver; not part of `tests/run.sh`).
