#!/bin/sh
# still: the Vulkan still host (tools/still, engine/vk/still.h). Optional: nothing else needs it.
#   ./build-still.sh [out]             needs machin and the Vulkan headers
#   ./build-still.sh example [out]     also needs glslangValidator: builds ./still and the example shader
# VKHEADERS / GLSLANG default to a sibling machin-vk checkout, then to the system's.
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
ROOT=$(pwd)
EX=""
if [ "$1" = example ]; then EX=1; shift; fi
OUT=${1:-still}
VKINC=${VKHEADERS:-$ROOT/../machin-vk/third_party/Vulkan-Headers/include}
[ -f "$VKINC/vulkan/vulkan.h" ] || VKINC=/usr/include
[ -f "$VKINC/vulkan/vulkan.h" ] || { echo "Vulkan headers not found (set VKHEADERS to the folder that holds vulkan/vulkan.h)" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# machin takes the extern header path literally, so real paths are substituted into build copies
sed "s|@VKINC@|$VKINC|" engine/vk/still.h > "$T/still.h"
sed "s|@STILL_H@|$T/still.h|" tools/still/50_main.src > "$T/still.src"
machin encode engine/05_cli.src engine/06_util.src engine/10_png.src "$T/still.src" > still.mfl
machin build still.mfl -o "$OUT"
[ -n "$EX" ] || exit 0
G=${GLSLANG:-$ROOT/../machin-vk/third_party/glslang/bin/glslangValidator}
[ -x "$G" ] || G=$(command -v glslangValidator) || { echo "glslangValidator not found: set GLSLANG" >&2; exit 1; }
"$G" -V --target-env vulkan1.1 tools/still/example/terrain.comp -o tools/still/example/terrain.spv >/dev/null
