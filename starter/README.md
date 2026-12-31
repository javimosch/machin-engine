# starter: the smallest complete game

Copy this folder to begin a game. It has what every game here has: a fixed step, integer state, a recorded input per step, a replay that proves
itself, a scene file, a HUD, a pilot that plays the game for the test, and a page to play it on a computer or a phone. It is drawn by the software
renderer: no graphics card, no library, only `machin` and a C compiler.

    ./build.sh                       # -> ./starter, about 3 s
    ./starter serve                  # play: http://127.0.0.1:8830/   (arrows or WASD, space; a phone gets a stick and a button)
    ./test.sh                        # about 20 s; the last line is "23 passed, 0 failed" (fewer without zig or Chrome); with zig and Chrome it takes about 0.9 GB
    ./build.sh web                   # -> web/index.html: the whole game in one page, no server (needs zig)
    ./build.sh app                   # -> starter-app.exe: the game in a window of its own, for Windows (needs zig); copy scene.txt with it
    ./build.sh linux-app             # -> starter-app: the same window on Linux (X11, or Wayland through XWayland)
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
| `app.src` | `./build.sh app`: the game in a Windows window; its first lines list the keys |
| `web.src`, `web.js` | `./build.sh web`: the game inside that page |
| `main.src` | the commands: `./starter help` |
| `pinned.txt` | the hash of the pilot's game. After a change of the rules or of the scene: `./starter record -o run.rr`, put the new hash in |

The rule that keeps replays true: `sim.src` and `pilot.src` use no clock, no random number without a seed in the state, and no fraction that stays.

## Change the scene
Edit `scene.txt` (lengths in cm, its first lines explain it), then look without playing:

    ./starter shot --tick 0 -o a.png        # the picture at the start
    ./starter trace | grep event            # does the pilot still finish it?

One more coin is one line, `coin X Z`; nothing else is needed, coins already vanish when touched and count down in the HUD. The program reads the
file at its start; the web page holds a copy, so run `./build.sh web` again.

A new level is a new game (the pilot takes another way, too): old recordings are refused with exit 90, and `./test.sh` fails until the new hash is in `pinned.txt`:
`./starter record -o run.rr` prints it.

## Show a number: a score in the HUD
1. `sim.src`: a place for it in the state, below `func TICK()`, and the size of the state in the two lines after it.

        func SCORE() (v) { v = 12 }
        func S_LEN() (v) { v = 13 }          // instead of 12
        var g_s = make([]int, 13)            // instead of 12

2. `sim.src`, in `coin_step`, below `g_e[o + A()] = 1`: what changes it.

        g_s[SCORE()] = g_s[SCORE()] + 10

3. `view.src`, in `draw_hud`, below the line with `"LIVES "`: position, text, colour, size.

        text(8, 32, "SCORE " + str(g_s[SCORE()]), 16777215, 1)

4. `sim.src`, in `sim_text`, below `s = "t=" ...`: to read it without a picture.

        s = s + " score=" + str(g_s[SCORE()])

Then `./build.sh && ./starter trace | tail -1` shows `score=80`: eight coins. All of `g_s` starts at 0 in a new game and is part of the hash and of every
replay, so this is a change of the rules: put the new hash in `pinned.txt`. A number that follows from the state (coins taken) can be a function instead.

## Add an entity: a spring that throws you up
1. `sim.src`, below `func ROVER()`: the kind.

        func SPRING() (v) { v = 4 }

2. `sim.src`, in `scene_read`, below `if w[0] == "size" { want = 1 }`: its word and how many numbers follow it.

        if w[0] == "spring" { want = 2 }

3. `sim.src`, in `scene_read`, below the line that adds a coin: from the words to the entity.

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
