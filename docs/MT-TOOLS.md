# ME works with MT tools

**Rule (owner, 24 December 2026):** ME works exclusively with [Machin Technologies](https://machin-technologies.intrane.fr/) (MT) tools. Agents working on ME, or building a game with it, use them and dogfood them. A gap in a tool is filed as an issue on that tool's repo and treated as soon as possible; it is not a reason to reach for another tool.

## The loop when a tool falls short
1. Check the tool's own docs and latest release first.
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

"Noncommercial" is PolyForm Noncommercial 1.0.0: a commercial game, including its assets, needs a paid licence.

## Not covered by an MT tool today
These are in use and are not on the MT list. The rule does not say what to do with them, so they wait for the owner:
- Jolt (physics), and the machin compiler's own toolchain (C/C++ compiler, cmake).
- decor (composes scenario `.dec` files into plans).
- Blender, used by Star Western for some meshes.
- Vulkan headers and glslang, for the renderer.
- zig and wasm-opt (web and Windows builds), meshoptimizer and headless Chrome (Star Western shape baking), ffmpeg (clips).
- Packaging and deploy: no MT tool exists for this.
