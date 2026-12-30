#!/bin/sh
# build JoltPhysics v5.2.0 as a static library, cross-platform deterministic, no SIMD beyond SSE2 (same results on any x86-64 box)
set -e
cd "$(dirname "$0")/../.."
[ -d jolt-src ] || git clone -q --depth 1 --branch v5.2.0 https://github.com/jrouwe/JoltPhysics jolt-src
mkdir -p jolt-build && cd jolt-build
cmake ../jolt-src/Build -DCMAKE_BUILD_TYPE=Distribution -DCROSS_PLATFORM_DETERMINISTIC=ON -DUSE_AVX2=OFF -DUSE_AVX=OFF -DUSE_SSE4_1=OFF -DUSE_SSE4_2=OFF -DUSE_LZCNT=OFF -DUSE_TZCNT=OFF -DUSE_F16C=OFF -DUSE_FMADD=OFF -DTARGET_UNIT_TESTS=OFF -DTARGET_HELLO_WORLD=OFF -DTARGET_PERFORMANCE_TEST=OFF -DTARGET_SAMPLES=OFF -DTARGET_VIEWER=OFF -DINTERPROCEDURAL_OPTIMIZATION=OFF -DOVERRIDE_CXX_FLAGS=OFF -DCMAKE_CXX_FLAGS="-O2 -ffp-contract=off -fPIC"
nice -n 10 make -j"${JOBS:-4}" Jolt
