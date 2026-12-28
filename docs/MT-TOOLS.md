# ME works with MT tools

**Rule (owner, 24 December 2026):** ME works with [Machin Technologies](https://machin-technologies.intrane.fr/) (MT) tools whenever one can do the job. Agents working on ME, or building a game with it, use them, dogfood them, and install the latest release locally when theirs is out of date. A gap in a tool is filed as an issue on that tool's repo and treated as soon as possible; it is not a reason to reach for another tool.

## The loop when a tool falls short
1. Compare the installed version with the latest release (`gh release list -R javimosch/NAME`), install the latest if yours is older, and read its docs.
2. Search its open issues. If the gap is not there, file one on the tool's repo with `gh`: what you were making, the command you ran, what happened, what you needed, and a small input that reproduces it. The repos are public: no private paths, names or unreleased game content.
3. Treat it: fix it in the tool's repo (or hand it to the agent that maintains the tool), then use the released fix in ME. Say in the issue and in your report what is still open.
4. A temporary workaround is allowed only if it links the issue and is removed when the fix lands.

## The tools
From the MT site on 24 December 2026. Check the site for the current list and versions.

| Need | Tool | Licence |
|---|---|---|
| Buildings (GLB, breakable) | [pignon](https://github.com/javimosch/pignon) | noncommercial |
| Trees, bushes, rocks | [bocage](https://github.com/javimosch/bocage) | MIT |
| World terrain from a seed | [terroir](https://github.com/javimosch/terroir) | MIT |
| Materials and textures | [machin-texgen](https://github.com/javimosch/machin-texgen) | MIT |
| Check and preview glTF | [diavolo](https://github.com/javimosch/diavolo) | MIT |
| Rigging | [ossature](https://github.com/javimosch/ossature) | noncommercial |
| Animation clips | [elan](https://github.com/javimosch/elan) | noncommercial |
| Ragdolls (Godot) | [vacille](https://github.com/javimosch/vacille) | noncommercial |
| Fire, smoke, explosions (sprite sheets) | [etincelle](https://github.com/javimosch/etincelle) | noncommercial |
| Cloth | [drape](https://github.com/javimosch/drape) | noncommercial |
| Weather | [meteo](https://github.com/javimosch/meteo) | noncommercial |
| Sound and music | [refrain](https://github.com/javimosch/refrain) | noncommercial |
| Clouds | [machin-clouds](https://github.com/javimosch/machin-clouds) | MIT |
| Ocean | [machin-ocean](https://github.com/javimosch/machin-ocean) | MIT |
| Grass | [OpenGrass](https://github.com/javimosch/opengrass) | MIT |
| Looking at and timing a rendered scene, reading very long shader or C lines (experimental: savings not measured) | [coulisse](https://github.com/javimosch/coulisse) | MIT |

"Noncommercial" is PolyForm Noncommercial 1.0.0: a commercial game, including its assets, needs a paid licence.

## Modelling: what to use
MT has no general modelling tool. Use the MT generator when the job is its kind, otherwise:

| Job | Use |
|---|---|
| Buildings | pignon (noncommercial licence) |
| Trees, bushes, rocks | bocage |
| Simple or medium static props | forma / Sculta: third-party, GPL-3.0; run it jailed, never link, ship or commit its files |
| Vehicles, moving or damaged parts, baked maps | Blender, or Angelo for its agent tools (third-party) |
| People and creatures, stylised or clothed | shape code (signed distance functions) baked to a mesh |
| Realistic bare faces | a CC0 base mesh in Blender |
| Checking any result | `diavolo check`, then `diavolo shot` and look at it |

The two rows on people are a judgement (24 December 2026), not yet benchmarked: a same-brief test of both ways may change them. Plants and rocks stay with bocage.

## Not covered by an MT tool today
These are in use and are not on the MT list. They stay while no MT tool can do their job:
- Jolt (physics), and the machin compiler's own toolchain (C/C++ compiler, cmake).
- decor (composes scenario `.dec` files into plans).
- Blender (mesh authoring).
- Vulkan headers and glslang, for the renderer.
- AMD FSR (optional smoothing and upscaling, Windows, see [FSR.md](FSR.md)): binary libraries, fetched, never committed.
- zig and wasm-opt (web and Windows builds), meshoptimizer and headless Chrome (shape baking), ffmpeg (clips).
- Packaging and deploy: no MT tool exists for this.
