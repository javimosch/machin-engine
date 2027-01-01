#!/bin/sh
# tests/patch.sh: a patch of the dry world and the program to walk on it (docs/PATCH.md). usage: tests/patch.sh [--print]
# Needs what build-patch.sh needs, a Vulkan device (a software driver such as llvmpipe will do; no window is opened) and ./planet
# (built when it is missing or old: 6 GB of memory). --print shows the current hashes
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "patch: $1"; exit 1; }
PATCH=36d649af0a136683 PICTURE=cea77553244a0000 NET=c80b574fbeaa6b8e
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
s 5 --net --eye 0.8 --pitch -30 & d=$!
s 6 --eye 0.8 --pitch -30 & e=$!
s 4 || fail "shot: $(cat "$T/4.log")"
wait $a && wait $b && wait $c && wait $d && wait $e || fail "several at once: $(cat "$T"/[12356].log)"
cmp -s "$T/1.png" "$T/2.png" && cmp -s "$T/1.png" "$T/4.png" || fail "the same picture differs"
cmp -s "$T/1.png" "$T/3.png" && fail "another place gives the same picture"
cmp -s "$T/5.png" "$T/6.png" && fail "--net changes nothing"
# where the square ends its wood goes on in the colour of the scenery: at 8 m points of a wooded place more dark green than half
./planet patch --world earth --seed 2 --place 1 --size 128 -o "$T/w" > "$T/w.log" || fail "a wooded patch: $(cat "$T/w.log")"
python3 -I - "$T/w/mid.ground" <<'P' || fail "no wood in the scenery"
import sys
b = open(sys.argv[1], 'rb').read(); n = len(b) // 8; k = sum(b[i * 8 + 1] < 125 and b[i * 8 + 1] > b[i * 8] for i in range(n)); print('wooded points: %d of %d' % (k, n)); sys.exit(k * 2 < n)
P
# a world that is only a record: no build knows it. Mistakes in a record are told
W5=games/planet/winter.world
./planet patch --world $W5 --seed 1 --place 1 --size 128 --texture 64 -o "$T/v" > "$T/v.log" || fail "a world from a record: $(cat "$T/v.log")"
grep -q '"world":"winter".*' "$T/v/patch.json" && grep -q '"ground":"snow granite frostrubble ice"' "$T/v/patch.json" && grep -q conifer "$T/v/instances.json" || fail "the record's world is not itself"
"$W" shot "$T/v" "$T/12.png" --width 480 --height 270 > "$T/12.log" 2>&1 && ! grep -q "no pictures" "$T/12.log" || fail "the record's world is not drawn: $(cat "$T/12.log")"
for bad in 'rock 1 2' 'rock 1 2 x' 'nonsense 1' 'name dry'; do printf 'name odd\n%s\n' "$bad" > "$T/odd.world"
  ./planet patch --world "$T/odd.world" -o "$T/o" > "$T/o.log" 2>&1 && fail "a bad record is taken: $bad"; grep -q "^world record: " "$T/o.log" || fail "a bad record: $bad: $(cat "$T/o.log")"; done
# its living trees: in one call for each shape and grade or one by one, the same picture; and there are leaves
"$W" shot "$T/w" "$T/10.png" --width 480 --height 270 --eye 20 > "$T/10.log" 2>&1 && "$W" shot "$T/w" "$T/11.png" --width 480 --height 270 --eye 20 --one-by-one > "$T/11.log" 2>&1 || fail "a wood: $(cat "$T/10.log" "$T/11.log")"
cmp -s "$T/10.png" "$T/11.png" || fail "a wood in one call and one by one: two pictures"
# ten thousand boulders and trees: all of a shape in one call or one by one, the same picture, with far fewer calls
python3 -I - "$T/a" "$T/lots" <<'P' || fail "making a crowded patch"
import json, random, shutil, struct, sys
a, b = sys.argv[1:]; shutil.copytree(a, b); L = json.load(open(a + '/instances.json')); h = open(a + '/near.height', 'rb').read(); random.seed(1); big = [t for t in L if t['kind'] != 'stone']; n = len(big)
while n < 10000:
    t = dict(random.choice(big)); x, z = random.randint(-250, 250), random.randint(-250, 250); n += 1
    t.update(at=[x, struct.unpack_from('<i', h, ((z + 256) * 513 + x + 256) * 4)[0] / 1000, z], seed=random.randint(1, 10 ** 6), yaw=random.randint(0, 359)); L.append(t)
open(b + '/instances.json', 'w').write('[\n' + ',\n'.join(json.dumps(t, separators=(',', ':')) for t in L) + '\n]\n')
P
m(){ "$W" shot "$T/lots" "$T/$1.png" --width 480 --height 270 $2 > "$T/$1.log" 2>&1; }
m 8 & a=$!; m 9 --one-by-one || fail "one by one: $(cat "$T/9.log")"; wait $a || fail "many: $(cat "$T/8.log")"
cmp -s "$T/8.png" "$T/9.png" || fail "in one call and one by one: two pictures"
d(){ sed -n 's/.*"draws":\([0-9]*\).*/\1/p' "$T/$1.log"; }
[ "$(d 8)" -lt 200 ] && [ "$(d 9)" -gt 1000 ] || fail "calls: $(d 8) and $(d 9)"
# opened twelve times: the same picture, no more on the card, and the program settles
"$W" again "$T/a" "$T/7.png" --width 480 --height 270 > "$T/7.log" 2>&1 || fail "again: $(cat "$T/7.log")"
cmp -s "$T/1.png" "$T/7.png" || fail "the twelfth time the picture is another one"
tail -1 "$T/7.log" | python3 -c 'import json,sys; o=json.load(sys.stdin)["opened"]; sys.exit(0 if len({(r["card_bytes"],r["draws"]) for r in o})==1 and o[11]["program_kb"]-o[4]["program_kb"]<40000 else 1)' || fail "memory grows: $(cat "$T/7.log")"
h=$(sha256sum < "$T/1.png" | cut -c1-16)
[ "$1" = --print ] && echo "PICTURE=$h"
n=$(sha256sum < "$T/5.png" | cut -c1-16)
[ "$1" = --print ] && echo "NET=$n"
case $(cat "$T/1.log") in
  *'"llvmpipe (LLVM 20.1.2, 256 bits)"'*) [ "$1" = --print ] || [ "$h" = $PICTURE ] || fail "the picture changed: $h, pinned $PICTURE"
    [ "$1" = --print ] || [ "$n" = $NET ] || fail "the picture with the net changed: $n, pinned $NET" ;;
  *) echo "patch: no known picture for this device, not compared: $(cat "$T/1.log")" >&2 ;;
esac
echo "patch: ok"
