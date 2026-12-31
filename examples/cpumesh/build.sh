#!/bin/sh
# cpumesh: usage ./build.sh [--safe]              -> ./cpumesh (pack, shot, bench)
#                ./build.sh web OUT.html MODEL.cpm.. -> one page with the program and the models inside (the page offers a choice), no server, no WebGL (needs zig)
# --safe adds bounds and overflow checks. A copy of this folder elsewhere builds with ME=/path/to/machin-engine ./build.sh
set -e
case "$1" in ""|--safe) ;; web) [ $# -ge 3 ] || { echo "want OUT.html MODEL.cpm (see $0 --help)" >&2; exit 82; }; OUT=$2; shift 2; for f in "$@"; do [ -s "$f" ] || { echo "cannot read $f" >&2; exit 92; }; done; set -- web "$@" ;;
-h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
D=$(cd "$(dirname "$0")" && pwd); E="${ME:-$D/../..}/engine"
[ -f "$E/90_glb.src" ] || { echo "no engine in $E: set ME=/path/to/machin-engine" >&2; exit 92; }
command -v machin >/dev/null || { echo "machin is not on PATH: https://github.com/javimosch/machin" >&2; exit 92; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ "$1" = web ]; then
  machin encode "$E/06_util.src" "$D/draw.src" "$D/scene.src" "$D/web.src" "$E/web/web.src" > "$T/p.mfl"
  shift; for f in "$@"; do base64 < "$f" | tr -d '\n'; echo; done > "$T/model.txt"
  sh "$E/web/pack.sh" "$D/page.html" "$T/p.mfl" "$T/model.txt" "$D/web.js" > "$T/index.html"; mv "$T/index.html" "$OUT"
  echo "built $OUT"; exit
fi
machin encode "$E/05_cli.src" "$E/06_util.src" "$E/07_journal.src" "$E/10_png.src" "$E/20_soft.src" "$E/90_glb.src" \
  "$D/pack.src" "$D/draw.src" "$D/scene.src" "$D/main.src" > "$T/p.mfl"
machin build "$T/p.mfl" -o "${OUT:-$D/cpumesh}" $1
