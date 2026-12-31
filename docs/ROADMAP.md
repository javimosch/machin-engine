# Roadmap

Status as of 2026-12-31. Each stage ends with tests, goldens and a frame-time check. Order is intent, not a promise.

## Done
- **Engine seed:** software 3D, replay/verify/golden/explain/swarm, parallel renderers, serve-path hash test.
- **Flight:** Jolt ship, aero, VTOL, landing gear, parking brake, terrain assist, cockpit, head look, third person.
- **On foot:** eject and parachute, walk/run/crouch/jump, rifle, noise model.
- **Combat:** noise-driven soldiers, hover tank (drive, cannon, ship collision), C4, rigid-body destruction (lattice mast topple, ship breakup), etincelle FX.
- **Scenarios as data:** `.dec` -> `plan.json` -> engine, with `hovertank`, `soldier`, `mast`, `player`, `ship`.
- **Rigged humanoids:** SKN1 skins (machin-carto-bauges), soldiers and third-person player.
- **Repo:** folder split (`engine/`, `games/`, `app/`), AGENTS.md, public.
- **CLI for agents:** command catalog, `help-json`, embedded `guide`, typed errors.
- **Headless first:** named state, events with causes, `.check` files, sim-only build.
- **Loop:** `eng` runs a game's edit-to-see steps and times them.
- **FSR:** optional header for Vulkan renderers (Windows).
- **Vulkan stills:** `tools/still` runs a compute shader over a snapshot.
- **Phone check:** `eng phone` times a web build at a phone's size.
- **Splat planet:** a planet from orbit to eye height without a mode switch, `games/planet` on `engine/splat`. Drawn on the CPU; the graphics card is
  optional (`engine/splatgl`, a key in the app).
- **Procedural worlds:** four kinds from a seed, with climate, plants, lakes, rivers that join and reach the sea, a sun that moves, and a walker who meets
  solid trunks and swims ([README](../games/planet/README.md)).
- **Streaming server:** the planet drawn on a server and played in a phone or desktop browser.
- **Starter** (`starter/`): the smallest complete game, with journal, replay and hash; one command each for native, a static web page (wasm) and a
  Windows window, all with the same hash. Software renderer.
- **Slides example** (`examples/slides`): a deck from one text file, same three builds.
- **For newcomers and agents:** `llms.txt`, [WORKFLOWS.md](WORKFLOWS.md) with recipes tested on a fresh clone, `tools/doctor.sh` with pinned install commands.
  Tested from an empty home without a compiler, and by fresh agents who had only the repo link.

## Now: everything reusable lives in ME
The goal: any codebase that builds on ME reuses its features, and the line between engine and game is clear.

**A feature counts as moved only when a game builds it from ME and has deleted its own copy.**

1. **Raster layer** (Vulkan), with an example of ME's own. A first version is in (`engine/vk/gp.h`, [RASTER.md](RASTER.md)); not yet proven on a real card by a game.
2. **A small library that knows nothing of game state:** run-length input journal, state hash, test runner (record, replay against pinned results, many seeded runs). Journal, state-hash folding and record/replay are in (`engine/07_journal.src`, [JOURNAL.md](JOURNAL.md)), used by both of ME's games; many seeded runs are still the alley demo's own.
3. **What games share:** mesh kit and light baking with its packed format; window, start-up, pause and settings pages, key handling; screenshot and film modes; on-screen text; sound; effects; browser test and packing tools.
4. **One command each for a desktop and a web build** (owner, 2026-12-28). For the software renderer this is done (starter, slides). For games on the graphics card a first version exists inside a game built on ME and has replayed its pinned runs in wasm. In order:
   1. One set of drawing calls with two back ends, Vulkan (the raster layer) and WebGL2; shaders written once and translated by a tool.
   2. One start, pause and settings page and window: keys, touch controls, the sound mixer (which runs unchanged in wasm).
   3. One small manifest per game: name, sources, shaders, shapes, keys, words.
   4. `eng desktop` and `eng web`: build, pack, search for private names, replay recorded runs against their pinned results.

   The next new game built on ME starts on this from its first day.

How a game adopts it: at the start of a new piece of work, never in the middle of one; by ME commit, with a one-line way back; with no change to recorded runs or reference pictures and no worse frame time or memory. Every module has a prefix of its own (machin has no modules: all names are global), a headless test, and the example as its first user. `engine/` names no game.

## Next for ME's own games
1. **Build speed:** the full build is the loop bottleneck (per-file or incremental builds; `eng` skipping unchanged steps; version stamps in builds). Much of it was a quadratic step in machin's type check ([machin#975](https://github.com/javimosch/machin/pull/975), released in machin v0.154.1): `machin encode` of ME goes from about 19 s to 4 s on v0.154.0.
2. **Enemy patrols and line of sight** (soldiers walk routes from scenario data; vision cone + occlusion by terrain/structures).
3. Wire scenario `hear_walk/run/shot` keys into the AI (currently reported as unused).
4. More enemies per scenario; LOD for skinned figures (4,340 tris each today).
5. Soldier-specific model and clips (idle, aim, run, crouch).
6. Per-system timings for the flight game, and text checks for games other than flight.

## Elsewhere, or waiting
- The orbit spike, a game built on the splat renderer and the worlds, lives in a separate private repo; ME keeps only the generic parts.
- Character animation waits for the tools that make the clips.

## Then
- **Worlds:** steep slopes that stop the walker, depth in lakes and rivers, quicker bricks when moving fast.
- **World from terroir data** behind `tr_height`, with the procedural generator as detail/fallback.
- **Layering:** move replay/hash helpers to `engine/`, split `Ship` into world state and player state, then decide on two repos.
- **Hot reload** of scenarios and scripts with the journal still replaying.
- Audio from refrain recipes, replacing the procedural WebAudio placeholders.
- **More vehicle classes:** naval (buoyancy), mech, submarine.
- **Lockstep netcode spike** over the journal; input-relay server.

## Measure first, always
Token cost per task (cold agent, tokens x tries) on named tasks, with the harness and baseline stated. A first benchmark (6 tasks on the alley demo, ~50k tokens and 4-10 tool calls each, cold agent, n=1) exists; it needs repeats and a comparison stack before it supports a claim.
