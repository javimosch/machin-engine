#!/bin/sh
# starter: usage ./build.sh [--safe | windows]   -> ./starter. Needs machin and a C compiler, nothing else.
# --safe adds bounds, division and overflow checks (slower): use it when something looks wrong.
# windows makes starter.exe instead, on any system (needs zig); it wants scene.txt and page.html beside it.
# A copy of this folder elsewhere builds with ME=/path/to/machin-engine ./build.sh
set -e
W=""; case "$1" in ""|--safe) W="$1" ;; windows) W="--target windows"; OUT="${OUT:-starter.exe}" ;; -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; *) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
cd "$(dirname "$0")"
E="${ME:-..}/engine"
[ -f "$E/60_r3d.src" ] || { echo "no engine in $E: set ME=/path/to/machin-engine" >&2; exit 92; }
command -v machin >/dev/null || { echo "machin is not on PATH: https://github.com/javimosch/machin" >&2; exit 92; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
machin encode "$E/05_cli.src" "$E/06_util.src" "$E/07_journal.src" "$E/10_png.src" "$E/20_soft.src" "$E/60_r3d.src" "$E/104_font.src" \
  "$E/stream/png_plain.src" sim.src pilot.src view.src serve.src main.src > "$T/starter.mfl"
machin build "$T/starter.mfl" -o "${OUT:-starter}" $W ${CFLAGS_EXTRA:+--cflags "$CFLAGS_EXTRA"}
