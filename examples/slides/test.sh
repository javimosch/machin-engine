#!/bin/sh
# slides: the deck parses and fits, mistakes name their line, and the web page shows the same pictures. About 5 s.
# Needs machin and a C compiler; the web checks also need zig and Chrome or Chromium (BROWSER=) and are skipped without them.
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok(){ pass=$((pass+1)); echo "ok   $1"; }
bad(){ fail=$((fail+1)); echo "FAIL $1"; }
want(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else bad "$1: $2"; fi; }          # name, output, pattern
OUT="$T/slides" ./build.sh >"$T/b" 2>&1 || { cat "$T/b"; echo "FAIL build"; exit 1; }
S="$T/slides"
R=$($S check); want "deck.txt fits" "$R" '"ok":true'
N=$(echo "$R" | sed 's/.*"slides":\([0-9]*\).*/\1/')
wrong(){ printf "$2" > "$T/d.txt"; O=$($S check --deck "$T/d.txt"); [ $? -eq 85 ] && want "$1" "$O" "$3" || bad "$1: $O"; }
wrong "a deck begins with a title" 'hello\n' 'line 1: a deck begins'
wrong "a box with a value missing" '# A\n\nbox 0 0 10 10 FF0000\n' 'line 3: box wants'
wrong "a letter the font does not have" '# A\n- caf\303\251\n' 'line 2: the font has no sign for column 6'
wrong "a slide that is too full" "# A\n$(i=0; while [ $i -lt 11 ]; do printf -- '- one\\n'; i=$((i+1)); done)" 'line 8: does not fit on slide 1'
wrong "a title that is too long" "# A\n# $(i=0; while [ $i -lt 90 ]; do printf 'title '; i=$((i+1)); done)" 'line 2: the title is too long'
wrong "a word that is too long" "# A\n- $(i=0; while [ $i -lt 90 ]; do printf 'word'; i=$((i+1)); done)" 'line 2: does not fit'
i=1; while [ $i -le "$N" ]; do $S shot $i -o "$T/$i.png" | sed 's/.*"picture":"\([0-9a-f]*\)".*/slide '$i' \1/'; i=$((i+1)); done > "$T/native"
[ "$(wc -l < "$T/native")" -eq "$N" ] && ok "a picture of each slide" || bad "pictures: $(cat "$T/native")"
want "they are PNG" "$(od -An -tx1 -N8 "$T/1.png")" "89 50 4e 47 0d 0a 1a 0a"
B=""; for b in "$BROWSER" google-chrome chromium chromium-browser; do [ -n "$b" ] && command -v "$b" >/dev/null && { B=$b; break; }; done
if ! command -v "${ZIG:-zig}" >/dev/null; then echo "skip web build (needs zig)"
elif ! ./build.sh web >"$T/b" 2>&1; then bad "web build: $(cat "$T/b")"
elif [ -z "$B" ]; then ok "web build"; echo "skip the page in a browser (no Chrome or Chromium found; set BROWSER=)"
else
  timeout 60 "$B" --headless=new --no-sandbox --disable-gpu --user-data-dir="$T/chrome" --virtual-time-budget=8000 --dump-dom "file://$PWD/web/index.html#test" 2>/dev/null |
    sed 's/.*<pre>//' | grep '^slide ' > "$T/web"
  cmp -s "$T/native" "$T/web" && ok "the page shows the same pictures" || bad "page: $(cat "$T/web")"
fi
echo "$pass passed, $fail failed"; [ $fail -eq 0 ]
