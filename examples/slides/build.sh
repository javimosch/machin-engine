#!/bin/sh
# slides: usage ./build.sh [web | app | linux-app]   -> ./slides (needs machin and a C compiler), web/index.html: the talk in one page, or
# slides-app.exe: the talk in a Windows window, with deck.txt beside it (both need zig)
# linux-app makes ./slides-app, the same window on Linux (X11)
# A copy of this folder elsewhere builds with ME=/path/to/machin-engine ./build.sh
set -e
W=""; case "$1" in ""|web) ;; app) W="--target windows"; OUT="${OUT:-slides-app.exe}" ;; linux-app) OUT="${OUT:-slides-app}" ;; -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
cd "$(dirname "$0")"
E="${ME:-../..}/engine"
[ -f "$E/60_r3d.src" ] || { echo "no engine in $E: set ME=/path/to/machin-engine" >&2; exit 92; }
command -v machin >/dev/null || { echo "machin is not on PATH: https://github.com/javimosch/machin" >&2; exit 92; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
END="$E/stream/png_plain.src main.src"; [ "$1" != web ] || END="$E/web/web.src web.src"
[ "$1" != app ] || END="${WINAPP:-$E/winapp/winapp.src} app.src"
[ "$1" != linux-app ] || { grep -v "^    link " "${WINAPP:-$E/winapp/winapp.src}" > "$T/winapp.src"; END="$T/winapp.src app.src"; W=" "; }
machin encode "$E/05_cli.src" "$E/06_util.src" "$E/10_png.src" "$E/20_soft.src" "$E/60_r3d.src" "$E/104_font.src" slides.src $END > "$T/slides.mfl"
if [ "$1" = web ]; then
  mkdir -p web; sh "$E/web/pack.sh" page.html "$T/slides.mfl" deck.txt web.js > "$T/index.html"; mv "$T/index.html" web/index.html
  echo "built web/index.html"; exit
fi
machin build "$T/slides.mfl" -o "${OUT:-slides}" $W ${W:+--cflags "-I$E/winapp"}
