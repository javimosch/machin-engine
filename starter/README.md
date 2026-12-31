# starter: the smallest complete game

Copy this folder to begin a game. It has what every game here has: a fixed step, integer state, a recorded input per step, a replay that proves
itself, a scene file, a HUD, a pilot that plays the game for the test, and a page to play it on a computer or a phone. It is drawn by the software
renderer: no graphics card, no library, only `machin` and a C compiler.

    ./build.sh                       # -> ./starter, about 3 s
    ./starter serve                  # play: http://127.0.0.1:8830/   (arrows or WASD, space; a phone gets a stick and a button)
    ./test.sh                        # about 20 s; the last line is "22 passed, 0 failed" (fewer without zig or Chrome)
    ./build.sh web                   # -> web/index.html: the whole game in one page, no server (needs zig)
    ./build.sh windows               # -> starter.exe, for Windows (needs zig); copy scene.txt and page.html with it

Elsewhere on your disk: `cp -r starter ~/mygame && cd ~/mygame && ME=/path/to/machin-engine ./build.sh`.
The server listens on this computer only. For a phone in the same network: `./starter serve --host 0.0.0.0` (anyone in that network can then play).

| File | What |
| --- | --- |
| `scene.txt` | the level: boxes, coins, rovers. Read at start, no rebuild |
| `sim.src` | the rules. Integers only; `sim_step(k)` is one step of 1/50 s, `k` the keys held |
| `pilot.src` | the scripted player, from the state to a key word |
| `view.src` | the picture, from the state to pixels. Changes nothing in the game |
| `live.src` | the live game: keys in, every step written down |
| `page.html` | the page: buttons, keyboard, touch |
| `serve.src` | `./starter serve`: the stream to that page, the keys back |
| `web.src`, `web.js` | `./build.sh web`: the game inside that page |
| `main.src` | the commands: `./starter help` |
| `pinned.txt` | the hash of the pilot's game. After a change of the rules: `./starter record -o run.rr`, put the new hash in |

The rule that keeps replays true: `sim.src` and `pilot.src` use no clock, no random number without a seed in the state, and no fraction that stays.

## Change the scene
Edit `scene.txt` (lengths in cm, its first lines explain it), then look without playing:

    ./starter shot --tick 0 -o a.png        # the picture at the start
    ./starter trace | grep event            # does the pilot still finish it?

A new level is a new game: old recordings are refused with exit 90, and `./test.sh` wants the new hash in `pinned.txt`.

## Add an entity: a spring that throws you up
1. `sim.src`, below `func ROVER()`: the kind.

        func SPRING() (v) { v = 4 }

2. `sim.src`, in `scene_load`, below `if w[0] == "size" { want = 1 }`: its word and how many numbers follow it.

        if w[0] == "spring" { want = 2 }

3. `sim.src`, in `scene_load`, below the line that adds a coin: from the words to the entity.

        if w[0] == "spring" { es = add(es, SPRING(), v[0], v[1], 0, 0, 0, 0) }

4. `sim.src`, in `sim_step`, below the line with `coin_step`: what it does.

        if g_e[o] == SPRING() && g_s[GROUND()] == 1 && near(o, 600, 200) == 1 { g_s[VY()] = 11000 }

5. `view.src`, in `picture`, below the line with `draw_rover`: how it looks.

        if kind == SPRING() { solid(m(g_e[o + EX()]), 0.0, m(g_e[o + EZ()]), 0.5, 0.5, 0.12, 0.0, 3066993) }

6. `scene.txt`: `spring 0 -700`. Then `./build.sh && ./starter trace --every 1 | grep -m1 vy=11000` prints the step on which the pilot is thrown up: `t=18 ... vy=11000`.

## Add a control: run while shift is held
1. `sim.src`: the bit below `func K_JUMP()`, and the sum of all bits.

        func K_RUN() (v) { v = 32 }
        func K_ALL() (v) { v = 63 }          // instead of 31

2. `sim.src`, in `player_step`, above `grip := 600`:

        if k & K_RUN() != 0 { speed = speed * 8 / 5 }

3. `page.html`: `JUMP=16,RUN=32;` and in `KEYS` `' ':JUMP,shift:RUN`. A phone needs a button: copy the two `$('jump')` lines and its `div`.

The recording carries it without further work: a key word is one integer.

## When something is wrong
Press "recording" on the page (streamed or web, the file is the same) right after it happened, then:

    ./starter verify run.rr                       # the same game on this computer?
    ./starter trace run.rr | grep event           # what happened, and when
    ./starter state run.rr --tick 1234            # everything at that step
    ./starter shot run.rr --tick 1234 -o x.png    # and how it looked
    ./build.sh --safe                             # out of bounds, division by zero, overflow: stops with a message
