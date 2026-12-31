# Skinned meshes in a page without WebGL: examples/cpumesh

A rasterizer in plain MFL draws skinned, textured figures on the processor. The same code builds native and as wasm in one static page (workers draw, a 2D canvas shows). Both give the same picture, point for point. It is a spike: use it where there is no graphics card or no WebGL, or where a picture must be reproducible.

    cd examples/cpumesh
    ./build.sh                                              # ./cpumesh
    ./cpumesh pack walker.glb walker.cpm --side 256         # a .glb as the renderer reads it; --tris N merges points to get fewer triangles
    ./cpumesh shot walker.cpm out.png --people 2            # one picture and its hash
    ./cpumesh bench walker.cpm --width 1280 --height 720    # native speed on one core
    ./build.sh web page.html walker.cpm                     # the page, models inside; give several models to choose from
    ./measure.py page.html 844x390:2:1 1280x720:2:4         # headless Chrome: size, people, workers -> ms and hash
    ../../tests/cpumesh.sh                                  # pinned hashes, native = page (3 s)

The page shows its own frame rate and times, a mean over 60 pictures. `?w=844&h=390&n=2&tri=5000&workers=2` sets the start.

## What it does
- One skin of up to 256 bones, at most four bones a point, one clip (mixed between its frames), one square PNG with its smaller sizes, smooth normals, one sun and a sky light.
- Shadows on flat ground: each figure's points are dropped along the sun into a small map. Nothing throws a shadow on a figure.
- Several workers: each does all bones and points and draws its own rows.

## What it costs
Headless Chrome on a desktop processor (i5-12400T), one worker, the median ms until the canvas has the picture. **A phone is slower; by how much only a phone can tell.**

| triangles a figure | 844x390, 1 figure | 2 | 4 | 1280x720, 2 |
|---|---|---|---|---|
| 30,000 | 4.6 | 6.3 | 8.8 | 11.8 |
| 10,000 | 3.6 | 4.4 | 6.1 | 10.9 |
| 5,000 | 3.2 | 3.9 | 4.8 | 9.4 |
| 2,500 | 3.1 | 3.4 | 4.1 | 9.8 |

Native, 2 figures of 30,000: 3.6 ms at 844x390, about 6 at 1280x720. With 4 workers in the page, 2 figures of 30,000 take 4.0 ms instead of 6.3.

Where 2 figures of 30,000 at 844x390 spend it (each part taken out in turn; the parts are good to about 0.2 ms):

| part | ms |
|---|---|
| sky, ground, boxes without shadows | 1.5, of it the ground's texture lookups 0.6 |
| bones and points | 1.1 (0.55 a figure) |
| shadows | 1.1 (0.3 for the boxes, 0.4 a figure) |
| the figures' triangles | 1.9, of it their texture lookups 0.2 |
| getting it onto the canvas | 0.6 |

Compiling with -O3 and wasm SIMD changed nothing measurable.

## What it does not do
- No smoothing of edges, no filter between texture points (only the nearest size), no normal maps, no transparency, no triangles cut at the near plane (one that reaches behind the camera is left out).
- `glb` files: one skin whose joints are nodes 0, 1, 2 .., rotations for all bones, translation for the first only (what engine/90_glb.src reads).
- `--tris` merges points by a grid. It is for measuring: textures smear at seams. Reduce a real model in a modelling tool.
