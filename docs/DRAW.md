# The draw loop: `eng draw`

A program opens its window once and stays running. While somebody watches it, a new shader or a new number reaches the screen without a restart. It is for what has to be looked at; behaviour is still checked headless first.

    eng draw start --run "PROGRAM ARGS"   # starts it in ENG_DRAW_DIR and waits until it is ready
    eng draw reload sky.frag.spv          # copies compiled shaders into shaders/ and takes them in
    eng draw set sun 0.8 0.25 -0.5        # a shader value, by name; sky.fov for one program only
    eng draw unset                        # back to the program's own values
    eng draw view 9000 -500               # camera heading and pitch, if the program has one
    eng draw shot -o now.jpg              # one picture, fetched (.png for the full size)
    eng draw stop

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
- `view` is answered by the program; ME's example has no such camera and says `not_supported`.

## For the program

`engine/08_draw.src` carries the requests; `engine/vk/gp.h` has `gp_reload()` and `gp_override()`. Copy the loop from `draw` in `tools/raster/50_main.src`: `dr_open`, then `dr_next` once a picture, answer with `dr_ok` or `dr_no`, end when `dr_over` says so.

The files, in `DIR/draw`: `cmd` is one line `ID VERB [ARGS]` ending in a newline (a half-copied file has none yet); `done` is the answer, one JSON line with the same `id`; `ready` appears once the program listens. No port is opened and nothing is killed: the program ends on `stop`, after `--seconds`, after `--idle` without a request, or when its window is closed.
