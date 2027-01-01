# The ground at your feet from a small neural net (an experiment)
`patch-walk walk PATCH --net` draws the ground within about 12 m, where it is not steep, from a net of 759 numbers and a learned picture of
1.4 MB. Without `--net` nothing changes. Everything is computed here: no photographs, no data from elsewhere, no Python.

**In short: it works, and it is not the best way to do this on an ordinary graphics card.** The same ground stored as ordinary pictures looks better
and costs less time; the net wins only on memory.

## Teacher, student, and what they are compared with
- **Teacher** (`games/patch/net/tiles.src`, `gn_teach` in `train.src`): four seamless tiles of 2 m with a point a millimetre (cracked soil, layered
  rock, scree, rippled sand), put together the slow way: stones of one between the plates of another, dust in the low places, a walk towards the
  sun for each small shadow, sixteen looks round for the open sky.
- **Student** (`shaders/close_net.glsl`): four texture reads of a learned picture (256 x 256 points, 16 numbers each, with its own smaller sizes),
  the parts of the four materials, the dust and the height of the sun go through two layers of 16; out come colour, bend, sunlight and open sky.
- **Ordinary** (`shaders/close_ordinary.glsl`): each material's colour, height, bend, horizon and open sky baked from the same teacher, put together by
  the same rule. The best everyday way we know to show this ground, and what the net has to beat.

## Results
Error on the screen, root mean square against the teacher, 0 to 1, 200,000 places (`ground-net score`). Sizes with their smaller copies.

| Way | Memory | Error |
| --- | --- | --- |
| the mean colour only | 0 | 0.107 |
| ordinary, 128 points | 0.7 MB | 0.095 |
| ordinary, 256 points | 2.8 MB | 0.082 |
| net, 256 points, layers of 8 instead of 16 | 1.4 MB | 0.086 |
| **net, 256 points (in the repo)** | **1.4 MB** | **0.078** |
| net, 512 points | 5.6 MB | 0.069 |
| ordinary, 512 points | 11 MB | 0.065 |
| ordinary, 1024 points | 45 MB | 0.052 |

A picture of 1920x1080 on a laptop's Intel Iris Xe, two runs that agree within 0.3 ms (`patch-walk time`):

| View | Today's ground | Net | Ordinary, 1024 points |
| --- | --- | --- | --- |
| looking down | 5.5 ms | 11.9 ms | 5.4 ms |
| crouching | 11.1 ms | 18.8 ms | 12.0 ms |
| standing | 12.2 ms | 19.9 ms | 13.9 ms |

So the net adds 6 to 8 ms where ordinary pictures add 0 to 2. More training does not help the small one (2500 steps 0.081, 7000 and 9000 steps 0.078): what
is finer than its 8 mm points is lost, and it shows as softness. A net is worth another look where memory or download size counts more than time.

## Use the ordinary pictures
    COMPARE=ordinary ./build-patch.sh                          # also makes patch-walk.ordinary.d
    ./patch-walk walk dry2 --net --data patch-walk.ordinary.d  # --net switches the close ground on, the folder says which way it is drawn
    ./ground-net ordinary skin.rgba --size 1024                # only the pictures (built as below); 128 to 1024 points; the same bytes each time
They are not in the repo (34 MB, 45 MB on the card with their smaller sizes, which the raster layer makes); `tests/ground-net.sh` pins the hash of the 256 point set. The file is eight square layers of RGBA bytes,
one after the other, without smaller sizes; a tile is 2 m, layers 0 to 3 and 4 to 7 are soil, rock, scree, sand:
- 0 to 3: red, green, blue: half the share of the material's mean colour (0.5 is the mean itself), to be multiplied onto a colour in linear light; alpha: 0.5 + 8 x height in metres.
- 4 to 7: red, green: bend of the normal along the sun and across it, 0.5 + half; blue: height of the horizon towards the sun (sine); alpha: open sky.

## Train it again
    machin encode engine/05_cli.src engine/06_util.src games/patch/net/tiles.src games/patch/net/train.src \
      games/patch/net/score.src games/patch/net/main.src > gn.mfl && machin build gn.mfl -o ground-net
    ./ground-net train games/patch/net        # 9000 steps, about 4 minutes on 8 cores, 450 MB; writes ground.net and ground.lat
    ./ground-net score games/patch/net        # the table above
    COMPARE=1 ./build-patch.sh                # also patch-walk.ordinary.d and patch-walk.slow.d, for: patch-walk shot P x.png --net --data patch-walk.slow.d
Always eight workers whose sums are added in one order, and only + - * / and square roots, so a lesson gives the same bytes again. Checked on one
machine; other x86-64 processors should agree, others may round differently. `--side`, `--hidden`, `--steps` and `--batch` try other nets;
`GROUND=DIR ./build-patch.sh` builds with one of them. The tests pin the files, a short lesson and a picture (`tests/ground-net.sh`, `tests/patch.sh`).

## Limits
- The tile lies along the sun, because the small shadows are learned for one direction; a sun that moves round would turn the ground with it. Its height is free.
- Steep ground and anything beyond 16 m are drawn as ever. The small shadows are shading: stones do not stand out at the edge.
- The tile comes again every 2 m; dust and stains hide it only partly.
- The net learned the mean of what it cannot tell apart, so it is softer than the teacher, most of all in fine gravel and layered rock.
- Not tried: a browser, Windows, a separate graphics card.
