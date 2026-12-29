#!/bin/sh
# tests/scene.sh: tools/scene. Run it after touching tools/scene, engine/vk/still.h or the data line of engine/vk/gp.h.
# Needs the Vulkan and X11 headers, glslangValidator, a software driver (llvmpipe) and texgen (machin-texgen); no window
# is opened and no test PC is used. Pictures are tiny: a software driver traces slowly.
cd "$(dirname "$0")/.."
T=$(mktemp -d); W=""; trap '[ -n "$W" ] && kill "$W" 2>/dev/null; rm -rf "$T"' EXIT
fail(){ echo "scene: $1"; exit 1; }
unset SCENE_SSH SCENE_DIR SCENE_SHADERS SCENE_TEXGEN
export SCENE_TEX="$T/tex" TEXGEN_TELEMETRY=0
[ -f /usr/share/vulkan/icd.d/lvp_icd.x86_64.json ] && export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.x86_64.json
export HOME_REAL=$HOME
./build-scene.sh "$T/scene" >"$T/build.log" 2>&1 || { tail -20 "$T/build.log"; fail "build"; }
S=$T/scene; E=tools/scene/example/office.scene
err(){ want=$1; shift; o=$("$S" "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
"$S" help-json | grep -q '"render"' || fail "help-json"
"$S" guide | grep -q '"ok":true' || fail "guide"
"$S" parts | grep -q '"desk"' || fail "parts"
err 82
err 80 bogus
err 82 render "$E"
err 92 render "$T/none.scene" -o "$T/a.jpg"
err 80 render "$E" -o "$T/a.jpg" --nope
err 85 render "$E" -o "$T/a.jpg" --size 10x10
err 82 push
# a wrong line is named
line(){ printf 'room 4 4 2.6\n%s\n' "$1" > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 2: $2" || fail "line: $1 -> $o"; }
line 'dsk at 0 0' 'unknown thing'
line 'desk at 0 x' 'not a number'
line 'desk at 0 0 colour red' 'not a number'
line 'desk at 0 0 color blurple' 'not a colour'
line 'desk at 0 0 emit 3' 'desk does not take'
line 'window north size 9 1' 'the window does not fit'
line 'chair at 0 0 style round' 'chair has no style'
line 'mug on desk at 0 0' "'on desk': no desk"
"$S" check "$E" | grep -q '"ok":true' || fail "check"
# bloom: off unless asked for. The snapshot of a scene without it is the one from before there was bloom
printf 'room 4 4 2.6\nwindow north size 1 1\ntable at 0 0\nlamp at 1 1 style desk\n' > "$T/p.scene"
"$S" compile "$T/p.scene" -o "$T/p.snap" >/dev/null && [ "$(md5sum < "$T/p.snap" | cut -c1-32)" = 11296d1c2b0b820dc86f23de91e00529 ] || fail "a scene without bloom compiles to other bytes"
(cat "$T/p.scene"; echo 'bloom 0') > "$T/p0.scene"; "$S" compile "$T/p0.scene" -o "$T/p0.snap" >/dev/null && cmp -s "$T/p.snap" "$T/p0.snap" || fail "bloom 0 is not off"
(cat "$T/p.scene"; echo 'bloom') > "$T/pb.scene"; "$S" compile "$T/pb.scene" -o "$T/pb.snap" >/dev/null && ! cmp -s "$T/p.snap" "$T/pb.snap" || fail "bloom is not in the snapshot"
line 'bloom 9' "bloom's strength"
line 'bloom threshold x' 'not a number'
line 'bloom radius 99' "'radius' is from"
line 'bloom color red' "bloom does not take 'color'"
printf 'room 4 4 2.6\nbloom\nbloom\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); echo "$o" | grep -q "line 3: one 'bloom' line" || fail "two bloom lines: $o"
# shapes: kept once, copies are one small record each; errors name their line
printf 'room 6 6 3\ndefine stool\n  cylinder at 0 0 size 0.34 0.04 color red\n  box at 0 0 size 0.05 0.45 0.05\nend\nplace stool at 0 0\nmug on stool at 0 0\nplace stool at 1 1 turn 30 scale 1.5\n' > "$T/d.scene"
o=$("$S" check "$T/d.scene") || fail "shapes: $o"
echo "$o" | grep -q '"copies":2,"shapes":1' || fail "shapes: $o"
sline(){ printf 'room 4 4 2.6\n%b\n' "$1" > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line $2: $3" || fail "shape line: $1 -> $o"; }
sline 'place oak at 0 0' 2 "no shape 'oak'"
sline 'end' 2 "'end' without 'define'"
sline 'define a\nbox at 0 0' 2 "'define a' has no 'end'"
sline 'define a\nend' 3 "'define a' has nothing in it"
sline 'define box\nend' 2 "'box' cannot name a shape"
sline 'define a\nbox at 0 0\nend\ndefine a' 5 "'a' is defined twice"
sline 'define a\nsun 0 30 3' 3 "'sun' cannot stand inside 'define'"
sline 'define a\nbox at 0 0 on ground' 3 "'on ground' is for"
sline 'define a\nbox at 0 0\nend\nplace a at 0 0 scale 0' 5 "'scale' is from"
{ echo 'land flat'; echo 'define heap'; echo 'box at 0 0'; echo end; i=0; while [ $i -lt 26 ]; do echo 'scatter heap 4000 near 0 60 50'; i=$((i+1)); done; } > "$T/many.scene"
o=$("$S" check "$T/many.scene"); [ $? -eq 85 ] && echo "$o" | grep -q 'line 30: too many copies' || fail "the limit of copies: $o"
# the same tree twice is kept once; many trees stay far under the limit of pieces
printf 'land flat\nscatter pines 300 near 0 60 80 seed 2\ncamera eye 0 3 0 on ground\n' > "$T/f.scene"
o=$("$S" check "$T/f.scene") || fail "a wood: $o"
[ "$(echo "$o" | sed 's/.*"prims":\([0-9]*\).*/\1/')" -lt 100000 ] || fail "a wood of 300 pines is not shared: $o"
# outdoors
O=tools/scene/example/glen.scene
o=$("$S" check $O) || fail "outdoor check: $o"
echo "$o" | grep -q '"outdoor":true' || fail "outdoor check: $o"
"$S" compile $O -o "$T/o1.snap" >/dev/null && "$S" compile $O -o "$T/o2.snap" >/dev/null && cmp -s "$T/o1.snap" "$T/o2.snap" || fail "the same outdoor scene twice differs"
oline(){ printf 'land flat\n%s\n' "$1" > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 2: $2" || fail "line: $1 -> $o"; }
# a ready tree has its three levels of detail as three shapes, and the snapshot holds the land's numbers for the window
printf 'land hills\nridge from -50 200 to 50 200 height 20 width 30\nscatter pines 40 near 0 60 40\ncamera eye 0 2 0 on ground\n' > "$T/lv.scene"
o=$("$S" compile "$T/lv.scene" -o "$T/lv.snap") || fail "a wood: $o"
python3 -I - "$T/lv.snap" <<'PY' || fail "the land's numbers in the snapshot"
import struct, sys
b = open(sys.argv[1], 'rb').read()
u = lambda w: struct.unpack_from('<I', b, w * 4)[0]
at = u(58) + 32
assert u(at) >= 1 and u(at + 1) == 0 and u(at + 2) == 1      # ridges, mountains, hills
prims, n = u(6), u(1)
three = sum(1 for p in range(prims, prims + n * 16, 16) if u(p) & 255 == 4 and len({u(p + 1) & 65535, u(p + 1) >> 16, u(p + 2)}) == 3 and u(p + 3) != 0)
assert three == 40, three
PY
oline 'room 4 4 3' "'room' is for"
oline 'light point at 0 1 0' "'light' is for"
oline 'mountain size 10 10' 'mountain wants'
oline 'water color blue' "water wants 'level Y'"
oline 'scatter grass 10' 'no grass blades'
oline 'scatter oaks 10' 'scatter is'
oline 'tree at 0 0 style oak' "tree has no style"
oline 'tower at 0 0 ruin 2' "'ruin' is from"
oline 'blades height 9' "'height' is from"
oline 'shade depth 2' "'depth' is from"
oline 'scatter rocks 10 size 3 1' 'scatter size'
oline 'land hills' "one 'land' line"
oline 'desk at 0 0 on sky' "'on sky'"
printf 'water level 1\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 1: 'water' needs a 'land' line" || fail "water without land: $o"
printf 'land flat rough 0\nwater level 3\ncamera eye 0 2 0 on ground\n' > "$T/w.scene"; "$S" check "$T/w.scene" | grep -q '"eye":\[0,5,0\]' || fail "a camera on the water"
printf 'land hills rise 40 seed 5\nbox at 4 9 on ground\nmesh pyramid.obj at 1 8 on ground\nmesh %s at 0 7 on ground\nscatter stones 20\ncamera eye 0 2 0 on ground\n' "$PWD/tools/scene/rocks/crag_1.glb" > "$T/h.scene"
# blades, a tower, trees and scattered woods
printf 'land hills rise 20 seed 3\nshade depth 0.8 fill 0.5 clouds 0.9\nblades height 0.3 range 20\ntower at -5 30 on ground seed 2\ntree at 3 14 on ground style birch\nscatter pines 20 near 0 60 30\nscatter bushes 8 near 0 14 8\ncamera eye 0 3 0 on ground\n' > "$T/v.scene"
o=$("$S" check "$T/v.scene") || fail "woods and tower: $o"
# the snapshot is a pure function of the file
"$S" compile "$E" -o "$T/1.snap" >/dev/null && "$S" compile "$E" -o "$T/2.snap" >/dev/null && cmp -s "$T/1.snap" "$T/2.snap" || fail "the same scene twice differs"
# every part builds, and a mesh from a file
{ echo "room 8 8 3"; for k in $("$S" parts | grep -o '"name":"[a-z]*"' | cut -d'"' -f4); do echo "$k at 0 0"; done
  echo "lamp at 1 1 style desk"; echo "lamp at 1 1 style ceiling"; echo "lamp at 1 1 style pendant"; echo "chair at 1 1 style wood"; echo "table at 2 2 style round"
  echo "light point at 0 2 0"; echo "mesh pyramid.obj at 1 0 1 scale 0.5 turn 30 color red"; } > "$T/all.scene"
printf 'v -1 0 -1\nv 1 0 -1\nv 1 0 1\nv -1 0 1\nv 0 1 0\nf 1 2 5\nf 2 3 5\nf 3/1 4/1 5/1\nf -2 -5 -1\nf 1 4 3 2\n' > "$T/pyramid.obj"
o=$("$S" check "$T/all.scene") || fail "all parts: $o"
o=$("$S" check "$T/h.scene") || fail "things on the ground: $o"
# stills: a JPEG, and the same one twice
o=$("$S" render "$T/d.scene" -o "$T/d.jpg" --size 128x72 --spp 1) || fail "render shapes: $o"
o=$("$S" render "$T/all.scene" -o "$T/all.jpg" --size 128x72 --spp 1) || fail "render all parts: $o"
o=$("$S" render "$E" -o "$T/a.jpg" --size 160x90 --spp 2) || fail "render: $o"
echo "$o" | grep -q '"remote":false' || fail "render: $o"
[ "$(head -c 3 "$T/a.jpg" | od -An -tx1 | tr -d ' \n')" = ffd8ff ] || fail "not a JPEG"
"$S" render "$E" -o "$T/b.jpg" --size 160x90 --spp 2 >/dev/null && cmp -s "$T/a.jpg" "$T/b.jpg" || fail "the same still twice differs"
o=$("$S" render "$T/h.scene" -o "$T/h.jpg" --size 128x72 --spp 1) || fail "outdoor render: $o"
[ "$(head -c 3 "$T/h.jpg" | od -An -tx1 | tr -d ' \n')" = ffd8ff ] || fail "outdoor: not a JPEG"
"$S" render "$T/h.scene" -o "$T/h2.jpg" --size 128x72 --spp 1 >/dev/null && cmp -s "$T/h.jpg" "$T/h2.jpg" || fail "the same outdoor still twice differs"
# bloom in a still: without the line nothing of it runs; with it the picture differs
o=$("$S" render "$T/p.scene" -o "$T/p.jpg" --size 160x90 --spp 2) || fail "render: $o"
echo "$o" | grep -q bloom_ms && fail "bloom ran unasked: $o"
(cat "$T/p.scene"; echo 'bloom 1 threshold 0.5') > "$T/pb.scene"
o=$("$S" render "$T/pb.scene" -o "$T/pb.jpg" --size 160x90 --spp 2) || fail "render with bloom: $o"
echo "$o" | grep -q bloom_ms && ! cmp -s "$T/p.jpg" "$T/pb.jpg" || fail "no bloom in the still: $o"
(cat "$T/h.scene"; echo 'bloom 1 threshold 0.5') > "$T/hb.scene"
o=$("$S" render "$T/hb.scene" -o "$T/hb.jpg" --size 128x72 --spp 1) || fail "outdoor render with bloom: $o"
cmp -s "$T/h.jpg" "$T/hb.jpg" && fail "no bloom outdoors"
# materials: errors name their line, a snapshot names its textures, and the textured stills are drawn
command -v texgen >/dev/null || fail "texgen is not installed (machin-texgen)"
mline(){ printf 'room 4 4 2.6\n%s\n' "$1" > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 2: $2" || fail "line: $1 -> $o"; }
mline 'material m none.mat' 'cannot read none.mat'
mline 'material rock rock.mat' "'rock' cannot name a material"
mline 'material m planks.mat set nothing=1' "material m: the material has no 'param nothing'"
mline 'material m planks.mat size 100' 'material size'
mline 'floor oaken' 'not a colour'
printf 'material m brick.mat size 64\nfloor m planks\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); echo "$o" | grep -q 'line 2: a material has its own pattern' || fail "pattern with a material: $o"
printf 'material m brick.mat size 64\nbox at 0 0 color m emit 2\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); echo "$o" | grep -q 'line 2: a material cannot glow' || fail "a glowing material: $o"
printf 'n = noise 4 2 0.5\nalbedo\n' > "$T/broken.mat"; printf 'material m broken.mat\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); echo "$o" | grep -q 'line 1: material m: texgen:' || fail "a broken .mat: $o"
printf 'room 4 4 2.6\nfloor wood\nmaterial wood planks.mat size 64\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); echo "$o" | grep -q 'cannot name a material' || fail "a pattern word as a name: $o"
printf 'room 4 4 2.6\ntable at 0 0 top w color b\nwall b north\nfloor w\nbox at 1 0 turn 30 color b\nmaterial w planks.mat size 64\nmaterial b brick.mat size 64 tile 0.9 set soot=0.6\n' > "$T/m.scene"
export SCENE_TEX="$T/tex2"
o=$("$S" render "$T/m.scene" -o "$T/m.jpg" --size 128x72 --spp 1) || fail "textured render: $o"
echo "$o" | grep -q '"materials":2' || fail "textured render: $o"
"$S" render "$T/m.scene" -o "$T/m2.jpg" --size 128x72 --spp 1 >/dev/null && cmp -s "$T/m.jpg" "$T/m2.jpg" || fail "the same textured still twice differs"
[ "$(ls "$T/tex2" | grep -c '\.tex$')" = 2 ] || fail "two materials, two cached textures: $(ls "$T/tex2")"
printf 'material t turf.mat size 64\nmaterial r rock.mat size 64\nland valley seed 3\ngrass t\nrock r\nscatter rocks 20\ncamera eye 0 2 0 on ground\n' > "$T/mo.scene"
o=$("$S" render "$T/mo.scene" -o "$T/mo.jpg" --size 128x72 --spp 1) || fail "textured outdoor render: $o"
# the window program, without a window: it takes a changed scene while running and gives its picture
export SCENE_DIR="$T"
( cd "$T/scene.view" && cp "$T/1.snap" shaders/scene.snap && exec ./sceneview . --size 160x90 --seconds 300 >"$T/view.log" 2>&1 ) & W=$!
n=0; while [ ! -s "$T/scene.view/draw/ready" ]; do n=$((n+1)); [ $n -gt 600 ] && { cat "$T/view.log"; fail "the window program did not start"; }; sleep 0.1; done
o=$("$S" view "$E" --shot "$T/v.png") || { cat "$T/view.log"; fail "view: $o"; }
echo "$o" | grep -q 'reload_ms' || fail "view did not reload: $o"
o=$("$S" view "$T/h.scene" --shot "$T/vo.png") || { cat "$T/view.log"; fail "view of an outdoor scene: $o"; }
o=$("$S" view "$T/m.scene" --shot "$T/vm.png") || { cat "$T/view.log"; fail "view with materials: $o"; }
[ "$(head -c 4 "$T/v.png" | od -An -tx1 | tr -d ' \n')" = 89504e47 ] || fail "no picture from the window"
"$S" view --stop | grep -q '"stopped":true' || fail "stop"
wait $W || { cat "$T/view.log"; fail "the window program ended badly"; }; W=""
# a window with bloom (again without a screen: 'view' would open one to start it itself)
( cd "$T/scene.view" && echo 'bloom 1 0.5 3 film' >> shaders/uniforms.txt && cp shaders/bloom_plain.frag.spv shaders/trace.frag.spv && cp "$T/pb.snap" shaders/scene.snap && rm -f draw/ready && exec ./sceneview . --size 160x90 --seconds 300 >"$T/view.log" 2>&1 ) & W=$!
n=0; while [ ! -s "$T/scene.view/draw/ready" ]; do n=$((n+1)); [ $n -gt 600 ] && { cat "$T/view.log"; fail "the window program with bloom did not start"; }; sleep 0.1; done
o=$("$S" view "$T/pb.scene" --shot "$T/vb.png") || { cat "$T/view.log"; fail "view with bloom: $o"; }
echo "$o" | grep -q 'reload_ms' || fail "view with bloom did not reload: $o"
grep -q '^bloom 1' "$T/scene.view/shaders/uniforms.txt" || fail "no bloom line for the window"
"$S" view --stop | grep -q '"stopped":true' || fail "stop"
wait $W || { cat "$T/view.log"; fail "the window program ended badly"; }; W=""
echo ok
