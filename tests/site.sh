#!/bin/sh
# tests/site.sh: the web site goes together (tools/site.sh), and the list of renderers follows the repo (tools/renderer-status.sh). Needs git and python3, 2 s
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "site: $1"; exit 1; }
SITE=https://example.org/me tools/site.sh "$T/a" > "$T/log" 2>&1 || { cat "$T/log"; fail "does not go together"; }
grep -q 'og:image" content="https://example.org/me/img/' "$T/a/index.html" || fail "no picture for a shared link"
[ "$(grep -c '<tr class=' "$T/a/renderers.html")" = 11 ] || fail "not eleven renderers"
mkdir "$T/b"; echo mine > "$T/b/x"; tools/site.sh "$T/b" > /dev/null 2>&1 && fail "took a folder with something else in it"; [ "$(cat "$T/b/x")" = mine ] || fail "touched a folder of somebody else"
# a repo of its own: a renderer is on main only while its code is there
git init -q "$T/r" && mkdir -p "$T/r/tools" "$T/r/engine/web" && cp tools/renderer-status.sh "$T/r/tools/" && cp engine/web/gl.js "$T/r/engine/web/" && cp build-patch-web.py "$T/r/" || fail "no repo"
say(){ git -C "$T/r" add -A && git -C "$T/r" -c user.name=t -c user.email=t@example.org commit -qm x && "$T/r/tools/renderer-status.sh" HEAD | grep "^$1 " | grep -q " $2 "; }
say WebGL2 'on main' || fail "does not see WebGL2"; rm "$T/r/engine/web/gl.js"; say WebGL2 local || fail "claims WebGL2 without its code"
"$T/r/tools/renderer-status.sh" HEAD | grep -q 'on main' && fail "claims renderers of an empty repo"; tools/renderer-status.sh nowhere > /dev/null 2>&1; [ $? = 92 ] || fail "takes a REF that is not there"
echo "site: ok"
