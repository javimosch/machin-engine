#!/bin/sh
# eng-read: machin engine seed (decor reader, alley, flight). needs machin >= 0.153 and, for the flight scene, JoltPhysics:
#   ../jolt-src (JoltPhysics v5.2.0 sources) and ../jolt-build/libJolt.a (see jolt/build-jolt.sh), plus jolt/libjxshim.a (jolt/build-shim.sh)
set -e
case "$1" in      # an option is not an output name
  -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;;
esac
cd "$(dirname "$0")"
JB="${JOLT_BUILD:-$PWD/../jolt-build}"
[ -f jolt/libjxshim.a ] || sh jolt/build-shim.sh
machin encode $(find engine games app -name "*.src" ! -path "engine/splat/*" ! -path "engine/winapp/*" ! -path "engine/stream/*" ! -path "engine/web/*" ! -path "games/planet/*" ! -path "games/patch/*" ! -path "games/solar/*" | sort) > eng-read.mfl
machin build eng-read.mfl -o "${1:-eng-read}" --ldflags "-L$PWD/jolt -L$JB"
