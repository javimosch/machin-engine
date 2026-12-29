#!/bin/sh
# tests/journal.sh: the journal and runner (engine/07_journal.src) through their example. Needs machin only.
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "journal: $1"; exit 1; }
./build-journal.sh "$T/j" >"$T/build.log" 2>&1 || { tail -20 "$T/build.log"; fail "build"; }
J=$T/j
diverges(){ o=$("$J" verify "$1" 2>/dev/null); [ $? -eq 90 ] && echo "$o" | grep -q "$2" || fail "expected '$2' from $1: $o"; }
"$J" record "$T/a.rr" | grep -q '"checkpoints":6' || fail "record"
"$J" verify "$T/a.rr" | grep -q '"checkpoints":6' || fail "verify"
"$J" record "$T/b.rr" >/dev/null && cmp -s "$T/a.rr" "$T/b.rr" || fail "the same run twice differs"
sed 's/^inputs 1:20 /inputs 1:10 2:10 /' "$T/a.rr" > "$T/tamper.rr"; diverges "$T/tamper.rr" position
awk '/^check 50 /{$4="00000000"}1' "$T/a.rr" > "$T/hash.rr"; diverges "$T/hash.rr" 'state hash at tick 50'
sed 's/^inputs .*/inputs 1:20 2:10/' "$T/a.rr" > "$T/short.rr"; diverges "$T/short.rr" 'ends before'
grep -v '^check' "$T/a.rr" > "$T/bare.rr"; diverges "$T/bare.rr" 'no checkpoints'
sed 's/^check 0 .*/check 0/' "$T/a.rr" > "$T/cut.rr"; diverges "$T/cut.rr" malformed
o=$("$J" verify "$T/none.rr" 2>/dev/null); [ $? -eq 92 ] || fail "missing file: $o"
echo ok
