# The draw loop: `eng draw`

A program opens its window once and stays running. While somebody watches it, a new shader or a new number reaches the screen without a restart. It is for what has to be looked at; behaviour is still checked headless first.

    eng draw start --run "PROGRAM ARGS"   # starts it in ENG_DRAW_DIR and waits until it is ready
    eng draw reload sky.frag.spv          # copies compiled shaders into shaders/ and takes them in
    eng draw set sun 0.8 0.25 -0.5        # a shader value, by name; sky.fov for one program only
    eng draw unset                        # back to the program's own values
    eng draw set bloom 0.4 1.2 3          # where the program has bloom on: strength, threshold, radius (docs/RASTER.md)
    eng draw view 9000 -500               # camera heading and pitch, if the program has one
    eng draw shot -o now.jpg              # one picture, fetched (.png for the full size)
    eng draw shot --at 2.5 -o then.jpg    # the picture the camera path has at 2.5 s
    eng draw reload fly.txt               # a new camera path; the window replays it
    eng draw stop

`shot` waits up to 90 s for its answer (a large picture takes a while), the others 20 s; `--wait S` changes it.

`ENG_DRAW_DIR` is the program's folder. `ENG_DRAW_SSH` is a Windows test PC to run it on (unset: this machine). On a test PC, somebody must be logged in: the window is started by a scheduled task that is deleted at once. Neither variable belongs in a repo.

Try it with ME's example (needs zig for the Windows build; see `build-raster.sh`):

    TARGET=windows ./build-raster.sh example win/raster.exe     # then copy raster.exe and raster.exe.d/shaders to the PC
    eng draw start --run "raster.exe draw . --window"

Measured once with the example, a Windows PC with a graphics card on the local network: 0.7 s for `reload`, of which 47 ms in the program; about 1 s from saving a shader to seeing it, compile included; 0.4 s for `set`.

## What it does not do

- A refused shader or `uniforms.txt` stays in the folder. The running program keeps what it had, but it will not start again until the file is put right.
- A change to the program's code still needs a build, `stop` and `start`.
- A second sky or second shadows (`gp_second`) are remade only when the program makes them again.
- `set` changes a value on its way to the shaders. It does not change what the program computed from it, such as a shadow matrix from the sun.
- `reload` cannot add, remove or rename programs, or change the font, surfaces or grid: it answers `restart_needed`.
- The window loop flies through everything: no walking, no collision, no sound.

## A fly-in, then free flight

`engine/vk/view.src.in` is the whole window loop. A program opens `gp`, loads what it draws and hands over one function:

    why := view_run(dir, window, seconds, idle, start, func(v, out) {
        // set the camera's numbers from v, then gp_begin() .. your draws .. and:
        return gp_end(out)
    })

`v` is a `ViewCam`: `x y z heading shift lens pitch t aspect`. `view_basis(v)` gives right, up and forward; how a camera becomes a matrix stays the program's. `start` is the camera when there is no path.

`DIR/fly.txt` is the path, a smooth curve through its keys that starts and ends at rest:

    speed 4                                     # flying, units a second
    tilt pitch                                  # or shift: a level camera that keeps verticals upright
    key 0   0 9 -30   0 0 0.44 -4.5             # key SECONDS x y z heading shift lens [pitch]
    key 4   14 6 -12  -45 0 0.44 -8

In the window: `W A S D` move, `E` or space up, `Q` down, shift faster, a click takes the mouse (arrows turn too), `R` replays the fly-in, `K` adds the camera to `fly.txt` as a new key (fly a path yourself this way), `Esc` lets the mouse go and then closes. With `view`, `eng draw view HEADING TILT` turns the camera, in hundredths.

To build, copy what `build-raster.sh` does: your `gp.h` from `engine/vk/gp.h.in`, the path of it put in place of `@GPH@` in `view.src.in`, and `machin encode` of `engine/05_cli.src` if you use it, `engine/08_draw.src`, `engine/09_view.src`, that file and your program. The program must not declare the functions `view.src.in` declares (machin refuses a second time). `uniforms.txt` must give each program its kind (docs/RASTER.md).

On a Windows PC with a graphics card, the path, `--at`, `W` and `K` were tried once, with keys sent to the window. The mouse was not.

## For the program

`engine/08_draw.src` carries the requests; `engine/vk/gp.h` has `gp_reload()` and `gp_override()`. A program with its own loop calls `dr_open`, then `dr_next` once a picture, answers with `dr_ok` or `dr_no`, and ends when `dr_over` says so.

The files, in `DIR/draw`: `cmd` is one line `ID VERB [ARGS]` ending in a newline (a half-copied file has none yet); `done` is the answer, one JSON line with the same `id`; `ready` appears once the program listens. No port is opened and nothing is killed: the program ends on `stop`, after `--seconds`, after `--idle` without a request, or when its window is closed.
