#!/bin/sh
# tests/ground-net.sh: the trainer behind patch-walk --net (docs/NET-GROUND.md). Needs only machin; about 40 s, 400 MB. usage: tests/ground-net.sh [--print]
# The picture with the net is checked by tests/patch.sh. --print shows the current hashes
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "ground-net: $1"; exit 1; }
SHORT=33abb851307d39c3 WEIGHTS=4ecaf3ba339810a5 ORDINARY=c63a5b90ac6edbff
N=games/patch/net; G=$T/gn
{ machin encode engine/05_cli.src engine/06_util.src $N/tiles.src $N/train.src $N/score.src $N/main.src > "$T/n.mfl" && machin build "$T/n.mfl" -o "$G"; } > "$T/log" 2>&1 || { cat "$T/log"; fail "build"; }
# the numbers in the repo are the ones the docs speak of, and better than none by a good way
h=$(cat $N/ground.net $N/ground.lat | sha256sum | cut -c1-16); [ "$1" = --print ] && echo "WEIGHTS=$h"
[ "$1" = --print ] || [ "$h" = $WEIGHTS ] || fail "the net changed: $h, pinned $WEIGHTS"
# a short lesson gives the same bytes every time
mkdir "$T/a" "$T/b"
for d in a b; do "$G" train "$T/$d" --side 128 --steps 40 --batch 2048 > "$T/$d.log" 2>/dev/null || fail "train: $(cat "$T/$d.log")"; done
cmp -s "$T/a/ground.net" "$T/b/ground.net" && cmp -s "$T/a/ground.lat" "$T/b/ground.lat" || fail "the same lesson twice gives two nets"
h=$(cat "$T/a/ground.net" "$T/a/ground.lat" | sha256sum | cut -c1-16); [ "$1" = --print ] && echo "SHORT=$h"
[ "$1" = --print ] || [ "$h" = $SHORT ] || fail "the lesson changed: $h, pinned $SHORT"
# the ordinary pictures of the same ground are not in the repo: made here, small
"$G" ordinary "$T/o.rgba" --size 256 > "$T/log" 2>&1 || fail "ordinary: $(cat "$T/log")"
h=$(sha256sum < "$T/o.rgba" | cut -c1-16); [ "$1" = --print ] && echo "ORDINARY=$h"
[ "$1" = --print ] || [ "$h" = $ORDINARY ] || fail "the ordinary pictures changed: $h, pinned $ORDINARY"
err(){ want=$1; shift; o=$("$G" "$@" 2>/dev/null); rc=$?; [ $rc -eq $want ] && echo "$o" | grep -q "\"code\":$want," || fail "expected $want, got $rc: $* -> $o"; }
err 82
err 80 bogus
err 82 train
err 85 train "$T/a" --side 200
err 80 train "$T/a" --nope
err 92 glsl "$T"
o=$("$G" score $N) || fail "score: $o"
echo "$o" | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d["net"]["screen"] < 0.8 * d["mean_only"]["screen"] else 1)' || fail "the net is hardly better than plain ground: $o"
echo "ground-net: ok $o"
