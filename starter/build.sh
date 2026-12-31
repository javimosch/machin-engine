#!/bin/sh
# starter: usage ./build.sh [--safe | windows | app | linux-app | web]   -> ./starter. Needs machin and a C compiler, nothing else.
# --safe adds bounds, division and overflow checks (slower): use it when something looks wrong.
# windows makes starter.exe instead, on any system (needs zig); it wants scene.txt and page.html beside it.
# app makes starter-app.exe: a Windows program with its own window (needs zig); it wants scene.txt beside it.
# linux-app makes ./starter-app: the same window on Linux (X11).
# web makes web/index.html: the game inside one page, no server (needs zig). Open it from the disk or put it on any web host.
# A copy of this folder elsewhere builds with ME=/path/to/machin-engine ./build.sh
set -e
W=""; case "$1" in ""|--safe) W="$1" ;; windows) W="--target windows"; OUT="${OUT:-starter.exe}" ;; app) W="--target windows"; OUT="${OUT:-starter-app.exe}" ;; linux-app) OUT="${OUT:-starter-app}" ;; web) ;; -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
cd "$(dirname "$0")"
E="${ME:-..}/engine"
[ -f "$E/60_r3d.src" ] || { echo "no engine in $E: set ME=/path/to/machin-engine" >&2; exit 92; }
command -v machin >/dev/null || { echo "machin is not on PATH: https://github.com/javimosch/machin" >&2; exit 92; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
MORE="$E/stream/png_plain.src"; MAIN="serve.src main.src"; [ "$1" != web ] || { MORE="$E/web/web.src"; MAIN=web.src; }
[ "$1" != app ] || { MORE="${WINAPP:-$E/winapp/winapp.src}"; MAIN=app.src; CFLAGS_EXTRA="-I$E/winapp"; }
[ "$1" != linux-app ] || { grep -v "^    link " "${WINAPP:-$E/winapp/winapp.src}" > "$T/winapp.src"; MORE="$T/winapp.src"; MAIN=app.src; CFLAGS_EXTRA="-I$E/winapp"; }
machin encode "$E/05_cli.src" "$E/06_util.src" "$E/07_journal.src" "$E/10_png.src" "$E/20_soft.src" "$E/60_r3d.src" "$E/104_font.src" \
  $MORE sim.src pilot.src view.src live.src $MAIN > "$T/starter.mfl"
if [ "$1" = web ]; then
  mkdir -p web; sh "$E/web/pack.sh" page.html "$T/starter.mfl" scene.txt web.js > "$T/index.html"; mv "$T/index.html" web/index.html
  echo "built web/index.html"; exit
fi
machin build "$T/starter.mfl" -o "${OUT:-starter}" $W ${CFLAGS_EXTRA:+--cflags "$CFLAGS_EXTRA"}
