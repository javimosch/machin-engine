#!/bin/sh
# tests/draw.sh: the draw loop (docs/DRAW.md) on this machine, without a window. Needs what tests/raster.sh needs.
cd "$(dirname "$0")/.."
ROOT=$(pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "draw: $1"; exit 1; }
G=${GLSLANG:-$ROOT/../machin-vk/third_party/glslang/bin/glslangValidator}
[ -x "$G" ] || G=$(command -v glslangValidator) || fail "glslangValidator not found: set GLSLANG"
./build-raster.sh example "$T/raster" >"$T/build.log" 2>&1 || { tail -20 "$T/build.log"; fail "build raster"; }
./build-eng.sh "$T/eng" >"$T/build.log" 2>&1 || { tail -20 "$T/build.log"; fail "build eng"; }
D=$T/raster.d; cp "$T/raster" "$D/raster"
export HOME=$T/home ENG_DRAW_DIR=$D; unset ENG_DRAW_SSH; mkdir -p "$HOME"
E=$T/eng
ok(){ o=$($E draw "$@") || fail "$*: $o"; }
no(){ want=$1; shift; o=$($E draw "$@"); rc=$?; [ $rc -eq $want ] || fail "expected $want, got $rc: $* -> $o"; }
shot(){ ok shot -o "$T/$1.png"; }
same(){ cmp -s "$T/$1.png" "$T/$2.png"; }

no 82 start
ok start --run "./raster draw . --seconds 300 --idle 120"
no 95 start --run "./raster draw ."
shot a
ok set sun 0.9 0.2 -0.3; shot b; same a b && fail "set changes nothing"
ok unset; shot c; same a c || fail "unset does not restore"
no 90 set nosuch 1
no 90 set sun 1
no 85 set sun x
no 90 shot --at 1                       # there is no path yet
ok view 9000 0; shot v; same a v && fail "view does not turn the camera"
ok view 0 -457
printf 'key 0 0 9 -30 0 0 0.44 -4.57\nkey 4 12 6 -14 -40 0 0.44 -8\n' > "$T/fly.txt"
ok reload "$T/fly.txt"; ok shot --at 0 -o "$T/p0.png"; ok shot --at 4 -o "$T/p4.png"; same p0 p4 && fail "the path does not move the camera"
shot p; same p p0 || fail "a new path is not shown from its start"
echo 'key 0 1 2' > "$T/fly.txt"
no 90 reload "$T/fly.txt"; echo "$o" | grep -q bad_path || fail "bad path: $o"
ok shot --at 4 -o "$T/q4.png"; same p4 q4 || fail "a bad path replaced the good one"
rm "$D/fly.txt"; : > "$T/fly.txt"; ok reload "$T/fly.txt"; ok view 0 -457
shot a
sed 's/textureLod(sky, uv, 0.0).rgb/textureLod(sky, uv, 0.0).rgb * vec3(1.0, 0.3, 0.3)/' tools/raster/example/sky.frag > "$T/sky.frag"
"$G" -V --target-env vulkan1.0 "$T/sky.frag" -o "$T/sky.frag.spv" >/dev/null || fail "compile"
ok reload "$T/sky.frag.spv"; shot d; same a d && fail "a reloaded shader changes nothing"
echo junk > "$T/sky.frag.spv"
no 90 reload "$T/sky.frag.spv"; shot e; same d e || fail "a bad shader changed the picture"
no 92 reload "$T/nonexistent.spv"
sed -i 's/^program spark /program sparkle /' "$D/shaders/uniforms.txt"
no 90 reload; echo "$o" | grep -q restart_needed || fail "renamed program: $o"
shot f; same d f || fail "a refused reload changed the picture"
ok stop
no 92 ping --wait 1
# the refused files are still in the folder: put good ones back before the next start
cp tools/raster/example/uniforms.txt "$D/shaders/uniforms.txt"
"$G" -V --target-env vulkan1.0 tools/raster/example/sky.frag -o "$D/shaders/sky.frag.spv" >/dev/null || fail "compile"
# bloom: numbers by name, and a changed line, while running
cp "$D/raster" "$D/bloom/raster"; export ENG_DRAW_DIR=$D/bloom
ok start --run "./raster draw . --seconds 300 --idle 120"
shot g
ok set bloom 2 0.5 4; shot g2; same g g2 && fail "set bloom changes nothing"
ok unset bloom; shot g3; same g g3 || fail "unset bloom does not restore"
no 90 set bloom 1 2 3 4
ok stop
export ENG_DRAW_DIR=$D
# a request left in the folder is not run by the next program
ok start --run "./raster draw . --seconds 1 --idle 60"
grep -q '"ended"' "$D/draw/host.log" && fail "ran an old stop"
n=0; while ! grep -q '"ended":"time limit"' "$D/draw/host.log" && [ $n -lt 100 ]; do sleep 0.2; n=$((n+1)); done
grep -q '"ended":"time limit"' "$D/draw/host.log" || fail "the time limit does not end it"
echo ok
