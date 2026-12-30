#!/bin/sh
# solar (games/solar): ./build-solar.sh -> ./solar   (shot: one frame to a PNG; serve: the phone / browser page, streaming)
set -e
cd "$(dirname "$0")"
machin encode engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src engine/splat/00_base.src games/solar/solar.src games/solar/serve.src > /tmp/solar.mfl
machin build /tmp/solar.mfl -o solar
