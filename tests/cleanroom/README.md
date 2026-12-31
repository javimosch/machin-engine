# Clean-room tests: what can a newcomer's agent do from the repository link?

`run.sh LEVEL` starts a fresh container (2 cores, 6 GB, no GPU), gives an agent (Devin CLI, SWE-2.1) the brief in `levels/` and nothing else, and keeps its report in `runs/`. It copies the Devin and Colab sign-ins of the person running it into the container and removes them afterwards. Build the image first: `docker build -t me-cleanroom .`

Goal (owner): someone gives their agent this repository's link and it can build an interactive game or presentation. Desktop build first where it helps, web build too.

## Levels
1. build and test (done)
2. a small new game of its own: walk, collect, win (done)
3. animate a ready-made character
4. put it in the game and walk it around
5. a web build, checked in a headless browser
6. generate a new character (needs a signed-in Colab)

One level at a time: each stall becomes a fix or an issue, then the level is rerun.

## Findings so far (31 December 2026)

**Level 1.** First run hit the one-hour limit: four checks could never pass without `./data`, which is not in the repository. Fixed (they now skip with a reason). Second run: green in 15 minutes, no human help. It then found: zlib and OpenSSL headers and the PATH step missing from the README, silent skips, a misleading `eng` failure message, `make -j4` hard-coded. All fixed on `main` (c31e6a85, 312c2280).

**Level 2.** Passed in 28 minutes, but ME gave little: it reused the input journal (record and replay), PNG writing, the software renderer and the font. It wrote its own build script, camera, ground, walker, pickups, win rule, headless test command and keyboard window (bringing in raylib), and copied ME's engine files into the game because nothing says how a separate project depends on ME. Nothing in its report shows it considered the Vulkan raster layer.

Gaps: no starter project; no documented way to depend on ME from outside; `draw_mesh` lives in a demo game, not in `engine/`; no game window or keyboard module; no flat ground, walker or pickup; the camera's pitch sign and the font's character set are only in the source.

**Proposed next step (not started, not decided):** a starter a new project copies (walk, camera, one pickup, headless test, window, one build command) that points at a ME checkout; then rerun level 2. Open choice: it draws with the Vulkan raster layer (better looking, needs a game window ME does not have; a WebGL2 back end exists outside this repository and is on the roadmap to port) or with the software renderer (runs anywhere now, looks basic).

## Other gaps found along the way
- Character and animation workflows exist only as skills on the owner's machine. The public `elan` release has no Ajian Motion path ([elan#16](https://github.com/javimosch/elan/issues/16)).
- Web builds: `main` can time one (`eng phone`) but cannot produce one.
- No skinned characters were found in the Vulkan layer; the `scene` tool's scenes cannot be used inside a playable game.
