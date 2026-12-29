#!/bin/sh
# scene: a text scene file into a lit picture (docs/SCENE.md). Optional: nothing else needs it.
#   ./build-scene.sh [out]              ./scene, ./scene.d/ (the still shader) and ./scene.view/ (the window program)
#   TARGET=windows ./build-scene.sh     the same for a Windows PC, into ./scene.win/ ('scene push' copies it)
# Needs machin, the Vulkan headers, glslangValidator and, for the window on Linux, the X11 headers;
# for Windows also zig. VKHEADERS / GLSLANG default to a sibling machin-vk checkout, then to the system's.
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
ROOT=$(pwd)
VKINC=${VKHEADERS:-$ROOT/../machin-vk/third_party/Vulkan-Headers/include}
[ -f "$VKINC/vulkan/vulkan.h" ] || VKINC=/usr/include
[ -f "$VKINC/vulkan/vulkan.h" ] || { echo "Vulkan headers not found (set VKHEADERS to the folder that holds vulkan/vulkan.h)" >&2; exit 1; }
G=${GLSLANG:-$ROOT/../machin-vk/third_party/glslang/bin/glslangValidator}
[ -x "$G" ] || G=$(command -v glslangValidator) || { echo "glslangValidator not found: set GLSLANG" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

# machin takes the extern header path literally, so real paths are substituted into build copies
sed "s|@VKINC@|$VKINC|" engine/vk/still.h > "$T/still.h"
sed "s|@STILL_H@|$T/still.h|" tools/scene/host.h > "$T/host.h"
sed "s|@HOST_H@|$T/host.h|" tools/scene/50_main.src > "$T/main.src"
sed "s|@VKINC@|$VKINC|;s|@STB@||;s|@FSR@|$ROOT/engine/vk/fsr.h|;s|^//@LETTERS@\$||" engine/vk/gp.h.in > "$T/gp.h"
sed "s|@GPH@|$T/gp.h|" engine/vk/view.src.in > "$T/view.src"
sed "s|@GPH@|$T/gp.h|" tools/scene/view/50_view.src > "$T/sceneview.src"

spv() { "$G" -V --target-env vulkan1.0 -I"$ROOT/tools/scene/shaders" $3 $4 "$1" -o "$2" > "$T/glsl.log" || { cat "$T/glsl.log" >&2; exit 1; }; }

if [ "$TARGET" = windows ]; then
  DIR=${1:-scene.win}; mkdir -p "$DIR"; EXE=.exe; MAIN=$DIR/scene.exe
  build() { machin build "$1" --target windows --ldflags "$3" -o "$2"; }
else
  MAIN=${1:-scene}; DIR=$(dirname "$MAIN"); EXE=
  build() { machin build "$1" -o "$2"; }
fi
mkdir -p "$DIR/scene.d" "$DIR/scene.view/shaders"

machin encode engine/05_cli.src engine/06_util.src engine/08_draw.src engine/09_view.src \
  engine/10_png.src tools/scene/05_math.src tools/scene/10_model.src tools/scene/20_parts.src tools/scene/25_material.src tools/scene/30_parse.src tools/scene/32_land.src tools/scene/35_outdoor.src tools/scene/36_ready.src tools/scene/40_pack.src "$T/main.src" > "$T/scene.mfl"
build "$T/scene.mfl" "$MAIN" ""
spv tools/scene/shaders/still.comp "$DIR/scene.d/still.spv"
spv tools/scene/shaders/outdoor.comp "$DIR/scene.d/outdoor.spv"
# the same two with materials: scenes without any keep the plain ones
spv tools/scene/shaders/still.comp "$DIR/scene.d/still_tex.spv" -DTEXTURED
spv tools/scene/shaders/outdoor.comp "$DIR/scene.d/outdoor_tex.spv" -DTEXTURED
# rooms in which something stands as a copy of a shape ('define', a mesh used in a room)
spv tools/scene/shaders/still.comp "$DIR/scene.d/still_copies.spv" -DCOPIES
spv tools/scene/shaders/still.comp "$DIR/scene.d/still_tex_copies.spv" -DTEXTURED -DCOPIES
# the 'bloom' line's passes, and the window's uniforms to which 'scene view' adds it
spv engine/vk/bloom.comp "$DIR/scene.d/bloom.spv"
cp tools/scene/view/uniforms.txt "$DIR/scene.d/view.uniforms"
rm -f "$DIR/scene.d/"*.spv.cache
# trees and bushes
mkdir -p "$DIR/scene.d/trees" && cp tools/scene/trees/*.glb "$DIR/scene.d/trees/"
# ME's own materials
mkdir -p "$DIR/scene.d/materials" && cp tools/scene/materials/*.mat "$DIR/scene.d/materials/"
# the rocks that 'scatter' lays down
mkdir -p "$DIR/scene.d/rocks" && cp tools/scene/rocks/*.glb "$DIR/scene.d/rocks/"

sed "s|@GPH@|$T/gp.h|" tools/scene/view/40_follow.src > "$T/follow.src"
machin encode engine/05_cli.src engine/06_util.src engine/08_draw.src engine/09_view.src tools/scene/05_math.src tools/scene/32_land.src \
  "$T/view.src" "$T/follow.src" "$T/sceneview.src" > "$T/sceneview.mfl"
build "$T/sceneview.mfl" "$DIR/scene.view/sceneview$EXE" "-lgdi32"
spv tools/scene/shaders/view.vert "$DIR/scene.view/shaders/trace.vert.spv"
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/plain.frag.spv"
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/tex.frag.spv" -DTEXTURED
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/plain_copies.frag.spv" -DCOPIES
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/tex_copies.frag.spv" -DTEXTURED -DCOPIES
# and the window on outdoor scenes
spv tools/scene/shaders/view_out.frag "$DIR/scene.view/shaders/out.frag.spv"
spv tools/scene/shaders/view_out.frag "$DIR/scene.view/shaders/out_tex.frag.spv" -DTEXTURED
# the same four giving linear light, for scenes with a 'bloom' line
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/bloom_plain.frag.spv" -DLINEAR
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/bloom_tex.frag.spv" -DLINEAR -DTEXTURED
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/bloom_plain_copies.frag.spv" -DLINEAR -DCOPIES
spv tools/scene/shaders/view.frag "$DIR/scene.view/shaders/bloom_tex_copies.frag.spv" -DLINEAR -DTEXTURED -DCOPIES
spv tools/scene/shaders/view_out.frag "$DIR/scene.view/shaders/bloom_out.frag.spv" -DLINEAR
spv tools/scene/shaders/view_out.frag "$DIR/scene.view/shaders/bloom_out_tex.frag.spv" -DLINEAR -DTEXTURED
spv engine/vk/bloom.comp "$DIR/scene.view/shaders/bloom.comp.spv"
cp "$DIR/scene.view/shaders/plain.frag.spv" "$DIR/scene.view/shaders/trace.frag.spv"      # 'scene view' puts in the one the scene wants
cp tools/scene/view/uniforms.txt "$DIR/scene.view/shaders/uniforms.txt"
head -c 16 /dev/zero > "$DIR/scene.view/shaders/tex.bin"      # no textures: 'scene view' writes the scene's own
echo "built $MAIN, $DIR/scene.d, $DIR/scene.view"
