# Whole planets in a page: build-planet-web.py
The renderer of `planet planet-serve` (splats, on the processor) as a static page: earth, dry, ice, jungle and winter worlds from space down to the grass. No server, no graphics card, no special headers, 0.2 MB. It gives the picture of `./planet`, point for point.

    ./build-planet-web.py planet-page          # needs machin, zig and python3
    python3 -m http.server 8000 --bind 127.0.0.1 --directory planet-page
    ./build-planet.sh && tests/planet-web.py   # the page against ./planet: pictures, memory, no request to another site (headless Chrome)

The page's address may say `?kind=dry&seed=12`, `?size=176|352|528` (points across, 352 if not said), `?workers=N` (0: in the page itself) and `?bricks=N` (how many are kept).
Without `workers` it takes one core less than there are, at most 4; on a phone or with 4 GB at most 2; with 2 GB or less 1.

## How it works
- **No wasm threads.** zig's wasi has none, and they would want headers that plain static hosts do not send. Each worker runs its own copy of the program (`games/planet/page/web.src`, driven by `hand.js`).
- **The copies go in step.** All get the same controls and make the same plan. Of every N bricks a copy keeps, makes and draws one, over the whole picture. Then they hand each other pixels; each lights its own rows. The nearest splat wins, and of two equally near the lowest number, as between the threads of the native program.
- **A world is made by copies that are then ended**: lakes and rivers want much memory that the picture does not. Meanwhile the page shows the same place without water, 88x48 points made larger.
- **`page/noise.h`** replaces the value noise `vn()` with one that does four corners at a time (wasm's 128-bit vectors). Same numbers to the last bit. If `vn()` in `planet.src` changes, this must change too: the test sees it.
- **Large lists get pages of their own** in the build script: zig's malloc rounds them up to twice their size.
- **More worlds:** put a record of `games/planet` in `MORE` in the build script ([WORLDS.md](WORLDS.md)).

## What it costs
Headless Chrome on a desktop processor (10 threads), earth, seed 1, first place. **Phones are not measured; expect them to be several times slower.**

| points | workers | a picture (ms, median) | first picture (s) | whole place (s) | wasm memory (MB) | while the world is made (MB) |
|---|---|---|---|---|---|---|
| 352x192 | 4 | 15 | 3.0 | 3.5 | 462 | 494 |
| 352x192 | 2 | 24 | 3.8 | 4.8 | 340 | 275 |
| 352x192 | 1 | 32 | 5.8 | 7.8 | 279 | 166 |
| 176x96 | 2 | 8 | 3.8 | 4.5 | 252 | 275 |
| 176x96 | 1 | 13 | 5.6 | 7.1 | 198 | 166 |

Before the first picture the land without water is there, after 0.5 to 1.2 s. Chrome's own process takes more than the wasm memory: about 670 MB with 4 workers, 550 with 2, 390 with 1, of which an empty page is 150.

## Limits
- A forest at eye level wants up to about 3,000 bricks at 352 points. What does not fit stays coarse, it does not flicker.
- 528 points want about 4,000 bricks and a good desktop.
- One visitor, one planet: nobody else is there, and nothing is kept but the address.
