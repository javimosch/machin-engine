#!/bin/bash
# examples/cpumesh: the packed figure and its pictures are the pinned ones, native and (with zig and Chrome) in the page, on one worker and on three.
# usage: tests/cpumesh.sh [--print]     --print shows the values instead of comparing
cd "$(dirname "$0")/.." || exit 92
PACK=b5fa84604dbc5243 FULL=2cf4db7f WIDE=344da78e THIN=f6a07940
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; X=examples/cpumesh; bad=0
is() { if [ "$PRINT" ]; then echo "$1 $3"; elif [ "$2" = "$3" ]; then echo "ok $1"; else echo "FAILED $1: want $2, got $3"; bad=1; fi; }
hash() { sed -n 's/.*"hash": *"\([0-9a-f]*\)".*/\1/p'; }
code() { local want=$1; shift; "$@" >/dev/null 2>&1; local got=$?; [ $got = "$want" ] || { echo "FAILED exit code $got, want $want: $*"; bad=1; }; }
PRINT=; [ "$1" != --print ] || PRINT=1
OUT=$T/cpumesh $X/build.sh >/dev/null || exit 1
C=$T/cpumesh
$C pack $X/walker.glb "$T/w.cpm" --side 256 >/dev/null && $C pack $X/walker.glb "$T/t.cpm" --side 128 --tris 800 >/dev/null || exit 1
is PACK $PACK "$(cat "$T/w.cpm" "$T/t.cpm" | sha256sum | cut -c1-16)"
full=$($C shot "$T/w.cpm" "$T/a.png" --people 4 | hash); is FULL $FULL "$full"
wide=$($C shot "$T/w.cpm" "$T/a.png" --width 1280 --height 720 --ms 4000 | hash); is WIDE $WIDE "$wide"
thin=$($C shot "$T/t.cpm" "$T/a.png" | hash); is THIN $THIN "$thin"
code 82 $C; code 82 $C pack x; code 80 $C shot a b --what; code 85 $C bench "$T/w.cpm" --width 1; code 85 $C pack $X/walker.glb "$T/x" --side 100; code 92 $C shot nowhere "$T/a.png"; code 82 $X/build.sh web only
if command -v "${ZIG:-zig}" >/dev/null && { [ "$CHROME" ] || command -v google-chrome chromium chromium-browser >/dev/null; }; then
  $X/build.sh web "$T/p.html" "$T/w.cpm" "$T/t.cpm" >/dev/null 2>&1 || exit 1
  got=$(python3 $X/measure.py "$T/p.html" --n 2 844x390:4:1:2000 844x390:4:3:2000 1280x720:2:3:2000:4000 844x390:2:1:800 | hash | tr '\n' ' ')
  [ "$got" = "$full $full $wide $thin " ] && echo "ok page = native" || { echo "FAILED page: $got, native: $full $full $wide $thin"; bad=1; }
else echo "skipped: the page (needs zig and Chrome)"; fi
[ $bad = 0 ] && echo ok; exit $bad
