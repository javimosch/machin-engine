# Workflow cards

One card per job: the commands, what they print, and what to do when they print something else. Every card was run as written on a fresh clone
(x86-64 Linux, machin 0.153, gcc 13). Lines after `$` are typed, the others are the output; `...` stands for numbers that differ per computer.
Start every card in the root of the clone. The hashes are those of the untouched clone and are the same on every
computer; after you change the scene, the rules or the picture yours differ, and `starter/pinned.txt` holds the one to compare with.

First, once:

    $ tools/doctor.sh
    ok       machin 0.153.0
    ok       C compiler: cc ...
    ...
    ready: cd starter && ./build.sh && ./test.sh      (to play: ./starter serve)

It changes nothing and prints a fix for each thing that is missing: a command to paste. `MISSING` stops everything; `lacks` stops only the part it names.
machin and zig go into `~/.local` without root, in the tested versions (machin 0.153.0, zig 0.16.0), checked by SHA-256. No root and no C compiler: install zig,
then paste the line that makes zig the C compiler (doctor prints both). A new shell needs `export PATH="$HOME/.local/bin:$PATH"` again.

| Part | Needs besides machin and a C compiler | Build | Memory |
| --- | --- | --- | --- |
| `starter` | nothing | 2 s | 0.3 GB |
| `planet` | zlib headers | 20 s | 4.8 GB |
| `starter` as a web page, as a Windows program | zig | 6 s | 0.6 GB |
| `planet-app.exe` (Windows) | zig | 15 s | 0.9 GB |
| `eng-sim` (flight game without pictures) | zlib and OpenSSL headers, Jolt | 3 s | 0.4 GB |
| `eng-read` (flight game, viewer) | zlib and OpenSSL headers, Jolt | 63 s | 1.9 GB |

Run one build at a time: the compiler is what needs the memory.

## 1. Build for the browser and the phone (stream)
The game runs on the computer, the page shows its pictures and sends the keys back. Nothing is installed on the phone.

    $ cd starter
    $ ./build.sh
    built starter
    $ ./starter serve
    {"ok":true,"serving":"http://127.0.0.1:8830/"}

Open that address. Arrows or WASD and space; with touch, a stick and a button. For a phone in the same network: `./starter serve --host 0.0.0.0`,
then open `http://ADDRESS-OF-THE-COMPUTER:8830/` on it. Anyone in that network can then play; there is no password.

| It says | Do |
| --- | --- |
| `machin is not on PATH` (exit 92) | `export PATH="$HOME/.local/bin:$PATH"`, or install machin: `tools/doctor.sh` prints how |
| `cc failed: exec: "cc": executable file not found` | install a C compiler: `sudo apt install build-essential` |
| `no engine in ../engine: set ME=...` (exit 92) | the folder was copied out of the clone: `ME=/path/to/machin-engine ./build.sh` |
| `"message":"cannot listen on 127.0.0.1:8830"` (exit 95) | another program has the port: `./starter serve --port 8831` |
| `"message":"cannot read scene.txt"` (exit 92) | start it in its own folder, or give `--scene FILE` |

