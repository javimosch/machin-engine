#!/bin/sh
# eng: the game build loop tool (tools/eng). Needs only machin. usage: ./build-eng.sh [out]
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
machin encode engine/05_cli.src engine/08_draw.src tools/eng/*.src > eng.mfl
machin build eng.mfl -o "${1:-eng}"
