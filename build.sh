#!/bin/sh
# eng-read: machin engine seed (decor reader, alley, flight). needs machin >= 0.153 and, for the flight scene, JoltPhysics:
#   ../jolt-src (JoltPhysics v5.2.0 sources) and ../jolt-build/libJolt.a (see jolt/build-jolt.sh), plus jolt/libjxshim.a (jolt/build-shim.sh)
set -e
cd "$(dirname "$0")"
JB="${JOLT_BUILD:-$PWD/../jolt-build}"
[ -f jolt/libjxshim.a ] || sh jolt/build-shim.sh
machin encode $(find engine games app -name "*.src" | sort) > eng-read.mfl
machin build eng-read.mfl -o "${1:-eng-read}" --ldflags "-L$PWD/jolt -L$JB"