## 1b. Build a web page that needs no server
The whole game in one file of about 130 KB: open it from the disk, mail it, or put it on any web host.

    $ cd starter && ./build.sh web
    ...
    built web/index.html
    $ python3 -m http.server 8000 --bind 127.0.0.1 --directory web
    Serving HTTP on 127.0.0.1 port 8000 (http://127.0.0.1:8000/) ...

Open that address, or double-click `web/index.html`. Keyboard and touch as in card 1. "recording" saves the game, "replay" plays such a file and says
whether it is the same game; files from `./starter` and from the page are the same kind. The level stands readable in the page, in
`<script type="text/plain" id="data">`: it can be edited there without a build.

To check it without looking: `starter/test.sh` lets the pilot play in a headless Chrome and compares the game's hash with the native one. By hand (in `starter`, `--no-sandbox` because many containers forbid
Chrome's own; leave it out for pages that are not yours):

    $ google-chrome --headless --no-sandbox --virtual-time-budget=8000 --dump-dom "file://$PWD/web/index.html#test" | grep '^# verified'
    # verified, checkpoints 1, hash 08fcba43...

| It says | Do |
| --- | --- |
| `zig is not on PATH` (exit 92) | `tools/doctor.sh` prints the command that installs zig |
| the page shows `the scene line 7: unknown word ...` | line 7 of the level is wrong; the page and `scene.txt` have the same line numbers |
| `no line <script id="source"> in page.html` (exit 85) | that line must stay in `page.html`: what follows it is replaced in the web build |
| a blank page | open the browser's console: a stop of the program is written there. Build with `./build.sh --safe` and play the recording: it names the reason |

Your own program: `starter/web.src` holds the functions the page calls (`export func web_...`), `engine/web/web.js` starts the program, `engine/web/pack.sh` makes the one file.

## 1c. Build the page with worlds to walk in
Procedural worlds on a phone: a static folder, a list of worlds and places, thumbs or keys and mouse, drawn by the phone itself (WebGL2).

    $ ./build-planet.sh && ./build-patch.sh
    ...
    $ ./build-patch-web.py worlds-page
    7 programs of shaders
    program built
    .../worlds-page: 28 places, ... MB (page ... kB, a place ... MB, a world's ground ... MB)
    $ python3 -m http.server 8000 --bind 127.0.0.1 --directory worlds-page

Open http://127.0.0.1:8000/. For a phone: copy the folder to any https server; nothing runs there. Which worlds, places and seeds: `--worlds earth:120:32,my.world:1:1`
([WORLDS.md](WORLDS.md)). The patches are kept in `worlds-page.work`. To check it: `tests/patch-web.sh` (headless Chrome, if there is one).

| It says | Do |
| --- | --- |
| `no ground pictures in ...` | `./build-patch.sh` first, or PATCHDATA=its folder `<out>.d` |
| `... holds something else` | OUT must be new, empty, or an older page of this kind |
| the page says `Failed to fetch` | it was opened as a file: it wants a web server |

## 1d. Build the page with whole planets
The same worlds from orbit down to the grass, drawn by the visitor's processor: a folder of 0.2 MB, no graphics card, no server.

    $ ./build-planet-web.py planet-page
    .../planet-page: 143 KB, program 308 KB (108 packed)
    $ python3 -m http.server 8000 --bind 127.0.0.1 --directory planet-page

Open http://127.0.0.1:8000/. What it costs and how it works: [PLANET-WEB.md](PLANET-WEB.md). To check it against `./planet`: `tests/planet-web.py` (headless Chrome, python3 with playwright and Pillow).

## 2. Build for the desktop (Windows, made on Linux)

    $ cd starter
    $ ./build.sh windows
    built starter.exe (windows)

Copy `starter.exe`, `scene.txt` and `page.html` into one folder on the Windows computer, start `starter.exe serve` there and open
http://127.0.0.1:8830/. Every command works as on Linux, and `starter.exe verify run.rr` accepts a recording made on Linux.

## 2b. Build a Windows program with a window
Drawn on the processor, no graphics card, nothing to install; made on Linux.

    $ cd starter && ./build.sh app
    ...
    built starter-app.exe (windows)

Copy `starter-app.exe` and `scene.txt` into one folder on the Windows computer and double-click it. Arrows or WASD and space; a click gives it the mouse
(push it like a stick, left button jumps, Esc gives it back); F1 lets the pilot play, F5 saves a recording, F9 replays it, H hides the help. It is the same
game: drop a recording from `./starter`, from the web page or from another computer on the exe and it says `VERIFIED` and shows it. To check a build without
anybody at the keyboard, in a command window there:

    starter-app.exe --selftest out.rr
    {"ok":true,"steps":468,"picture":"a47610dce9693f96","hash":"08fcba43"}

The presentation of card 8 becomes such a program with `./build.sh app` in `examples/slides` (`slides-app.exe`, with `deck.txt` beside it), and the planet with
`./build-planet.sh app` in the root of the clone. For your own game, `starter/app.src` is the example: `ps_open`, `ps_poll`, `ps_blit`, `kd(key)`.

| It says | Do |
| --- | --- |
| `zig failed: exec: "zig": executable file not found in $PATH` | `tools/doctor.sh` prints the command that installs zig |
| the window closes at once | start it in a command window: it prints why. Mostly `cannot read scene.txt`: that file belongs beside the exe |
| `fatal error: 'win_shim.h' file not found` in your own build | add `--cflags "-I/path/to/machin-engine/engine/winapp"`, or build in the root of the clone |

## 3. Run the tests

    $ starter/test.sh
    ...
    23 passed, 0 failed

That one takes 20 s and is the one to run after every change of the starter. Without zig or without Chrome it says
`skip` for the web page and passes fewer. The rest of the engine:

    $ sh jolt/build-jolt.sh
    ...
    $ ./build.sh
    built eng-read
    $ tests/run.sh ./eng-read
    ...
    56 passed, 0 failed, 6 skipped
    $ tests/planet.sh
    ...
    16 passed, 0 failed

`jolt/build-jolt.sh` is needed once, about a minute with the download. It puts the physics library beside the clone, in `../jolt-src` and `../jolt-build`. `tests/run.sh` takes about half a minute
and must print no `FAIL`; `skip` is right for the checks that need `./data`, which is not in the repository.

| It says | Do |
| --- | --- |
| `cannot find -lJolt` | run `sh jolt/build-jolt.sh`, or set `JOLT_BUILD` to the folder that holds `libJolt.a` |
| `FAIL the rules are the pinned ones (pinned.txt)` | you changed the rules or the scene. Wanted: `./starter record -o run.rr` and put its `hash` in `pinned.txt`. Not wanted: card 5 |
| `FAIL eng-read build` in `tests/planet.sh` | it builds `eng-read` too: Jolt first |
| many `FAIL` at once in `tests/run.sh` | something else rebuilt or removed `./eng-read` meanwhile: run one test suite at a time in one clone |

## 4. Add an entity
[starter/README.md](../starter/README.md#add-an-entity-a-spring-that-throws-you-up) has it in six pasted lines: the kind, its word in the scene file, its numbers, what it
does, how it looks, one in the scene. Check it without looking:

    $ cd starter && ./build.sh
    built starter
    $ ./starter trace --every 1 | grep -m1 vy=11000
    t=18 x=0 y=0 z=-7568 vx=0 vy=11000 ...

| It says | Do |
| --- | --- |
| nothing | the player never touched it: `./starter trace --every 10` shows where the pilot goes, put the entity on that way |
| `FAIL the rules are the pinned ones` | right after such a change: put the new hash in `pinned.txt` |

## 5. Replay a bug
A recording is the list of the keys held at each step. The same game plays the same way from it on every computer.

    $ cd starter && ./build.sh
    built starter
    $ ./starter record -o run.rr
    {"ok":true,"steps":468,"over":1,"coins_left":0,"lives":2,"hash":"08fcba43"}
    $ ./starter verify run.rr
    {"ok":true,"verified":true,"checkpoints":6,"over":1,"coins_left":0,"lives":2,"hash":"08fcba43"}
    $ ./starter trace run.rr | grep event
    event t=37 coin 6 taken
    ...
    $ ./starter state run.rr --tick 200
    t=200 x=6944 y=900 z=1469 vx=2300 vy=0 vz=4150 ground=1 lives=3 coins=5 safe=0 over=0 hash=50506584

In a game you played yourself, press "recording" on the page: it saves the same kind of file. Find the step with `trace`, look at it with `state` and
`shot` (card 6), change the rule, and play the file again.

| It says | Do |
| --- | --- |
| `"type":"diverged","message":"state hash at step 101"` (exit 90) | the rules changed since the recording. After a fix that is what you want. Without a change: something in `sim.src` reads a clock, or a random number without a seed. `./starter trace run.rr --every 1` in the old and the new build shows the first step that differs |
| `was made on another scene` (exit 90) | give the scene of the recording: `--scene FILE` |

## 6. Take a picture

    $ cd starter && ./build.sh
    built starter
    $ ./starter shot --tick 0 -o start.png
    {"ok":true,"tick":0,"picture":"1523132b49d7d2e6","over":0,"coins_left":8,"lives":3,"hash":"d9eb9e44"}
    $ ./starter record -o run.rr
    ...
    $ ./starter shot run.rr --tick 200 -o bug.png
    {"ok":true,"tick":200,"picture":"697f4fb6792b1f51","over":0,"coins_left":5,"lives":3,"hash":"50506584"}

Without a recording the pilot plays up to that step. `picture` is the hash of the pixels: equal hashes, equal pictures, no need to look.
Ask `state` or `trace` first; a picture answers only how it looks. The planet, from the root of the clone:

    $ ./build-planet.sh
    built planet
    $ ./planet splat-shot --s 0.5 -o planet.png
    s=0.5 hash=764a256ddfbb11a5 ...

| It says | Do |
| --- | --- |
| `cannot read run.rr` (exit 92) | make it first: card 5 |
| `zlib.h: No such file` (planet only) | `sudo apt install zlib1g-dev` |

## 7. Trace where the time goes

    $ cd starter && ./build.sh
    built starter
    $ ./starter time
    {"ok":true,"frames":200,"step_ns":...,"picture_us":...,"png_us":...,"png_bytes":10385}

A step of the game, a picture and its PNG. At 30 pictures a second, `picture_us` and `png_us` together must stay under 33000. The splat renderer times
each phase of each frame, on a fixed flight:

    $ ./build-planet.sh
    built planet
    $ ./planet splat-trace --threads 4 --out trace.csv
    wrote trace.csv frames=1140 hash=0038e03ab4e0ecd8
    $ python3 games/planet/trace-analyze.py trace.csv
    frames 1140 total ms: mean ... p50 ... p90 ... p99 ... max ...
    mean ms per phase: {'plan': ..., 'trees': ..., 'fill': ..., ...}
    ...

Look at `p99` and the "top 8 frames" before the mean: a stutter is one slow frame. Compare two builds with the same `--threads` on an idle computer;
the same `hash` says that both drew the same.

## 8. Make a presentation
The deck is one text file, `deck.txt`; the result is one web page to open or send.

    $ cd examples/slides && ./build.sh
    built slides
    $ ./slides check
    {"ok":true,"slides":5}
    $ ./slides shot 3 -o slide3.png
    {"ok":true,"slide":3,"picture":"a832703ade1c5a5e"}
    $ ./build.sh web
    ...
    built web/index.html

Edit `deck.txt`: `# ` begins a slide, `- ` a bullet, `box X Z HALF-WIDTH HALF-DEPTH HEIGHT COLOUR` puts a box into the slide's 3D scene, any other line is text.
Run `./slides check` after each change. [examples/slides/README.md](../examples/slides/README.md) has the rest, one page.

| It says | Do |
| --- | --- |
| `line 12: does not fit on slide 3, ...` (exit 85) | shorten that line, or begin a new slide with `# ` before it. With boxes a slide has half the width for text |
| `line 4: the font has no sign for column 9` (exit 85) | capitals, digits and common signs only: write `cafe`, not an accent; a plain `-` and `'`, not the typographic ones |
| `line 9: box wants X Z ...` (exit 85) | six values after `box`, whole numbers, the colour as `RRGGBB` without `#` |
