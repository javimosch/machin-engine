#!/bin/sh
# planet desktop app for Windows (CPU only, native window, no GPU): spikes/planet/build-app.sh -> spikes/planet/planet-app.exe
set -e
cd "$(dirname "$0")/../.."
machin encode engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src spikes/planet/planet.src spikes/planet/splat.src spikes/planet/app.src > /tmp/planet-app.mfl
machin build /tmp/planet-app.mfl --target windows -o spikes/planet/planet-app.exe
