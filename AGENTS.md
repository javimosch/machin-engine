# AGENTS.md

Orientation for agents working on **machin-engine**: a deterministic, headless game engine written in [machin](https://github.com/javimosch/machin) (MFL), built so that AI agents can change it cheaply (tokens x tries). Read this, then `README.md` (setup, CLI), `ENGINE.md` (architecture), `docs/` (vision, roadmap, north star).

## The loop
```sh
./build.sh                          # minutes (114-165 s on a busy 8-core laptop): machin encode of every src under engine/ games/ app/ -> eng-read
tests/run.sh ./eng-read             # no FAIL before a push; without ./data four checks say skip, which is expected
./eng-read fly-shot --scn A --tick 300 -o x.png          # a still (A = air spike, L = land spike); look at it
./eng-read fly-trace --scn L --bot lswalk --ticks 600 --every 100   # one state line per N ticks (--json 1)
```
**Headless first.** What happened is answered by the sim in text; pixels are only for how it looks. Ask with `fly-trace --events | --get | --obs`, pin it with a `games/flight/checks/*.check` file (`fly-check`). Take a still only for lighting, art, readability or feel; if you need one to answer a behaviour question, add the missing query to `games/flight/130_observe.src`. Sim files (`headless/sources.txt`) build without a renderer in seconds (`./build-headless.sh`); drawing goes in `*_view.src`. `eng-read guide` has the rest.

Needs machin >= 0.153 (`machin guide` for the language), Jolt (`sh jolt/build-jolt.sh` once) and, for the alley tests, `./data` (see README setup).

New here? `tools/doctor.sh` (what this computer lacks), [starter/](starter/README.md) (the smallest complete game, to copy; builds in 2 s without Jolt), [docs/WORKFLOWS.md](docs/WORKFLOWS.md) (a card per job: commands, expected output, fixes).

## Tools: MT first
ME works with [Machin Technologies](https://machin-technologies.intrane.fr/) tools whenever one can do the job. Use them and dogfood them; a gap is an issue on that tool's repo, treated as soon as possible. Read [docs/MT-TOOLS.md](docs/MT-TOOLS.md) before making or changing any asset, sound, effect or content tool.

**Look there before writing by hand.** For any asset or world need (a model, a plant, a rock, a building, a sound, an effect, land data, a character), first check https://machin-technologies.intrane.fr/ and the tool it points to; write your own only when none can do it, and file what was missing.

To get a change in front of your eyes, use `eng loop` ([docs/BUILD-LOOP.md](docs/BUILD-LOOP.md)). For a shader or a value that somebody is watching, keep the program running: `eng draw` ([docs/DRAW.md](docs/DRAW.md)).

## Layout
`engine/` game-agnostic (raster, png, glb, font, FX flipbooks, skinned rigs), `engine/world/` terrain/sky/water/trees/grass, `games/flight/` the spaceship + on-foot game, `games/alley/` the first-stage demo and its replay/swarm tools, `app/50_main.src` the CLI router, `engine/vk/` optional Vulkan headers (FSR, stills, raster layer), `tools/` (`eng`, `fsr`, `raster`, `scene`, `still`). One game binary; `eng`, `still`, `raster` and `scene` are their own. Files are numbered only to sort; there is no module system, every function is global.
CLI: every command needs a row in `app/10_catalog.src` (it validates argv and prints `help-json`); errors go through `cli_fail(code, type, message, hint)` in `engine/05_cli.src`, never a bare `exit(1)`.
`starter/` the smallest complete game, `examples/slides/` a presentation from a text file (each with its own build and test, not part of eng-read). Opt-in modules that eng-read leaves out: `engine/splat` (splat renderer), `engine/splatgl` (the same splats on the graphics card, optional), `engine/winapp` (a window on Windows and Linux), `engine/stream` (PNG without zlib), `engine/web` (a program inside a web page).
Rule: `engine/` must not name a game; games may use `engine/`. Put new game code under `games/<name>/`, new generic code under `engine/`.

## The determinism contract (do not break)
A run is a pure function of (scenario, integer input-bitmask journal). State is integers (mm, 1/100 degree); floats live inside one step and are rounded back. No wall clock, no unseeded random in the sim. `world_hash` covers all sim state and is checked: CLI vs live HTTP server (`X-Hash`), and across machines. If you add sim state, **add it to `world_hash`** (`games/flight/118_destruct.src`) and to the serve-path promotion (below), then re-pin the two hashes in `tests/run.sh` (land `8fd0ab90`, air `98d2b814`) in the same commit and say why.
The journal bit table is in `docs/NORTH-STAR.md` (appendix). Pulses (eject, dismount, fire, C4) are single-tick journal entries, never client latches.

## machin gotchas that cost real time here
- **`arena {}` frees everything allocated inside.** A struct kept outside the block whose slice fields were built inside points at freed memory (silent garbage, only in the long-running server). Fix: round-trip each slice through a package `var` before the block ends (`g_pen = cs.en; cs.en = g_pen`, see `108_flyserve.src`). New slice state in `Ship` needs the same.
- **Never `append` to a package variable (or reassign a slice into one) in anything that runs per frame.** Each such assignment copies the whole slice into the main arena, which is never freed: the planner leaked ~10 MB a frame this way and took a server to 11 GB in minutes. Use arrays allocated once with `make` plus a counter (see `add_run`, `g_np`, `g_sc`, the planner scratch in `games/planet/cube.src`), and run servers under `systemd-run --scope -p MemoryMax=3G -p MemorySwapMax=0`. `tests/planet.sh` has a memory check; `planet leak-test` / `leak-part` print the resident size per stage.
- `:=` is function-scoped and cannot redeclare a name with another type (`a`, `mx`, `r` bit us): use distinct names or a helper.
- Struct literals are positional with an exact field count (`Ship` has ~72): add new fields at the end and fix `ship_start_p` plus every other literal; error says only "expected N fields".
- No float `abs`/`acos`/`clamp`, no `const` (use `func NAME() (v) { v = ... }`), no nested slice literals. JS `|` is 32-bit: add high journal bits arithmetically.
- **`--safe` evaluates `f()` twice in `f()[i]`** (machin 0.153): with a side effect in `f`, the checked build does something else than the normal one. `split(read(conn), "\n")[0]` waits for ever in a `--safe` server. Bind the result to a variable first.
- `pkill -f pattern` kills your own shell if the pattern is in your command line: use `pkill -x eng-read`.

## Working rules
- Queued work is in beads (`br list`, `br show ID`), committed under `.beads/`. This repo is public: `br` records the local folder as `source_repo_path`, and your user name as `created_by` and comment `author`: before committing, remove the first from `.beads/issues.jsonl` and replace the names with a role (keep the `author` key, or `br` cannot read the file).
- **This repo is public: never name a private game or project in it.** Agents: that covers files, comments, examples, test data, commit messages, branch names, and issues or PRs (including the ones filed on MT tool repos, which are public too). Write "a game built on ME". Also leave out its content (story, characters, art), private paths and machine names. Before every push, search the outgoing diff and commit messages for them.
- Branch, small commits, tests green, then push. Do not change committed goldens/recordings unless the visible change is intended; re-record with `golden update` / the record commands in `tests/run.sh` and mention it.
- One live viewer per machine uses ports 8821-8824; use other ports (`--port N --peers ...`) if one is already running, and never kill another agent's `eng-read`.
- Keep third-party licences straight: MIT code; `assets/fx` flipbooks are etincelle (PolyForm Noncommercial) output; the humanoid skin is MIT (machin-carto-bauges). Do not add assets without a licence note in the README.
- Found a machin gotcha? Record it in [machin-learn](https://github.com/javimosch/machin-learn). Built something worth sharing? awesome-machin.
