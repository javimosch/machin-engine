#!/bin/sh
# compile the C shim against the Jolt sources (flags must match the Jolt build: cross-platform deterministic, no FMA contraction)
set -e
cd "$(dirname "$0")"
JS="${JOLT_SRC:-$PWD/../../jolt-src}"
g++ -std=c++17 -O2 -ffp-contract=off -fPIC -fno-rtti -fno-exceptions -msse2 -mfpmath=sse -pthread -DJPH_CROSS_PLATFORM_DETERMINISTIC -DJPH_OBJECT_STREAM -DNDEBUG -I"$JS" -c jx_shim.cpp -o jx_shim.o
ar rcs libjxshim.a jx_shim.o
