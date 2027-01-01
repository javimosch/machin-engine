#!/bin/sh
# tests/raster.sh: the Vulkan raster layer. Run it after touching engine/vk/gp.h, their shaders or tools/raster.
# Needs the Vulkan and X11 headers, glslangValidator and a device (a software driver such as llvmpipe will do; no window is opened).
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "raster: $1"; exit 1; }
./build-raster.sh example "$T/raster" >"$T/build.log" 2>&1 || { tail -20 "$T/build.log"; fail "build"; }
R=$T/raster; D=$T/raster.d
err(){ want=$1; shift; o=$("$R" "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
"$R" help-json | grep -q '"shot"' || fail "help-json"
"$R" guide | grep -q '"ok":true' || fail "guide"
err 82
err 80 bogus
err 82 shot "$D"
err 92 shot /nonexistent "$T/a.png"
err 80 shot "$D" "$T/a.png" --nope
err 85 shot "$D" "$T/a.png" --size 64
o=$("$R" shot "$D" "$T/a.png" --size 480x270) || fail "shot: $o"
echo "$o" | grep -q '"ok":true' || fail "shot: $o"
"$R" shot "$D" "$T/b.png" --size 480x270 >/dev/null && cmp -s "$T/a.png" "$T/b.png" || fail "the same still twice differs"
"$R" shot "$D" "$T/s.png" --size 480x270 --second >/dev/null || fail "second sky and shadows"
# bloom: its own folder; the plain one has no such line and draws as before
grep -q '^bloom' "$D/shaders/uniforms.txt" && fail "bloom is on by default"
"$R" shot "$D" "$T/g.png" --size 480x270 --bloom >/dev/null || fail "bloom"
cmp -s "$T/a.png" "$T/g.png" && fail "bloom changes nothing"
"$R" shot "$D" "$T/g2.png" --size 480x270 --bloom >/dev/null && cmp -s "$T/g.png" "$T/g2.png" || fail "the same bloomed still twice differs"
"$R" shot "$D" "$T/g2.png" --size 480x270 --bloom --second >/dev/null || fail "bloom with a second sky"
"$R" shot "$D" "$T/a2.png" --size 480x270 >/dev/null && cmp -s "$T/a.png" "$T/a2.png" || fail "the plain still changed after a bloomed one"
# bones outside the program's numbers: a shape of 128 as one piece looks exactly like its eight parts with sixteen each among the numbers
grep -q ' bones$' "$D/shaders/uniforms.txt" && fail "the plain example has bones"
err 85 shot "$D" "$T/w.png" --bones some
err 80 shot "$D" "$T/w.png" --bones whole --bloom
o=$("$R" shot "$D" "$T/w.png" --size 480x270 --bones whole) || fail "bones: $o"
"$R" shot "$D" "$T/e.png" --size 480x270 --bones parts >/dev/null || fail "bones in parts"
cmp -s "$T/w.png" "$T/e.png" || fail "128 bones in one piece and in parts differ"
cmp -s "$T/a.png" "$T/w.png" && fail "the shape with bones is not in the picture"
# and it stays the picture it was: known for the driver below, others round otherwise
case $o in
  *'"llvmpipe (LLVM 20.1.2, 256 bits)"'*) [ "$(sha256sum < "$T/w.png" | cut -c1-16)" = eb8c4a9a1e7a20ab ] || fail "the picture with 128 bones changed" ;;
  *) echo "raster: no known picture with 128 bones for this device, not compared: $o" >&2 ;;
esac
printf 'bloom 9\n' >> "$D/shaders/uniforms.txt"; o=$("$R" shot "$D" "$T/n.png" 2>/dev/null); [ $? -eq 105 ] || fail "a wrong bloom line is refused: $o"
sed -i '/^bloom 9$/d' "$D/shaders/uniforms.txt"
cp "$D/shaders/uniforms.txt" "$T/u"; sed -i 's/^program sky 64 1 0 full/program sky 64 1 0 ful/' "$D/shaders/uniforms.txt"
err 105 shot "$D" "$T/a.png"
cp "$T/u" "$D/shaders/uniforms.txt"
# nothing in uniforms.txt is passed over in silence, and there is one program for letters
refused(){ cp "$T/u" "$D/shaders/uniforms.txt"; printf '%s\n' "$@" >> "$D/shaders/uniforms.txt"; o=$("$R" shot "$D" "$T/a.png" --size 480x270 2>"$T/err"); [ $? -eq 105 ] && grep -q 'uniforms.txt' "$T/err" || fail "should be refused: $*"; }
refused 'program a_name_that_is_too_long 16 1 0 full'
refused 'program abcdefghijklmno12 16 1 0 full'
refused 'a_number_with_a_long_name 0 vec3 0'
refused 'gird 10 10'
refused 'program text2 16 1 0 text' 'px 0 vec2 0'
# many of a shape in one call: only for a mesh
refused 'program herd 16 1 0 full many'
# a number must lie inside its program's block, or setting it would write past it
refused 'program none 0 1 0 full'
refused 'program neg -16 1 0 full'
for row in 'eye 4000 vec4 0' 'eye -4 float 0' 'eye 2147483600 vec4 0' 'eye 4 vec4 0' 'eye 0 mat4 0' 'eye 0 mat3 0' 'eye 0 float 2' 'eye 0 vec2 -1' 'eye 0 vec4 268435457' 'eye 0 vec9 0' 'eye 0 v 0'; do
  refused 'program tiny 16 1 0 full' "$row"
done
# the last bytes of the block are still inside it
cp "$T/u" "$D/shaders/uniforms.txt"; size=$(awk '$1=="program"{n=$3} END{print n}' "$T/u"); echo "last $((size-4)) float 0" >> "$D/shaders/uniforms.txt"
"$R" shot "$D" "$T/a.png" --size 480x270 >/dev/null || fail "a number at the end of its block is allowed"
cp "$T/u" "$D/shaders/uniforms.txt"; printf '\n# a comment\n' >> "$D/shaders/uniforms.txt"
"$R" shot "$D" "$T/a.png" --size 480x270 >/dev/null || fail "blank lines and comments are allowed"
echo ok
