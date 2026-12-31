#!/bin/sh
# raster: the Vulkan raster layer (engine/vk/gp.h) and ME's example scene. Optional: nothing else needs it.
#   ./build-raster.sh [out]             needs machin, the Vulkan headers and, on Linux, the X11 headers
# TARGET=windows ./build-raster.sh ... out.exe   a Windows program, from Linux (needs zig; VKHEADERS must not be the system folder)
#   ./build-raster.sh example [out]     also needs glslangValidator: builds ./raster and the folder <out>.d with its shaders
# VKHEADERS / GLSLANG default to a sibling machin-vk checkout, then to the system's.
# STB=DIR (holds stb_truetype.h) turns letters on; FONT=FILE.ttf is then copied into the example's folder.
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
ROOT=$(pwd)
EX=""
if [ "$1" = example ]; then EX=1; shift; fi
OUT=${1:-raster}
VKINC=${VKHEADERS:-$ROOT/../machin-vk/third_party/Vulkan-Headers/include}
[ -f "$VKINC/vulkan/vulkan.h" ] || VKINC=/usr/include
[ -f "$VKINC/vulkan/vulkan.h" ] || { echo "Vulkan headers not found (set VKHEADERS to the folder that holds vulkan/vulkan.h)" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
LETTERS=""
if [ -n "$STB" ]; then
  [ -f "$STB/stb_truetype.h" ] || { echo "no stb_truetype.h in STB=$STB" >&2; exit 1; }
  STB=$(cd "$STB" && pwd); LETTERS='#define GP_LETTERS'
fi
# machin takes the extern header path literally, so real paths are substituted into build copies
sed "s|@VKINC@|$VKINC|;s|@STB@|$STB|;s|@FSR@|$ROOT/engine/vk/fsr.h|;s|^//@LETTERS@\$|$LETTERS|" engine/vk/gp.h.in > "$T/gp.h"
sed "s|@GPH@|$T/gp.h|" tools/raster/50_main.src > "$T/raster.src"
sed "s|@GPH@|$T/gp.h|" engine/vk/view.src.in > "$T/view.src"
machin encode engine/05_cli.src engine/06_util.src engine/08_draw.src engine/09_view.src "$T/view.src" "$T/raster.src" > raster.mfl
if [ "$TARGET" = windows ]; then machin build raster.mfl --target windows --ldflags "-lgdi32" -o "$OUT"; else machin build raster.mfl -o "$OUT"; fi
[ -n "$EX" ] || exit 0
G=${GLSLANG:-$ROOT/../machin-vk/third_party/glslang/bin/glslangValidator}
[ -x "$G" ] || G=$(command -v glslangValidator) || { echo "glslangValidator not found: set GLSLANG" >&2; exit 1; }
D=$OUT.d; rm -rf "$D/shaders"; mkdir -p "$D/shaders"
spv() { "$G" -V --target-env vulkan1.0 $3 "$1" -o "$D/shaders/$2.spv" > "$T/glsl.log" || { cat "$T/glsl.log" >&2; exit 1; }; }      # FILE NAME
for f in tools/raster/example/*.vert tools/raster/example/*.frag engine/vk/text.vert engine/vk/text.frag; do spv "$f" "$(basename "$f")"; done
cp tools/raster/example/uniforms.txt "$D/shaders/uniforms.txt"
if [ -n "$LETTERS" ] && [ -n "$FONT" ]; then mkdir -p "$D/font"; cp "$FONT" "$D/font/letters.ttf"; echo "font font/letters.ttf" >> "$D/shaders/uniforms.txt"; fi
# the same scene with bloom (raster shot|draw ... --bloom): shaders that give linear light, and the "bloom" line
rm -rf "$D/bloom/shaders"; mkdir -p "$D/bloom/shaders"
for f in tools/raster/example/*.vert tools/raster/example/*.frag engine/vk/text.vert engine/vk/text.frag engine/vk/bloom.comp; do
  "$G" -V --target-env vulkan1.0 -DLINEAR "$f" -o "$D/bloom/shaders/$(basename "$f").spv" > "$T/glsl.log" || { cat "$T/glsl.log" >&2; exit 1; }
done
cp "$D/shaders/uniforms.txt" "$D/bloom/shaders/uniforms.txt"; echo "bloom 0.25 1.0 2.0 gamma" >> "$D/bloom/shaders/uniforms.txt"
if [ -d "$D/font" ]; then cp -r "$D/font" "$D/bloom/"; fi
# the same scene with a shape of 128 bones (raster shot ... --bones whole|parts)
rm -rf "$D/bones/shaders"; mkdir -p "$D/bones"; cp -r "$D/shaders" "$D/bones/shaders"
B=tools/raster/example/bones; cat $B/uniforms.txt >> "$D/bones/shaders/uniforms.txt"
spv $B/skin.vert ../bones/shaders/skin.vert; spv $B/skin.vert ../bones/shaders/skindeep.vert -DDEEP
spv $B/skin.vert ../bones/shaders/part.vert -DPART; spv $B/skin.vert ../bones/shaders/partdeep.vert "-DPART -DDEEP"
for n in skin part; do cp "$D/shaders/solid.frag.spv" "$D/bones/shaders/$n.frag.spv"; cp "$D/shaders/deep.frag.spv" "$D/bones/shaders/${n}deep.frag.spv"; done
if [ -d "$D/font" ]; then cp -r "$D/font" "$D/bones/"; fi
