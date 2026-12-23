#!/bin/sh
# eng-sim: the sim alone (headless/sources.txt). usage: ./build-headless.sh [out]   (same Jolt setup as build.sh)
set -e
cd "$(dirname "$0")"
JB="${JOLT_BUILD:-$PWD/../jolt-build}"
[ -f jolt/libjxshim.a ] || sh jolt/build-shim.sh
machin encode $(grep -v '^#' headless/sources.txt) > eng-sim.mfl
machin build eng-sim.mfl -o "${1:-eng-sim}" --ldflags "-L$PWD/jolt -L$JB"
