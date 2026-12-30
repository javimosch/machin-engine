#!/bin/sh
# planet spike: standalone program (no Jolt). usage: spikes/planet/build.sh [native|windows]
set -e
cd "$(dirname "$0")/../.."
machin encode engine/06_util.src engine/10_png.src engine/20_soft.src spikes/planet/planet.src spikes/planet/splat.src spikes/planet/cli.src > /tmp/planet.mfl
case "${1:-native}" in
  windows) machin build /tmp/planet.mfl --target windows -o spikes/planet/planet.exe ;;
  *) machin build /tmp/planet.mfl -o spikes/planet/planet ;;
esac
