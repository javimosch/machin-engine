# Vision

## The engine
A deterministic, headless game engine written in machin, designed for agent swarms rather than human editors: many CPU-only instances of the same game run in parallel from journals, find bugs by invariant and replay, and report causes (`explain --why`), while one agent changes code in a loop that costs few tokens.

Inspired by the observation that an engine's value for AI agents is its feedback loop: fast build, replayable bugs, introspection, parallel headless runs. machin adds what Rust-class engines do not: terse, annotation-free source (low output tokens), compile through C to native/WASM, and a language small enough to carry in context.

## The game it is proving itself on
A low-res (352x192, software rendered) **Battlezone-spirit combined-arms game**: one persistent world where you fly a ship, land, eject, fight on foot, and mount vehicles. Today: flight with Jolt physics, landing, eject and parachute, on-foot FPS, noise-driven enemies, a hover tank, destructible structures, C4, and rigged soldiers. Next classes: more hover tanks, then naval, mechs and submarines, all reading the same input journal.

Tone: arcade, readable silhouettes, strong HUD. The 352x192 look is the visual identity, not a stopgap.

## Why deterministic
It buys, in one design: replay, bug reports as journals, golden-frame regression, automated balance runs with thousands of seeded bots, cross-machine verification, and later lockstep netcode over the journal.

## Shape of the project
- `engine/`: generic pieces (raster, loaders, FX, skins, world), no game names.
- `games/<name>/`: games built on it; scenarios as data via [decor](https://github.com/javimosch/decor).
- Tools around it: etincelle (flipbook FX), refrain (audio), terroir (world data), carto-bauges (rigged characters) are used where they fit, as separate repos.

## Open questions
- When does the engine/game split become two repos (a stable engine API, a second game)?
- Rendering: stay software, or add a second renderer behind the same snapshot contract (GPU, WebGPU preview)?
- Networking: lockstep over the journal first; relay servers later.
