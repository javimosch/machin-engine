# Vision

## The engine
A deterministic, headless game engine written in machin, designed for agent swarms rather than human editors: many CPU-only instances of the same game run in parallel from journals, find bugs by invariant and replay, and report causes (`explain --why`), while one agent changes code in a loop that costs few tokens.

**Headless first.** What happened is answered by the sim in text; pixels are only for how it looks. So a game built on ME keeps its simulation apart from its drawing, can be played without a window, and gives an agent a query or a check for every behaviour question.

Inspired by the observation that an engine's value for AI agents is its feedback loop: fast build, replayable bugs, introspection, parallel headless runs. machin adds what Rust-class engines do not: terse, annotation-free source (low output tokens), compile through C to native/WASM, and a language small enough to carry in context.

## The game it is proving itself on
The game in this repo: a low-res (352x192, software rendered) **Battlezone-spirit combined-arms game**: one persistent world where you fly a ship, land, eject, fight on foot, and mount vehicles. Today: flight with Jolt physics, landing, eject and parachute, on-foot FPS, noise-driven enemies, a hover tank, destructible structures, C4, and rigged soldiers. Next classes: more hover tanks, then naval, mechs and submarines, all reading the same input journal.

Tone: arcade, readable silhouettes, strong HUD. For this game the 352x192 look is the visual identity, not a stopgap; it does not limit what the engine can draw for another game.

## Why deterministic
It buys, in one design: replay, bug reports as journals, golden-frame regression, automated balance runs with thousands of seeded bots, cross-machine verification, and later lockstep netcode over the journal.

## Shape of the project
- `engine/`: generic pieces (raster, loaders, FX, skins, world), no game names.
- `games/<name>/`: games built on it; scenarios as data via [decor](https://github.com/javimosch/decor). Other games live in their own repos and build on the same engine.
- Content and tooling come from [Machin Technologies](https://machin-technologies.intrane.fr/) tools whenever one can do the job, and a gap becomes an issue on that tool ([MT-TOOLS.md](MT-TOOLS.md)).
- `eng` takes a change to where it is looked at and times each step ([BUILD-LOOP.md](BUILD-LOOP.md)).

## Open questions
- When does the engine/game split become two repos (a stable engine API, a second game)?
- Rendering: the software renderer is the one in this repo. A Vulkan renderer that games can share is planned behind the same snapshot contract; today only the optional [FSR header](FSR.md) for it and a [host for offline stills](STILL.md) are here. WebGPU preview: open.
- Networking: lockstep over the journal first; relay servers later.
