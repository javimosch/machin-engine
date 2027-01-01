# machin-engine

A deterministic game engine written in [machin](https://github.com/javimosch/machin) (MFL), built so that AI agents can change a game cheaply (tokens x tries): the sim runs headless and answers in text, pictures are only for how it looks.

What is in the repo:

- **Software renderer.** Integer raster pipeline on the CPU, no GPU needed: procedural terrain, sky and water, glTF models, rigged humanoids, flipbook effects.
- **Flight and on-foot game** (`games/flight`, the main test bed): a ship on Jolt physics, landing, eject, first-person combat, enemies and a tank, C4, destruction, a live viewer in the browser.
- **Alley demo** (`games/alley`, the first stage): a small street scene with the original replay, golden and swarm tools.
- **`eng`** (`tools/eng`): one command from a change to where you look at it, each step timed ([docs/BUILD-LOOP.md](docs/BUILD-LOOP.md)).
- **Phone check** (`eng phone`): time a web build at a phone's size on a machine with a graphics card ([docs/PHONE-CHECK.md](docs/PHONE-CHECK.md)).
- **FSR for Vulkan renderers** (`engine/vk/fsr.h`, optional): smoothing and upscaling on Windows ([docs/FSR.md](docs/FSR.md)). The repo holds no real-time Vulkan renderer yet.
- **Vulkan stills** (`tools/still`, optional): run a compute shader over a snapshot and get a PNG ([docs/STILL.md](docs/STILL.md)).
- **Scene files** (`tools/scene`, optional): a short text file into a lit picture or a window to fly through, indoors or an outdoor land, ray traced on the graphics card, no bake ([docs/SCENE.md](docs/SCENE.md)).
- **Draw loop** (`eng draw`, optional): a program stays running while new shaders and values reach its window, with a camera that flies in along keyframes and is then flown by hand, also on a Windows test PC ([docs/DRAW.md](docs/DRAW.md)).
- **Vulkan raster layer** (`engine/vk/gp.h`, optional, first version): meshes, shadows, sky and particles, view only ([docs/RASTER.md](docs/RASTER.md)).
- **A walk on a patch** (`games/patch`, optional): `planet patch` writes 512 m of a procedural world as plain files, `patch-walk` lets you walk on it through the raster layer ([docs/PATCH.md](docs/PATCH.md)); with `--net` the ground at your feet comes from a tiny neural net, an experiment ([docs/NET-GROUND.md](docs/NET-GROUND.md)).
- **Worlds to walk in** (`build-patch-web.py`, optional): such patches as a web page that needs no server, drawn with WebGL2; a world is a short text ([docs/WORLDS.md](docs/WORLDS.md)).
- **Whole planets in a page** (`build-planet-web.py`, optional): the planet and its worlds as a small static page that draws on the visitor's processor, no server and no graphics card ([docs/PLANET-WEB.md](docs/PLANET-WEB.md)).
- **The web site** (`docs/*.html`, `tools/site.sh`): plain pages; `tools/renderer-status.sh` says which renderers the repo really holds.

## Shortest start

With machin and a C compiler only, 2 seconds to build, no Jolt, no graphics card:

    git clone https://github.com/javimosch/machin-engine && cd machin-engine
    tools/doctor.sh                                     # what this computer lacks, and how to get it
    cd starter && ./build.sh && ./starter serve         # play: http://127.0.0.1:8830/

[starter/](starter/README.md) is a small complete game to copy; [examples/slides/](examples/slides/README.md) makes a presentation out of one text file. Both also build to one web page without a server. [examples/cpumesh/](docs/CPU-MESH.md) draws skinned, textured figures in a page without WebGL. [docs/WORKFLOWS.md](docs/WORKFLOWS.md) has a card for each common job.

## Quick start

Needs machin >= 0.153 on PATH, a C/C++ compiler, cmake, git, curl, python3 and the zlib and OpenSSL headers. On Debian or Ubuntu:

    sudo apt install build-essential cmake git curl python3 zlib1g-dev libssl-dev
    git clone https://github.com/javimosch/machin-engine && cd machin-engine
    tools/doctor.sh                          # prints the command that installs machin (pinned version, SHA-256), and the one for zig
    export PATH="$HOME/.local/bin:$PATH"     # where the installer puts machin

    sh jolt/build-jolt.sh       # once: clones JoltPhysics v5.2.0 to ../jolt-src, builds ../jolt-build/libJolt.a
    ./build.sh                  # -> ./eng-read, both games in one binary (takes minutes, longer on a busy machine)
    ./eng-read fly-serve x y --port 8821     # then open http://127.0.0.1:8821/ (Esc: menu)

If Jolt is already built elsewhere, set `JOLT_SRC` and `JOLT_BUILD`.

## Headless first

    ./eng-read fly-trace --scn land --bot lswalk --ticks 401 --events   # what happened, and why
    ./eng-read fly-check games/flight/checks/enemy-walk-5m.check        # expectations on state and events
    ./build-headless.sh && ./eng-sim fly-check games/flight/checks/enemy-walk-5m.check   # the sim alone, no renderer, builds in seconds
    ./eng-read fly-shot --tick 300 -o f.png                             # a still, when only pixels can answer

A run is a pure function of (scenario, input journal): state is integers, so a recording replays the same on another x86-64 machine (`fly-record`, `fly-verify`, `fly-golden`).

## For agents

Start with [AGENTS.md](AGENTS.md). `eng-read guide` (`--human` for markdown) explains the model and the loop; `eng-read help-json` lists every command, flag and exit code. Errors are typed JSON and the exit status equals `error.code` (80 to 95; 90 means a check failed, such as a divergence). `eng` has its own `guide` and `help-json`.

Assets and content are made with [Machin Technologies](https://machin-technologies.intrane.fr/) tools ([docs/MT-TOOLS.md](docs/MT-TOOLS.md)).

## The loop tool

    ./build-eng.sh              # -> ./eng (needs only machin)
    eng loops                   # in a game's folder: the loops its game.json offers
    eng loop page               # change -> running page

This repo ships no `game.json`; a game brings its own.

## Tests

    tests/run.sh ./eng-read     # record/verify/golden, behaviour checks, headless build, server path, eng, CLI contract

The alley demo's recordings and goldens need `./data`, which is not committed: a directory holding `world/` (terroir world), `fx/smoke_a.png`(+json) and `glb/{ped_coat,shop_a,shop_b}.glb` (MT-tool outputs, noncommercial licences). Without it `tests/run.sh` skips four of those checks (committed recording, goldens, resume, seed 5) and can still pass; the flight and FPS checks do not need it.

Audio loops are not committed either: `assets/audio/render.sh` renders them with refrain; without them the viewer plays only its procedural sound effects. The effect flipbooks are committed.

## Alley demo commands

    ./eng-read street games/alley/alley.dec games/alley/out [--tick N] [--cam x,y,z,yaw,pitch] -o out.png
    ./eng-read record games/alley/alley.dec games/alley/out -o run.rr [--ticks N]
    ./eng-read verify run.rr games/alley/alley.dec games/alley/out    # 0 verified, 90 diverged (first_divergent_tick)
    ./eng-read explain run.rr games/alley/alley.dec games/alley/out --tick N [--why STRAFE_L]   # state, refusals, cause
    ./eng-read swarm games/alley/alley.dec games/alley/out --seeds N --ticks T --procs P --out DIR   # failing seeds saved as .rr

`eng-read help-json` has the rest (`diff`, `snapshot`, `resume`, `shot-at`, `profile`, `lint`, `serve`).

## Layout

    engine/          game-agnostic: CLI errors, png, software raster, r3d, glTF loader, font, FX flipbooks, skinned rigs
    engine/world/    terrain, clipmap, sky, water, trees, grass (the height function is still this world's)
    engine/vk/       fsr.h, still.h, gp.h (raster layer)
    games/flight/    the flight and on-foot game, scenarios (*.dec -> plans/), checks/. Also holds the `Ship` state struct every system hangs off
    games/alley/     the alley demo and the replay/swarm tools
    app/             the command catalog and CLI router
    headless/        the sim-only build (sources.txt)
    tools/           eng, fsr, phone, raster, still
    assets/ jolt/ tests/ docs/

There is no module system: the build scripts hand every `*.src` to machin. `engine/` must not name a game; games may use `engine/`. Not fully clean yet: the replay tools in `games/alley/src` are used by flight too.

More: [ENGINE.md](ENGINE.md) (architecture), [docs/ROADMAP.md](docs/ROADMAP.md), [docs/VISION.md](docs/VISION.md), [docs/NORTH-STAR.md](docs/NORTH-STAR.md).

## Licence and third-party
Code: MIT (see LICENSE). `assets/skin/humanoid.skin`: from machin-carto-bauges (MIT). `tools/scene/rocks/*.glb`: made with [bocage](https://github.com/javimosch/bocage) (MIT) from `rocks.bg` beside them. `tools/scene/materials/*.mat`: ME's own [machin-texgen](https://github.com/javimosch/machin-texgen) programs (MIT), written by hand for ME with no reference photos, image models or other pictures; the textures are computed from them and not committed. `assets/fx/*` are flipbooks baked with etincelle (PolyForm Noncommercial; sources in `assets/fx/land.fx`). Physics: JoltPhysics v5.2.0 (MIT), fetched by `jolt/build-jolt.sh`, not vendored. The two sample scenarios under `games/flight/scenarios/` are demos of the `.dec` scenario format (decor). AMD FSR (optional): `engine/vk/fsr.h` is ours, AMD's libraries are fetched by `tools/fsr/fetch.sh` and carry their own licence (`tools/fsr/NOTICE.md`).

## Part of
- Machin Engine (ME): https://github.com/javimosch/machin-engine
- Machin Games (MG): https://machin-games.intrane.fr/
- Machin Technologies tools (MT tools): https://machin-technologies.intrane.fr/
