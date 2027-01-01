#!/bin/sh
# patch-walk (games/patch): walk about on a patch written by `planet patch` (docs/PATCH.md), drawn by the Vulkan raster layer.
#   ./build-patch.sh [out]              ./patch-walk and the folder <out>.d: shaders and ground pictures
#   TARGET=windows ./build-patch.sh out.exe       a Windows program, from Linux (needs zig; VKHEADERS must not be the system folder)
# Needs machin, the Vulkan headers, on Linux the X11 headers, glslangValidator, and texgen (machin-texgen) for the ground.
# GROUND: a folder with another net from `ground-net train`. COMPARE=ordinary: also <out>.ordinary.d, for --net --data (docs/NET-GROUND.md)
# VKHEADERS / GLSLANG as in build-raster.sh, TEXGEN: the program, default `texgen`. The pictures are made once and kept.
set -e
case "$1" in -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
[ "$COMPARE" != 1 ] || COMPARE="ordinary slow"; case "$COMPARE" in ""|ordinary|slow|"ordinary slow") ;; *) echo "COMPARE: ordinary, slow or 1" >&2; exit 85 ;; esac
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
build() { machin encode engine/05_cli.src engine/06_util.src engine/10_png.src $P/land.src $P/shapes.src $P/plants.src $P/view.src "$T/main.src" > "$T/p.mfl"; if [ "$1" = windows ]; then machin build "$T/p.mfl" --target windows --ldflags "-lgdi32" -o "$2"; else machin build "$T/p.mfl" -o "$2"; fi; }
build "$TARGET" "$OUT"
D=${OUT%.exe}.d; mkdir -p "$D/shaders"
spv() { cat $P/shaders/common.glsl $P/shaders/leaf.glsl $P/shaders/$1 > "$T/s.$3"; "$G" -V --target-env vulkan1.0 $4 "$T/s.$3" -o "$D/shaders/$2.$3.spv" > "$T/log" 2>&1 || { cat "$T/log" >&2; exit 1; }; }      # FILE PROGRAM STAGE
for n in sky land thing; do spv $n.vert $n vert; spv $n.frag $n frag -DFRAG; done
# the close ground from the net (patch-walk --net): its numbers as a shader function, its learned picture as it is
N=$P/net; L=${GROUND:-$N}; machin encode engine/05_cli.src engine/06_util.src $N/tiles.src $N/train.src $N/score.src $N/main.src > "$T/n.mfl"; machin build "$T/n.mfl" -o "$T/ground-net" > /dev/null
close() { { cat $P/shaders/common.glsl; [ "$1" != net ] || "$T/ground-net" glsl "$L"; cat $P/shaders/close_$1.glsl $P/shaders/land.frag; } > "$T/s.frag"; "$G" -V --target-env vulkan1.0 -DFRAG -DCLOSE "$T/s.frag" -o "$2/shaders/landclose.frag.spv" > "$T/log" 2>&1 || { cat "$T/log" >&2; exit 1; }
  sed "s/@SKINS@/$3/" $P/shaders/uniforms.txt > "$2/shaders/uniforms.txt"; }                                                    # WAY FOLDER LAYERS
spv land.vert landclose vert; close net "$D" 4; cp "$L/ground.lat" "$D/skin.rgba"
for n in land thing; do spv $n.vert ${n}deep vert -DDEEP; done; spv deep.frag landdeep frag; spv thingdeep.frag thingdeep frag
spv thing.vert many vert -DMANY; spv thing.frag many frag "-DFRAG -DMANY"; spv thing.vert manydeep vert "-DDEEP -DMANY"; spv thingdeep.frag manydeep frag      # many of a shape in one call
# the ground: made again only when a material changed
cat $P/materials/*.mat | cksum > "$T/sum"
if ! cmp -s "$T/sum" "$D/surf.sum"; then
  X=${TEXGEN:-texgen}; command -v "$X" > /dev/null || { echo "texgen not found (https://github.com/javimosch/machin-texgen; or set TEXGEN)" >&2; exit 1; }
  X=$(command -v "$X"); all=$(cd $P/materials && ls *.mat | sed 's/\.mat$//')
  printf '%s\n' $all | xargs -P 4 -I{} sh -c 'cd "$1" && TEXGEN_TELEMETRY=0 "$2" render {}.mat --out "$3/{}" --size 1024 > "$3/{}.log" || touch "$3/bad"' - $P/materials "$X" "$T"
  [ ! -e "$T/bad" ] || { cat "$T"/*.log >&2; exit 1; }
  H=$OUT; [ "$TARGET" = windows ] && { build native "$T/host"; H=$T/host; }
  case $H in /*) ;; *) H=./$H ;; esac; mkdir -p "$D/ground"; { "$H" surf "$T" "$D/surf.rgba" && "$H" surf "$T" "$D/ground" $all; } > "$T/log" || { cat "$T/log" >&2; exit 1; }; cp "$T/sum" "$D/surf.sum"
fi
# COMPARE: more folders for --net --data. ordinary: the same ground as ordinary pictures (OUT.ordinary.d, 34 MB); slow: from its teacher (400 MB, for judging); 1: both
if [ -n "$COMPARE" ]; then for w in $COMPARE; do
  C=${OUT%.exe}.$w.d; mkdir -p "$C/shaders"; cp "$D"/shaders/*.spv "$C/shaders/"; ln -f "$D/surf.rgba" "$C/surf.rgba" 2>/dev/null || cp "$D/surf.rgba" "$C/"; close $w "$C" 8; "$T/ground-net" $w "$C/skin.rgba" > /dev/null; done; fi
echo "built $OUT and $D"
