#!/bin/sh
# eng-sim: the sim alone (headless/sources.txt). usage: ./build-headless.sh [out]   (same Jolt setup as build.sh)
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
JB="${JOLT_BUILD:-$PWD/../jolt-build}"
[ -f jolt/libjxshim.a ] || sh jolt/build-shim.sh
machin encode $(grep -v '^#' headless/sources.txt) > eng-sim.mfl
machin build eng-sim.mfl -o "${1:-eng-sim}" --ldflags "-L$PWD/jolt -L$JB"
