#!/bin/sh
# pack: one web page out of a program. usage: engine/web/pack.sh PAGE.html PROGRAM.mfl TEXT-FILE PAGE.js > index.html      (needs zig)
# Compiles the program to wasm. The page's <script id="source"> ... </script> is replaced by the text file (id="data"), the program (base64),
# engine/web/web.js and PAGE.js. One file, because a browser that opens a page from the disk does not let it load a second one.
set -e
[ $# = 4 ] || { sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0" >&2; exit 80; }
for f in "$@"; do [ -s "$f" ] || { echo "cannot read $f" >&2; exit 92; }; done
command -v "${ZIG:-zig}" >/dev/null || { echo "zig is not on PATH: https://ziglang.org/download/" >&2; exit 92; }
grep -q '^<script id="source">' "$1" || { echo "no line <script id=\"source\"> in $1" >&2; exit 85; }
! grep -qi '</script' "$3" || { echo "$3 must not hold </script" >&2; exit 85; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
# without -s the program carries 1.2 MB of names for a debugger; machin hands no flags on for this target
printf '#!/bin/sh\nexec "%s" "$@" -s\n' "${ZIG:-zig}" > "$W/zig"; chmod +x "$W/zig"
ZIG="$W/zig" machin build "$2" --target wasm -o "$W/program.wasm" >&2
sed '/^<script id="source">/,$d' "$1"
printf '<script type="text/plain" id="data">'; cat "$3"; echo '</script>'
printf '<script>const WASM="'; base64 < "$W/program.wasm" | tr -d '\n'; echo '";</script>'
echo '<script>'; cat "$(dirname "$0")/web.js" "$4"; echo '</script>'
sed '1,/^<script id="source">/d' "$1" | sed '1,/^<\/script>/d'
