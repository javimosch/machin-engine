#!/bin/sh
# the planet on the graphics card (engine/splatgl) against the CPU picture, without a window: nearly the same picture in seven views, also after
# walking on and moving the sun, when the card only gets the bricks that changed. Works on a software OpenGL (Mesa llvmpipe), about half a minute;
# without any OpenGL 4.5 it says so and passes. usage: tests/gpu.sh
cd "$(dirname "$0")/.."
./build-planet.sh gl > /dev/null 2>&1 || { echo "FAIL build"; exit 1; }
D=$(mktemp -d "${TMPDIR:-/tmp}/gpu.XXXXXX"); trap 'rm -rf "$D"' EXIT; trap 'exit 1' TERM INT
v() { # name, most allowed mean difference x100 (of 255 steps), most pixels in 1000 that differ by more than 24, view
  n=$1 m=$2 f=$3; shift 3
  timeout 60 ./planet-gl "$@" --threads 2 --frames 1 --scale 1 > "$D/o-$n" 2>&1; r=$?
  if [ $r = 3 ]; then echo "skip $n: $(tail -1 "$D/o-$n")"
  elif [ $r = 0 ] && awk -v m=$m -v f=$f '/mean_diff/ { c++; split($0, a, /[= ]/); for (i in a) { if (a[i] == "mean_diff_x100" && a[i+1] > m) b = 1; if (a[i] == "far_permille" && a[i+1] > f) b = 1 } } END { exit !(c > 0 && !b) }' "$D/o-$n"; then echo "ok   $n: $(grep -h mean "$D/o-$n" | tr '\n' ' ')"
  else echo "FAIL $n: $(tail -2 "$D/o-$n" | tr '\n' ' ')"; fi > "$D/r-$n"
}
v forest 150 10 --world jungle --seed 1 --place 1 --then 17.5 & v coast 150 10 --world dry --place 2 --alt 25 --pitch -6 --then 9 & v ice 150 10 --world ice --place 0 --alt 420 --pitch -9 & wait
v orbit 200 10 --world earth --place 0 --alt 9000000 --pitch -80 & v dusk 200 10 --world earth --place 6 --alt 15 --pitch -6 --hour 17.6 & v night 250 10 --world earth --place 0 --alt 420 --pitch -9 --hour 0 & wait
v planet 150 10 --alt 1500 --pitch -8
cat "$D"/r-*
echo "$(cat "$D"/r-* | grep -c '^ok') passed, $(cat "$D"/r-* | grep -c '^FAIL') failed"
! grep -q '^FAIL' "$D"/r-*
