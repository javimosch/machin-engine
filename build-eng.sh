#!/bin/sh
# eng: the game build loop tool (tools/eng). Needs only machin. usage: ./build-eng.sh [out]
set -e
cd "$(dirname "$0")"
machin encode engine/05_cli.src engine/08_draw.src tools/eng/*.src > eng.mfl
machin build eng.mfl -o "${1:-eng}"
