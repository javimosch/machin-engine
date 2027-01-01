#!/bin/sh
# site: puts the web site together and checks it. usage: tools/site.sh OUT [PAGE ...]      then: python3 -m http.server 8000 --bind 127.0.0.1 --directory OUT
# The pages are docs/*.html, docs/demos, docs/img and docs/style.css, plain files. Two things are put in: the renderers as the repo has them
# (tools/renderer-status.sh, REF=origin/main) and the built PAGEs, which are not kept in the repo: the folder build-planet-web.py made, as
# demos/worlds/play (0.2 MB), and the one build-patch-web.py made, as demos/worlds-walk/play (50 MB). Each is known by what is in it.
# SITE=https://... : the address it will have, for the picture that a shared link shows. OUT must be new, empty, or an older site.
# It fails on a link to a file that is not there, on anything loaded from elsewhere, and on a path of whoever built it. Nothing is sent anywhere.
case "$1" in ""|-h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; -*) echo "unknown option: $1 (see $0 --help)" >&2; exit 80 ;; esac
OUT=$(realpath -m "$1"); shift; PLANET=; WORLDS=
for a in "$@"; do a=$(realpath -m "$a")
  if [ -s "$a/planet.wasm.gz" ]; then PLANET=$a; elif [ -s "$a/patch.wasm.gz" ]; then WORLDS=$a
  else echo "no page with worlds in $a: ./build-planet-web.py or ./build-patch-web.py makes it" >&2; exit 92; fi; done
cd "$(dirname "$0")/.." || exit 110
[ ! -e "$OUT" ] || [ -f "$OUT/.nojekyll" ] || [ -z "$(ls -A "$OUT")" ] || { echo "$OUT holds something else" >&2; exit 85; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tools/renderer-status.sh ${REF:+"$REF"} --html > "$T/table" || exit
rm -rf "$OUT"; mkdir -p "$OUT/demos" && cp docs/*.html docs/style.css "$OUT/" && cp -r docs/img "$OUT/" && cp -r docs/demos/. "$OUT/demos/" && touch "$OUT/.nojekyll" || exit 110
[ -z "$PLANET" ] || cp -r "$PLANET" "$OUT/demos/worlds/play"
[ -z "$WORLDS" ] || cp -r "$WORLDS" "$OUT/demos/worlds-walk/play"
SITE=${SITE%/} python3 -I - "$OUT" "$T/table" <<'P'
import os, re, sys
out, table = sys.argv[1:]; site = os.environ.get('SITE', ''); bad = []
SIX = [('dry-trees', 'dry', '2-0', 'Dry world, mountains'), ('ice-river', 'ice', '2-5', 'Ice world, snow'), ('earth-firs', 'earth', '2-0', 'Earth, mountains'), ('jungle', 'jungle', '2-1', 'Jungle, forest'), ('winter', 'winter', '2-1', 'Winter, forest'), ('dry-river', 'dry', '2-6', 'Dry world, river')]
six = '\n'.join('<li><a href="play/index.html?world=%s&amp;place=%s"><img src="../../img/%s.jpg" width="1600" height="900" loading="lazy" alt="%s"><span>%s</span></a></li>' % (w, p, f, t, t) for f, w, p, t in SIX)
def put(p, name, text):
    s = open(p).read(); a, b = '<!--%s-->' % name, '<!--/%s-->' % name; assert s.count(a) == s.count(b) == 1, (p, name); open(p, 'w').write(s[:s.index(a)] + text.strip() + s[s.index(b) + len(b):])
put(out + '/renderers.html', 'table', open(table).read()); put(out + '/demos/worlds-walk/index.html', 'six', six)
for d, _, names in os.walk(out):
    if d.endswith('/play') or '/play/' in d: continue
    for n in names:
        p = d + '/' + n
        if not n.endswith(('.html', '.css')): continue
        s = open(p).read()
        if n.endswith('.html') and site:
            t = re.search('<title>(.*?)</title>', s)[1]; x = re.search('name="description" content="(.*?)"', s)[1]; at = os.path.relpath(p, out).replace('index.html', '')
            s = s.replace('</head>', ''.join('<meta %s="%s" content="%s">' % m for m in (('property', 'og:title', t), ('property', 'og:description', x), ('property', 'og:type', 'website'), ('property', 'og:url', site + '/' + at), ('property', 'og:image', site + '/img/dry-trees.jpg'), ('name', 'twitter:card', 'summary_large_image'))) + '</head>'); open(p, 'w').write(s)
        for k, u in re.findall(r'(<(?:img|video|script|link|source|iframe)[^>]*?(?:src|href|poster)=|url\()"?(https?:|//)', s): bad.append('loaded from elsewhere in ' + p + ': ' + k)
        for u in re.findall(r'(?:src|href|poster)="([^"#?]+)', s):
            if not re.match('[a-z]+:', u) and not os.path.isfile(os.path.join(d, u)) and not (u.startswith('play/') and not os.path.isdir(d + '/play')): bad.append('%s: no file %s' % (os.path.relpath(p, out), u))
        m = re.search(r'/home/\w+|/Users/\w+|/root/|/tmp/', s)
        if m: bad.append('private: %s in %s' % (m[0], p))
if bad: print('\n'.join(bad)); sys.exit(1)
P
[ $? = 0 ] || { echo "site: not good"; exit 1; }
[ -n "$PLANET" ] || echo "without the planets: 'Start' on demos/worlds leads nowhere until its PAGE is given"
[ -n "$WORLDS" ] || echo "without the walks: 'Start walking' on demos/worlds-walk leads nowhere until its PAGE is given"
echo "$OUT: $(du -sm "$OUT" | cut -f1) MB, $(find "$OUT" -name '*.html' | wc -l) pages"
