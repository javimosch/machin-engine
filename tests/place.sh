#!/bin/sh
# tests/place.sh: things put on a patch (games/patch/place.src, docs/PATCH.md): lines against ground and solids, an even dry spot, levelling and
# clearing, solids that come and go. No graphics. Needs machin and ./planet (built when it is missing or old: 6 GB). usage: tests/place.sh [--print]
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "place: $1"; exit 1; }
DRY=b70b04d7994f53ff ICE=c0d007b4eb91a387 EVEN=ab88bb10732de2d9
[ -x planet ] && [ -z "$(find engine/*.src engine/splat/*.src games/planet/*.src -newer planet)" ] || ./build-planet.sh > "$T/log" 2>&1 || { tail -20 "$T/log"; fail "build of planet"; }
{ machin encode engine/05_cli.src engine/06_util.src games/patch/land.src games/patch/place.src tests/place.src > "$T/p.mfl" && machin build "$T/p.mfl" -o "$T/p"; } > "$T/log" 2>&1 || { tail -20 "$T/log"; fail "build"; }
./planet patch --world dry --seed 2 --threads 3 -o "$T/dry" > "$T/dry.log" & a=$!
./planet patch --world ice --seed 3 --threads 3 -o "$T/ice" > "$T/ice.log" & b=$!
./planet patch --world dry --seed 2 --size 64 --texture 64 --even 12 --threads 1 -o "$T/even" > "$T/even.log" || fail "--even: $(cat "$T/even.log")"
wait $a && wait $b || fail "export: $(cat "$T"/*.log)"
for w in dry ice; do "$T/p" "$T/$w" > "$T/$w.out" 2> "$T/$w.err" || { cat "$T/$w.out" "$T/$w.err"; fail "$w"; }; cat "$T/$w.err"; done
"$T/p" "$T/even" even > "$T/even.out" || { cat "$T/even.out"; fail "the even spot"; }
sum(){ h=$(sha256sum < "$T/$1.out" | cut -c1-16); [ "$3" = --print ] && echo "$1 $h" && cat "$T/$1.out" && return; [ "$h" = "$2" ] || { cat "$T/$1.out"; fail "$1 changed: $h, pinned $2"; }; }
sum dry $DRY "$1"; sum ice $ICE "$1"; sum even $EVEN "$1"
echo "place: ok"
