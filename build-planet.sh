#!/bin/sh
# planet (games/planet): usage ./build-planet.sh [native|windows|app|linux-app|gl|gl-windows] [out]      (or only: out)
#   native  -> ./planet          CLI: shot, flight (ray march), splat-shot, splat-flight, splat-trace, splat-serve
#   windows -> ./planet.exe      the same CLI cross-built with zig
#   gl      -> ./planet-gl       CPU picture against graphics card picture, without a window (gl-windows -> ./planet-gl.exe)
#   app     -> ./planet-app.exe  native Win32 desktop app (CPU; the graphics card on request, key V), cross-built with zig
#   linux-app -> ./planet-app   the same app in an X11 window (libX11 is loaded at run time)
# Programs list their files explicitly: engine/splat and engine/winapp are opt-in modules (not part of eng-read).
set -e
KIND=native
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
  native|windows|app|linux-app|gl|gl-windows) KIND=$1; shift ;;
esac
OUT=$1; [ $# -le 1 ] || { echo "too many words: $* (see $0 --help)" >&2; exit 80; }
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
CORE="engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src"
SPLAT="engine/splat/00_base.src engine/splat/10_pool.src engine/splat/20_draw.src engine/splat/30_trace.src"
P=games/planet
WORLD="$P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src"
case $KIND in
  gl)      machin encode $CORE $SPLAT engine/splatgl/splat_gl.src $WORLD $P/gpu.src $P/gpu_check.src > $T/planet-gl.mfl
           machin build $T/planet-gl.mfl -o "${OUT:-planet-gl}" ;;
  gl-windows) machin encode $CORE $SPLAT engine/splatgl/splat_gl.src $WORLD $P/gpu.src $P/gpu_check.src > $T/planet-gl.mfl
           machin build $T/planet-gl.mfl --target windows -o "${OUT:-planet-gl.exe}" ;;
  linux-app) grep -v "^    link " engine/winapp/winapp.src > $T/winapp.src
           machin encode $CORE $SPLAT engine/splatgl/splat_gl.src $T/winapp.src $P/gpu.src $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src $P/app.src > $T/planet-app.mfl
           machin build $T/planet-app.mfl -o "${OUT:-planet-app}" ;;
  windows) machin encode $CORE $SPLAT $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src $P/seats.src $P/serve.src $P/patch.src $P/cli.src > $T/planet.mfl
           machin build $T/planet.mfl --target windows -o "${OUT:-planet.exe}" ;;
  app)     machin encode $CORE $SPLAT engine/splatgl/splat_gl.src engine/winapp/winapp.src $P/gpu.src $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src $P/app.src > $T/planet-app.mfl
           machin build $T/planet-app.mfl --target windows -o "${OUT:-planet-app.exe}" ;;
  *)       machin encode $CORE $SPLAT $P/planet.src $P/chart.src $P/cube.src $P/trees.src $P/sun.src $P/worlds_hooks.src $P/worlds.src $P/rivers.src $P/walk.src $P/real.src $P/earth.src $P/seats.src $P/serve.src $P/patch.src $P/cli.src > $T/planet.mfl
           machin build $T/planet.mfl -o "${OUT:-planet}" ;;
esac
