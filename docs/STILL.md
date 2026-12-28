# Stills with Vulkan: `tools/still`

A small host that runs a compute shader over a snapshot and writes a PNG: for a high-quality still or a sequence, beside the software renderer. It is view only, nothing of it enters the sim or `world_hash`. `eng-read` does not need it and stays free of Vulkan.

    ./build-still.sh example                                   # -> ./still and the example shader
    ./eng-read hq-export -o /tmp/s.snap                        # the flight terrain as a snapshot
    ./still render /tmp/s.snap tools/still/example/terrain.spv /tmp/s.png --size 1920x1080 --spp 9

Needs machin, the Vulkan headers and, to compile shaders, `glslangValidator`: by default those of a sibling [machin-vk](https://github.com/javimosch/machin-vk) checkout, else the system's (`VKHEADERS`, `GLSLANG`). At run time only the Vulkan loader and a driver; without a graphics card a software driver works, slowly.

`still guide` states the contract between host, shader and files; `still help-json` lists commands, flags and exit codes. The host takes the first discrete GPU, else the first device. A still of the same snapshot on the same machine and driver comes out the same; across drivers it need not, so these pictures are not goldens.

- A game brings its own shader and its own snapshot exporter. `tools/still/example/terrain.comp` is the smallest useful one.
- `STILL_OPT=1` turns shader optimisation on. It is off because a large shader took about 30 s to compile with it on an AMD card and 7 s without, for the same render time.
- Each still is drawn one 128 px tile per submit, so a system watchdog never sees a long dispatch.
- Contract 1 (`still guide`): games rely on the push bytes, the buffers and the passes; change them only with a new number.
- Tried on Linux with a software driver. **Not tried on Windows or on a graphics card.**
- Test: `tests/still.sh` (not part of `tests/run.sh`, which must pass without Vulkan).
