#!/bin/sh
# starter: builds the game and a checked copy, plays it with the pilot, replays, draws, plays over the server and in a web page. About 20 s.
# Needs machin and a C compiler; checks that also need curl, zig or a browser are skipped without them.
cd "$(dirname "$0")"
T=$(mktemp -d); SP=""; trap '[ -n "$SP" ] && kill $SP 2>/dev/null; rm -rf "$T"' EXIT
pass=0; fail=0
ok(){ pass=$((pass+1)); echo "ok   $1"; }
bad(){ fail=$((fail+1)); echo "FAIL $1"; }
want(){ if echo "$2" | grep -q "$3"; then ok "$1"; else bad "$1: wanted $3, got: $(echo "$2" | tail -n 3 | cut -c1-300)"; fi; }          # name, output, pattern
code(){ n="$1"; c=$2; shift 2; "$@" >"$T/out" 2>&1; r=$?; [ $r -eq "$c" ] && ok "$n" || bad "$n: exit $r, wanted $c: $(head -c 300 "$T/out")"; }

frames(){ LC_ALL=C grep -ao 'F [0-9]* [0-9]* ms, step' "$1" | wc -l; }

OUT="$T/safe" ./build.sh --safe >"$T/b" 2>&1 || { cat "$T/b"; echo "FAIL build"; exit 1; }
OUT="$T/starter" ./build.sh >"$T/b" 2>&1 || { cat "$T/b"; echo "FAIL build"; exit 1; }
S="$T/starter"
# the whole game, by the pilot. The hash pins the rules: change it when you change them on purpose
P=$(cat pinned.txt)
want "the pilot wins the game" "$($S record -o "$T/a.rr")" '"over":1,"coins_left":0'
H=$($S verify "$T/a.rr" | sed -n 's/.*"hash":"\([0-9a-f]*\)".*/\1/p')
[ "$H" = "$P" ] && ok "the rules are the pinned ones (pinned.txt)" || bad "the rules are the pinned ones: this game is $H, pinned.txt says $P. Changed the rules or the scene on purpose? Put $H in pinned.txt"
want "the bounds-checked build plays the same game" "$("$T/safe" verify "$T/a.rr")" "\"hash\":\"$P\""
sed 's/^inputs \([0-9]*\):/inputs 1:1 \1:/' "$T/a.rr" > "$T/t.rr"
code "a changed recording is refused" 90 $S verify "$T/t.rr"
sed 's/^box  *120 .*//' scene.txt > "$T/scene.txt"
code "another scene is refused" 90 $S verify "$T/a.rr" --scene "$T/scene.txt"
echo "coin 1" >> "$T/scene.txt"; code "a broken scene names its line" 92 $S trace --scene "$T/scene.txt"; want "  and says what is wrong" "$(cat "$T/out")" "coin wants 2 values"
code "an unknown option is refused" 80 $S trace --evry 5
want "events are told" "$($S trace "$T/a.rr")" "coin .* taken, won"
want "state after a step" "$($S state "$T/a.rr" --tick 100)" "^t=100 x="
A=$($S shot "$T/a.rr" --tick 200 -o "$T/a.png"); B=$("$T/safe" shot "$T/a.rr" --tick 200 -o "$T/b.png")
[ -n "$A" ] && [ "$A" = "$B" ] && cmp -s "$T/a.png" "$T/b.png" && ok "a picture, the same from both builds" || bad "picture: $A / $B"
want "it is a PNG" "$(od -An -tx1 -N8 "$T/a.png")" "89 50 4e 47 0d 0a 1a 0a"
want "timing" "$($S time)" '"picture_us":[0-9]'

if command -v curl >/dev/null; then
  PORT=$((20000 + $$ % 20000)); U=http://127.0.0.1:$PORT
  "$T/safe" serve --port $PORT >"$T/log" 2>&1 & SP=$!
  i=0; while [ $i -lt 50 ] && ! grep -q serving "$T/log"; do sleep 0.1; i=$((i+1)); done
  want "the page" "$(curl -s -m 5 $U/)" "<title>starter"
  # two viewers; the first plays, the second only looks and never confirms a frame
  curl -s -m 5 "$U/v?id=1" > "$T/v1" & c1=$!
  curl -s -m 5 "$U/v?id=2" > "$T/v2" & c2=$!
  sleep 0.5
  curl -s -m 5 "$U/i?id=1&n=1&k=2&ack=0"
  i=0; while [ $i -lt 30 ]; do i=$((i+1)); curl -s -m 5 "$U/i?id=1&n=$((i+1))&k=2&ack=$(frames "$T/v1")"; sleep 0.1; done
  curl -s -m 5 "$U/rec" > "$T/live.rr"
  wait $c1 $c2
  F1=$(frames "$T/v1"); F2=$(frames "$T/v2")
  [ "$F1" -gt 40 ] && ok "a stream of frames ($F1)" || bad "stream: $F1 frames"
  [ "$F2" -ge 1 ] && [ "$F2" -le 8 ] && ok "a viewer that lags gets few frames and stops nobody ($F2)" || bad "lagging viewer: $F2 frames"
  want "keys reach the game" "$(grep '^inputs' "$T/live.rr")" " 2:"
  want "the live game replays" "$($S verify "$T/live.rr")" '"verified":true'
  kill -0 $SP 2>/dev/null && ok "the server is still up" || bad "the server ended: $(cat "$T/log")"
fi
# the web build: the pilot plays the whole game inside the page, and the program here checks the recording it made
B=""; for b in "$BROWSER" google-chrome chromium chromium-browser; do [ -n "$b" ] && command -v "$b" >/dev/null && { B=$b; break; }; done
if ! command -v "${ZIG:-zig}" >/dev/null; then echo "skip web build, Windows window build (need zig)"
else
  OUT="$T/app.exe" code "the Windows window build" 0 ./build.sh app
  code "the web build" 0 ./build.sh web
  if [ -z "$B" ]; then echo "skip the game in a browser (no Chrome or Chromium found; set BROWSER=)"
  else
    timeout 60 "$B" --headless=new --no-sandbox --disable-gpu --user-data-dir="$T/chrome" --virtual-time-budget=8000 --dump-dom "file://$PWD/web/index.html#test" > "$T/dom" 2>/dev/null
    sed -n '/<pre>/,/<\/pre>/p' "$T/dom" | sed 's/.*<pre>//; /^#/d' > "$T/web.rr"
    want "the game in a browser is the same game" "$($S verify "$T/web.rr")" "\"hash\":\"$P\""
    want "and it replays there" "$(cat "$T/dom")" "# verified.*$P"
  fi
fi
echo "$pass passed, $fail failed"; [ $fail -eq 0 ]
