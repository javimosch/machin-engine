# A world is a record
Each procedural world is a short text. Four are built in (`WORLDS()` in `games/planet/worlds.src`: earth, dry, ice, jungle); any other is a file:

    ./planet patch --world games/planet/winter.world --seed 1 --place 1 -o winter1
    ./patch-walk walk winter1

`--world FILE.world` works wherever `planet` takes a `--world`. No code changes, no build.

```
# a northern winter: spruce woods in deep snow under a pale, misty sky
name winter
like ice
land 0.10 5 6 0.14 0.9 0 0 0.04
snowline 6
plants 1.15 0 0 0 0.5 0
ground snow granite frostrubble ice
...
```

One line sets one thing: a word and its numbers. What is left out is as on earth, or, after `like NAME`, as in that world. Colours are linear light.

| Word | Numbers |
| --- | --- |
| `name` | its name (new) |
| `like` | start from this world |
| `land` | sea bias, temperature at the equator, its fall to the pole, moisture shift, mountain height, mesas, dunes, cloud shift |
| `pleasant` | the temperature its places are chosen for |
| `snowline` | snow lies where it is so many degrees warmer than on earth |
| `hills` | how high the low land rolls: 1 as on earth, 0 flat plains; mountains have `land` |
| `rock`, `sand`, `shallow` | colours of rock, beaches, shallow water |
| `bare`, `meadow` | tint of dry ground; of all ground |
| `scree`, `lichen`, `beach` | 1 or 0: scree in the ground's colour; lichen on rock; sand by the sea |
| `plants` | how many conifers, broadleaves, jungle trees, umbrella trees, bushes, cactuses: 1 as earth's climate gives |
| `leaves` | tint of all leaves |
| `dead` | chance of a dead tree, and from there up to the second number of a dead bush, where nothing else stands |
| `air`, `haze` | the planet's own renderer: colour of the air, metres one sees |

The rest is for the close picture (`games/patch`). `planet patch` writes it into `patch.json` as `look`:

| Word | Numbers |
| --- | --- |
| `ground` | four materials, for soil, rock, scree and sand: names of `games/patch/materials/*.mat` |
| `light` | the sun's light |
| `low`, `glow`, `high`, `halo` | the sky near the ground, near the ground towards the sun, above; the glow round the sun |
| `under`, `over` | light from the ground, from the sky |
| `stain` | tint of the large stains on the ground |
| `dust` | colour of what lies on stones (dust, moss, snow), and how much |
| `crown` | how much of the same lies on leaves |
| `mist` | metres until the air hides things, metres of height until it thins out, exposure |

Materials: dry `soil rock scree sand`, temperate `grass granite rubble beach`, wet `mud mossrock mossstones silt`, cold `snow frostrock frostrubble ice`. A new one is a
`.mat` file in that folder ([machin-texgen](https://github.com/javimosch/machin-texgen)); `build-patch.sh` renders it.

As a page for a phone: `./build-patch-web.py OUT --worlds games/planet/winter.world:1:12` ([WORKFLOWS.md](WORKFLOWS.md), card 1c).

A world's shapes come from its name and the seed: changing the name makes another planet, changing colours does not.
A patch from before has no `look`: it is drawn as the dry world. The neural close ground (`--net`) knows only the dry world.
