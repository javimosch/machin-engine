# FSR: smoothing and upscaling for a Vulkan renderer

`engine/vk/fsr.h` is one optional header. It loads AMD's FSR libraries at run time, tells you in words what is running, and turns pictures drawn with one sample per pixel into smooth ones, at the same size or a larger one. Windows only: elsewhere, without the libraries, or on a chip that cannot run it, `fsr_open` returns -1, `fsr_says()` tells why, and the renderer goes on as before. It is view only: nothing of it enters the simulation or `world_hash`.

## Use
1. Make the Vulkan instance for version 1.2 or later.
2. `fsr_ask` before `vkCreateDevice`: it lists the extensions and features to turn on.
3. `fsr_open(folder, ..., drawn size, full size, flags, NULL)`. The same size twice means smoothing only.
4. For every picture: `fsr_jitter(&x, &y)`, draw with the picture moved by that part of a pixel, then `fsr_run`. Move it in the vertex shader (`gl_Position.xy += shift * gl_Position.w`), not with the viewport: on the test PC a moved viewport left the last column and row dark.
5. `fsr_close` (device idle) and `fsr_open` again when the size changes.

**The first start is slow.** The very first FSR 4 picture for a Windows user took about 20 s on the test PC, while the driver built its shaders; the next starts took none of that. If the program is closed during the wait, the next start waits again. Show a line or a loading screen first.

`fsr_says()` gives a line such as `FSR 4.1.2: 1920x1080 to 1920x1080, 75 MB`, or `FSR: off, ` and the reason. Set `FSR_LOUD=1` to hear AMD's own warnings.

## What the renderer must give
All at the drawn size, one sample per pixel (no multisampling):

| Picture | What it holds |
|---|---|
| colour | linear, before the tone map. If it is already display colour, open with `FSR_COLOUR_SRGB` |
| depth | what you test against; open with `FSR_DEPTH_INVERTED` if near is 1 |
| motion | for every pixel: its place one picture ago minus its place now, as a fraction of the picture, x right, y down, without the jitter |

- Everything that moves needs motion: bent figures, vehicles, and the still world when the camera moves.
- Smoke, sparks and glass: leave the motion of what is behind them.
- Words and menus are drawn afterwards, on the result.
- Set `reset` when the camera jumps, or the old picture shines through.
- Exposure is always automatic: there is no exposure picture in this header, and without either FSR 4 opens but refuses every picture (AMD's answer 6).
- If a thing smears, its motion is wrong. If the whole picture trembles, the jitter is wrong.

## Test
`tools/fsr/fetch.sh FOLDER` gets the libraries (fixed version, hashes checked). `tools/fsr/test.c` needs no game and no window: it draws a moving pattern whose true picture is known, prints how far each version is from it, and how long it takes.
```sh
zig cc -target x86_64-windows-gnu -std=c11 -O2 -I VULKAN_HEADERS tools/fsr/test.c -o fsr-test.exe      # then on Windows: fsr-test.exe FOLDER
zig cc -target x86_64-windows-gnu -std=c2x -w -c -I FOLDER -I VULKAN_HEADERS tools/fsr/check.c -o check.obj   # after fetch.sh FOLDER headers: is AMD's interface still the same?
```

Measured on 24 December 2026 on a Windows 10 test PC with a Radeon RX 6600 (RDNA 2), driver 25.10.30.02:

| | error (0 is the true picture), 960x540 | time at 1920x1080 | memory |
|---|---|---|---|
| one sample, no FSR | 18.9 | | |
| FSR 4.1.2, full size | 11.0 | 7.3 ms | 75 MB |
| FSR 4.1.2, from two thirds | 14.0 | about 7 ms | 75 MB |
| FSR 3.1.6, full size | 15.1 | 1.6 ms | 116 MB |
| FSR 3.1.6, from two thirds | 18.6 | 0.9 ms | 70 MB |

- The times are the lowest of several runs the same day. FSR 4.1.2 took 7.3 to 7.5 ms at full size and 7.1 to 8.1 ms from two thirds. 3.1.6 at full size took 1.6 ms in the later runs, but 3.5 ms in the first one. The PC was shared, and we could not measure what else used the chip.
- AMD lists 2.2 ms for FSR 4 on this chip (drawn at half size). We measured 7.1 ms that way. The reason is not known; the driver is a year older than the library.
- `VK_AMD_device_coherent_memory` must stay off: with it FSR 4 took 9.9 ms instead of 7.3. (The 9.9 was measured once, and other programs may have been using the chip.)
- Frame generation is not covered. Version 4 of it needs an RX 9000 and Windows 11.
