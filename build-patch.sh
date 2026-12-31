#!/bin/sh
# patch-walk (games/patch): walk about on a patch written by `planet patch` (docs/PATCH.md), drawn by the Vulkan raster layer.
#   ./build-patch.sh [out]              ./patch-walk and the folder <out>.d: shaders and ground pictures
#   TARGET=windows ./build-patch.sh out.exe       a Windows program, from Linux (needs zig; VKHEADERS must not be the system folder)
# Needs machin, the Vulkan headers, on Linux the X11 headers, glslangValidator, and texgen (machin-texgen) for the ground.
# VKHEADERS / GLSLANG as in build-raster.sh, TEXGEN: the program, default `texgen`. The pictures are made once and kept.
set -e
case "$1" in -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
cd "$(dirname "$0")"
ROOT=$(pwd); OUT=${1:-patch-walk}; P=games/patch
VKINC=${VKHEADERS:-$ROOT/../machin-vk/third_party/Vulkan-Headers/include}
[ -f "$VKINC/vulkan/vulkan.h" ] || VKINC=/usr/include
[ -f "$VKINC/vulkan/vulkan.h" ] || { echo "Vulkan headers not found (set VKHEADERS to the folder that holds vulkan/vulkan.h)" >&2; exit 1; }
G=${GLSLANG:-$ROOT/../machin-vk/third_party/glslang/bin/glslangValidator}
[ -x "$G" ] || G=$(command -v glslangValidator) || { echo "glslangValidator not found: set GLSLANG" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
sed "s|@VKINC@|$VKINC|;s|@STB@||;s|@FSR@|$ROOT/engine/vk/fsr.h|;s|^//@LETTERS@\$||" engine/vk/gp.h.in > "$T/gp.h"
sed "s|@GPH@|$T/gp.h|" $P/main.src > "$T/main.src"
build() { machin encode engine/05_cli.src engine/06_util.src engine/10_png.src $P/land.src $P/shapes.src "$T/main.src" > "$T/p.mfl"; if [ "$1" = windows ]; then machin build "$T/p.mfl" --target windows --ldflags "-lgdi32" -o "$2"; else machin build "$T/p.mfl" -o "$2"; fi; }
build "$TARGET" "$OUT"
D=${OUT%.exe}.d; mkdir -p "$D/shaders"
spv() { cat $P/shaders/common.glsl $P/shaders/$1 > "$T/s.$3"; "$G" -V --target-env vulkan1.0 $4 "$T/s.$3" -o "$D/shaders/$2.$3.spv" > "$T/log" 2>&1 || { cat "$T/log" >&2; exit 1; }; }      # FILE PROGRAM STAGE
for n in sky land thing; do spv $n.vert $n vert; spv $n.frag $n frag -DFRAG; done
for n in land thing; do spv $n.vert ${n}deep vert -DDEEP; spv deep.frag ${n}deep frag; done
cp $P/shaders/uniforms.txt "$D/shaders/"
# the ground: made again only when a material changed
cat $P/materials/*.mat | cksum > "$T/sum"
if ! cmp -s "$T/sum" "$D/surf.sum"; then
  X=${TEXGEN:-texgen}; command -v "$X" > /dev/null || { echo "texgen not found (https://github.com/javimosch/machin-texgen; or set TEXGEN)" >&2; exit 1; }
  X=$(command -v "$X"); for m in soil rock scree sand; do (cd $P/materials && TEXGEN_TELEMETRY=0 "$X" render $m.mat --out "$T/$m" --size 1024 > "$T/$m.log" || touch "$T/bad") & done; wait
  [ ! -e "$T/bad" ] || { cat "$T"/*.log >&2; exit 1; }
  H=$OUT; [ "$TARGET" = windows ] && { build native "$T/host"; H=$T/host; }
  case $H in /*) ;; *) H=./$H ;; esac; "$H" surf "$T" "$D/surf.rgba" > "$T/log" || { cat "$T/log" >&2; exit 1; }; cp "$T/sum" "$D/surf.sum"
fi
echo "built $OUT and $D"
