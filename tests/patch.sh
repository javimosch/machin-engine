#!/bin/sh
# tests/patch.sh: a patch of the dry world and the program to walk on it (docs/PATCH.md). usage: tests/patch.sh [--print]
# Needs what build-patch.sh needs, a Vulkan device (a software driver such as llvmpipe will do; no window is opened) and ./planet
# (built when it is missing or old: 6 GB of memory). --print shows the current hashes
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "patch: $1"; exit 1; }
PATCH=ff6019058933ba58 PICTURE=9ecdb831c3689354
[ -x planet ] && [ -z "$(find engine/*.src engine/splat/*.src games/planet/*.src -newer planet)" ] || ./build-planet.sh > "$T/log" 2>&1 || { tail -20 "$T/log"; fail "build of planet"; }
./build-patch.sh "$T/pw" > "$T/log" 2>&1 || { tail -20 "$T/log"; fail "build"; }
W=$T/pw
./planet patch --world dry --seed 2 --threads 1 -o "$T/a" > "$T/a.log" & p=$!
./planet patch --world dry --seed 2 --threads 6 -o "$T/b" > "$T/b.log" || fail "export: $(cat "$T/b.log")"
wait $p || fail "export with one thread: $(cat "$T/a.log")"
diff -r "$T/a" "$T/b" > /dev/null || fail "1 and 6 threads write different files"
h=$(sed -n 's/^patch \([0-9a-f]\{16\}\).*/\1/p' "$T/b.log")
[ "$1" = --print ] && echo "PATCH=$h"
[ "$1" = --print ] || [ "$h" = $PATCH ] || fail "the patch changed: $h, pinned $PATCH"
o=$("$W" check "$T/a") || fail "check: $o"
echo "$o" | grep -q '"off_the_ground":0,"touched":[1-9][0-9]*,"inside":0,' || fail "something floats, or the walker went into something: $o"
err(){ want=$1; shift; o=$("$W" "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
err 82
err 80 bogus
err 82 shot "$T/a"
err 92 shot /nonexistent "$T/x.png"
err 80 shot "$T/a" "$T/x.png" --nope
err 85 shot "$T/a" "$T/x.png" --width 9
err 85 shot "$T/a" "$T/x.png" --x east
# four at once, one of them looking elsewhere
s(){ n=$1; shift; "$W" shot "$T/a" "$T/$n.png" --width 480 --height 270 "$@" > "$T/$n.log" 2>&1; }
s 1 & a=$!; s 2 & b=$!; s 3 --heading 200 --x 40 --z -60 & c=$!
s 4 || fail "shot: $(cat "$T/4.log")"
wait $a && wait $b && wait $c || fail "several at once: $(cat "$T"/[123].log)"
cmp -s "$T/1.png" "$T/2.png" && cmp -s "$T/1.png" "$T/4.png" || fail "the same picture differs"
cmp -s "$T/1.png" "$T/3.png" && fail "another place gives the same picture"
h=$(sha256sum < "$T/1.png" | cut -c1-16)
[ "$1" = --print ] && echo "PICTURE=$h"
case $(cat "$T/1.log") in
  *'"llvmpipe (LLVM 20.1.2, 256 bits)"'*) [ "$1" = --print ] || [ "$h" = $PICTURE ] || fail "the picture changed: $h, pinned $PICTURE" ;;
  *) echo "patch: no known picture for this device, not compared: $(cat "$T/1.log")" >&2 ;;
esac
echo "patch: ok"
