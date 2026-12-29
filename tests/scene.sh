#!/bin/sh
# tests/scene.sh: tools/scene. Run it after touching tools/scene, engine/vk/still.h or the data line of engine/vk/gp.h.
# Needs the Vulkan and X11 headers, glslangValidator and a software driver (llvmpipe); no window is opened and no
# test PC is used. Pictures are tiny: a software driver traces slowly.
cd "$(dirname "$0")/.."
T=$(mktemp -d); W=""; trap '[ -n "$W" ] && kill "$W" 2>/dev/null; rm -rf "$T"' EXIT
fail(){ echo "scene: $1"; exit 1; }
unset SCENE_SSH SCENE_DIR SCENE_SHADERS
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
# outdoors
O=tools/scene/example/glen.scene
o=$("$S" check $O) || fail "outdoor check: $o"
echo "$o" | grep -q '"outdoor":true' || fail "outdoor check: $o"
"$S" compile $O -o "$T/o1.snap" >/dev/null && "$S" compile $O -o "$T/o2.snap" >/dev/null && cmp -s "$T/o1.snap" "$T/o2.snap" || fail "the same outdoor scene twice differs"
oline(){ printf 'land flat\n%s\n' "$1" > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 2: $2" || fail "line: $1 -> $o"; }
oline 'room 4 4 3' "'room' is for"
oline 'light point at 0 1 0' "'light' is for"
oline 'mountain size 10 10' 'mountain wants'
oline 'water color blue' "water wants 'level Y'"
oline 'scatter grass 10' 'no grass blades'
oline 'scatter rocks 10 size 3 1' 'scatter size'
oline 'land hills' "one 'land' line"
oline 'desk at 0 0 on sky' "'on sky'"
printf 'water level 1\n' > "$T/bad.scene"; o=$("$S" check "$T/bad.scene"); [ $? -eq 85 ] && echo "$o" | grep -q "line 1: 'water' needs a 'land' line" || fail "water without land: $o"
printf 'land flat rough 0\nwater level 3\ncamera eye 0 2 0 on ground\n' > "$T/w.scene"; "$S" check "$T/w.scene" | grep -q '"eye":\[0,5,0\]' || fail "a camera on the water"
printf 'land hills rise 40 seed 5\nbox at 4 9 on ground\nmesh pyramid.obj at 1 8 on ground\nmesh %s at 0 7 on ground\nscatter stones 20\ncamera eye 0 2 0 on ground\n' "$PWD/tools/scene/rocks/crag_1.glb" > "$T/h.scene"
err 85 view "$O"
"$S" view "$O" | grep -q unsupported_scene || fail "view of an outdoor scene"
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
o=$("$S" render "$T/all.scene" -o "$T/all.jpg" --size 128x72 --spp 1) || fail "render all parts: $o"
o=$("$S" render "$E" -o "$T/a.jpg" --size 160x90 --spp 2) || fail "render: $o"
echo "$o" | grep -q '"remote":false' || fail "render: $o"
[ "$(head -c 3 "$T/a.jpg" | od -An -tx1 | tr -d ' \n')" = ffd8ff ] || fail "not a JPEG"
"$S" render "$E" -o "$T/b.jpg" --size 160x90 --spp 2 >/dev/null && cmp -s "$T/a.jpg" "$T/b.jpg" || fail "the same still twice differs"
o=$("$S" render "$T/h.scene" -o "$T/h.jpg" --size 128x72 --spp 1) || fail "outdoor render: $o"
[ "$(head -c 3 "$T/h.jpg" | od -An -tx1 | tr -d ' \n')" = ffd8ff ] || fail "outdoor: not a JPEG"
"$S" render "$T/h.scene" -o "$T/h2.jpg" --size 128x72 --spp 1 >/dev/null && cmp -s "$T/h.jpg" "$T/h2.jpg" || fail "the same outdoor still twice differs"
# the window program, without a window: it takes a changed scene while running and gives its picture
export SCENE_DIR="$T"
( cd "$T/scene.view" && cp "$T/1.snap" shaders/scene.snap && exec ./sceneview . --size 160x90 --seconds 300 >"$T/view.log" 2>&1 ) & W=$!
n=0; while [ ! -s "$T/scene.view/draw/ready" ]; do n=$((n+1)); [ $n -gt 600 ] && { cat "$T/view.log"; fail "the window program did not start"; }; sleep 0.1; done
o=$("$S" view "$E" --shot "$T/v.png") || { cat "$T/view.log"; fail "view: $o"; }
echo "$o" | grep -q 'reload_ms' || fail "view did not reload: $o"
[ "$(head -c 4 "$T/v.png" | od -An -tx1 | tr -d ' \n')" = 89504e47 ] || fail "no picture from the window"
"$S" view --stop | grep -q '"stopped":true' || fail "stop"
wait $W || { cat "$T/view.log"; fail "the window program ended badly"; }; W=""
echo ok
