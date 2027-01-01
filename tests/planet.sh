#!/bin/sh
# planet checks (games/planet + engine/splat): builds ./planet (and a bounds-checked copy) and pins the frame hashes.
# usage: tests/planet.sh        (about 1 minute; opt-in, not part of tests/run.sh)
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"
TD=$(mktemp -d)      # its own: files of another user in /tmp would be used in silence
pass=0; fail=0
# results go to a log per group (groups run in parallel, at most four at a time), printed in order at the end
G=0; L="$TD/pl_log.$$"; mkdir -p "$L"; trap 'rm -rf "$TD"' EXIT
ok()  { echo "ok   $1" >> "$L/$G"; }
bad() { echo "FAIL $1" >> "$L/$G"; }
# a ./planet newer than every source is used as it is
{ { [ -x planet ] && [ -z "$(find engine/*.src engine/splat games/planet/*.src build-planet.sh -newer planet)" ]; } || ./build-planet.sh native >/dev/null 2>&1; } && ok "planet builds" || { echo "FAIL planet builds"; exit 1; }
h() { echo "$1" | grep -o 'hash=[0-9a-f]*' | head -1 | cut -d= -f2; }
g1() { G=1
R=$(./planet shot --s 0.5 -o $TD/pl_ray.png);                     [ "$(h "$R")" = "6d8e6dc12b00f19b" ] && ok "ray march frame s=0.5 pinned" || bad "ray march hash $(h "$R")"
S1=$(./planet splat-shot --s 1.0 --threads 1 -o $TD/pl_s1.png);  [ "$(h "$S1")" = "75e1a6e23b27dc0f" ] && ok "splat frame s=1.0 pinned (1 thread)" || bad "splat hash $(h "$S1")"
for t in 2 4 8; do
  St=$(./planet splat-shot --s 1.0 --threads $t -o $TD/pl_st.png); [ "$(h "$St")" = "75e1a6e23b27dc0f" ] && ok "splat frame identical on $t threads" || bad "threads $t gives $(h "$St")"
done
}
g2() { G=2
T=$(./planet splat-trace --threads 4 --frames 200 --out $TD/pl_trace.csv); echo "$T" | grep -q "frames=200" && [ "$(head -1 $TD/pl_trace.csv | cut -d, -f1-3)" = "frame,plan,trees" ] && [ "$(wc -l < $TD/pl_trace.csv)" -eq 201 ] && ok "trace: 200 rows with header" || bad "trace output"
T1=$(./planet splat-trace --threads 1 --frames 120 --out $TD/pl_t1.csv | grep -o 'hash=[0-9a-f]*'); T8=$(./planet splat-trace --threads 8 --frames 120 --out $TD/pl_t8.csv | grep -o 'hash=[0-9a-f]*')
[ -n "$T1" ] && [ "$T1" = "$T8" ] && ok "scripted flight: same end frame on 1 and 8 threads" || bad "flight hashes $T1 / $T8"
}
g3() { G=3
O0=$(./planet orbit-shot --s 0.0 --threads 4 -o $TD/pl_o0.png); [ "$(h "$O0")" = "3febb08831a161f6" ] && ok "whole planet from orbit pinned (cube-sphere splats)" || bad "orbit hash $(h "$O0")"
O1=$(./planet orbit-shot --s 0.6 --threads 1 -o $TD/pl_o1.png); O8=$(./planet orbit-shot --s 0.6 --threads 8 -o $TD/pl_o8.png)
[ "$(h "$O1")" = "1ac26153677a9ffd" ] && [ "$(h "$O8")" = "1ac26153677a9ffd" ] && ok "planet mode: same frame on 1 and 8 threads (s=0.6)" || bad "planet threads $(h "$O1") / $(h "$O8")"
OG=$(./planet orbit-shot --s 1.0 --threads 4 -o $TD/pl_og.png); [ "$(h "$OG")" = "318a9aabce6dd7a2" ] && ok "planet mode at the ground pinned" || bad "ground hash $(h "$OG")"
V1=$(./planet orbit-view --alt 60 --pitch -8 --yaw 30 --threads 1 -o $TD/pl_v1.png); V8=$(./planet orbit-view --alt 60 --pitch -8 --yaw 30 --threads 8 -o $TD/pl_v8.png)
[ "$(h "$V1")" = "04829ae61c068a40" ] && [ "$(h "$V8")" = "04829ae61c068a40" ] && ok "forest view with tree impostors pinned, 1 and 8 threads" || bad "tree view $(h "$V1") / $(h "$V8")"
}
g4() { G=4
NF=$(./planet pop-test --fade 0 --from 120 --to 100 --frames 4 --threads 2 --csv $TD/pl_nf0.csv 2>/dev/null; ./planet pop-test --fade 1 --from 120 --to 100 --frames 4 --threads 2 --csv $TD/pl_nf1.csv 2>/dev/null; echo done)
[ -s $TD/pl_nf0.csv ] && [ -s $TD/pl_nf1.csv ] && ok "pop-test runs with the cross-fade off and on" || bad "pop-test"
}
# real terrain (only when data/bauges has been baked by games/planet/tools/bauges.sh)
g5() { G=5
if [ -f data/bauges/meta.txt ]; then
  RP=$(./planet real-probe --real data/bauges 2>&1 | grep "dem there"); echo "$RP" | grep -q "dem there 1207.3 m" && ok "real data: DEM at the patch centre is 1207.3 m (the baked grid)" || bad "real probe: $RP"
  R1=$(./planet orbit-view --real data/bauges --alt 900 --pitch -14 --yaw 200 --threads 1 -o $TD/pl_r1.png | grep -o 'hash=[0-9a-f]*' | tail -1); R8=$(./planet orbit-view --real data/bauges --alt 900 --pitch -14 --yaw 200 --threads 8 -o $TD/pl_r8.png | grep -o 'hash=[0-9a-f]*' | tail -1)
  [ -n "$R1" ] && [ "$R1" = "$R8" ] && ok "real terrain: same frame on 1 and 8 threads ($R1)" || bad "real frames $R1 / $R8"
else
  echo "skip real-terrain checks (no data/bauges: run games/planet/tools/bauges.sh)" >> "$L/$G"
fi
}
# the rest of the Earth (only when data/earth has been baked by games/planet/tools/earth.sh)
g6() { G=6
if [ -f data/earth/meta.txt ]; then
  EP=$(./planet earth-probe --earth data/earth 2>&1)
  echo "$EP" | grep -q "Mariana Trench: height -10205 m" && echo "$EP" | grep -q "Dead Sea: height -442 m" && echo "$EP" | grep -q "Greenland ice: height 1800 m" && ok "earth data: known places (Mariana -10205 m, Dead Sea -442 m, Greenland ice sheet 1800 m)" || bad "earth probe: $EP"
  E1=$(./planet orbit-view --earth data/earth --lat 0.611 --lon -0.2618 --alt 12000000 --pitch -90 --yaw 0 --threads 1 -o $TD/pl_e1.png | grep -o 'hash=[0-9a-f]*' | tail -1); E8=$(./planet orbit-view --earth data/earth --lat 0.611 --lon -0.2618 --alt 12000000 --pitch -90 --yaw 0 --threads 8 -o $TD/pl_e8.png | grep -o 'hash=[0-9a-f]*' | tail -1)
  [ -n "$E1" ] && [ "$E1" = "$E8" ] && ok "earth view from orbit: same frame on 1 and 8 threads ($E1)" || bad "earth frames $E1 / $E8"
else
  echo "skip earth checks (no data/earth: run games/planet/tools/earth.sh)" >> "$L/$G"
fi
}
# memory: a frame must not allocate for good (an append on a package variable copies the slice into the never-freed main arena: 10 MB a frame, 11 GB in a few minutes)
g7() { G=7
LK=$(MFL_ARENA_WARN_MB=0 ./planet leak-test --frames 401 --threads 2 --alt 100 --move 40 2>&1 | grep "^frame")
R0=$(echo "$LK" | grep "frame 0 " | grep -o '[0-9]* kB' | cut -d' ' -f1); R4=$(echo "$LK" | grep "frame 400 " | grep -o '[0-9]* kB' | cut -d' ' -f1)
[ -n "$R0" ] && [ -n "$R4" ] && [ $((R4 - R0)) -lt 51200 ] && ok "no memory growth over 400 moving frames ($((R0/1024)) MB -> $((R4/1024)) MB)" || bad "memory grows: frame 0 ${R0:-?} kB, frame 400 ${R4:-?} kB"
}
# bounds-checked build: the Windows --safe build found an overflow and an out-of-range read that release builds hid
g8() { G=8
machin encode engine/06_util.src engine/10_png.src engine/20_soft.src engine/104_font.src engine/splat/00_base.src engine/splat/10_pool.src engine/splat/20_draw.src engine/splat/30_trace.src games/planet/planet.src games/planet/chart.src games/planet/cube.src games/planet/trees.src games/planet/sun.src games/planet/worlds_hooks.src games/planet/worlds.src games/planet/rivers.src games/planet/walk.src games/planet/real.src games/planet/earth.src games/planet/seats.src games/planet/serve.src games/planet/patch.src games/planet/cli.src > $TD/pl_safe.mfl 2>/dev/null && machin build $TD/pl_safe.mfl --safe -o $TD/pl_safe >/dev/null 2>&1
[ -x $TD/pl_safe ] || { bad "bounds-checked build"; return; }
SS=$($TD/pl_safe splat-shot --s 0.6 --threads 4 -o $TD/pl_ss.png 2>&1; $TD/pl_safe orbit-shot --s 0.6 --threads 4 -o $TD/pl_ss2.png 2>&1; $TD/pl_safe orbit-view --alt 60 --pitch -8 --yaw 30 --threads 4 -o $TD/pl_ss3.png 2>&1); echo "$SS" | grep -q "panic" && bad "bounds-checked run panicked: $SS" || ok "bounds-checked (--safe) chart and planet runs, 4 threads, no panic"
}
g9() { G=9
./build.sh >/dev/null 2>&1 && ok "eng-read still builds without the opt-in modules" || bad "eng-read build"
}
# the two long compiles (g8, g9) run beside the frame checks, one after the other: each needs gigabytes of memory
(g8; g9) &
g1 & a=$!; g2 & b=$!; g3 & c=$!; wait $a $b $c
g4 & g5 & g6 & g7 & wait
cat "$L"/*
pass=$(cat "$L"/* | grep -c '^ok'); fail=$(cat "$L"/* | grep -c '^FAIL')
echo "$pass passed, $fail failed"; [ $fail -eq 0 ]
