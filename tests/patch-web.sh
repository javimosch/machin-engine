#!/bin/sh
# tests/patch-web.sh: the page with worlds to walk in (build-patch-web.py), one place. usage: tests/patch-web.sh
# Needs what build-patch-web.py needs (PATCHDATA). With google-chrome or chromium (CHROME) it is also drawn there and its thumbs are tried; without, only built
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail(){ echo "patch-web: $1"; exit 1; }
./build-patch-web.py "$T/p" --worlds games/planet/winter.world:1:1 > "$T/log" 2>&1 || { tail -20 "$T/log"; fail "build"; }
for f in index.html page.js gen.js core.js gl.js patch.wasm.gz worlds/winter-1-1.bin.gz ground/snow.jpg README.txt; do [ -s "$T/p/$f" ] || fail "no $f"; done
mkdir "$T/other"; echo mine > "$T/other/a"; ./build-patch-web.py "$T/other" --worlds dry:4:1 > /dev/null 2>&1 && fail "a folder with something else in it was taken"; [ "$(cat "$T/other/a")" = mine ] || fail "a file of somebody else is gone"
B=${CHROME:-$(command -v google-chrome || command -v chromium)} || { echo "patch-web: ok (built; no browser here to draw it)"; exit 0; }
cat > "$T/try.py" <<'P'
import sys
s = open(sys.argv[1] + '/index.html').read().replace('</body>', '''<script type="module">
const R = [], P = window.page, cv = document.getElementById('c'), same = (a, b) => a.every((v, i) => v == b[i]), at = () => [0, 1, 2, 3, 4].map(P.num), nap = (ms) => new Promise((r) => setTimeout(r, ms));
while (!P.ready && !P.error) await nap(50); const ok = (w, b) => R.push((b ? 'ok ' : 'FAIL ') + w);
try { ok('no error: ' + P.error, !P.error); ok('at the place asked for', P.here == 'winter 1-1'); P.picture(); const c = document.createElement('canvas').getContext('2d'); c.drawImage(cv, 0, 0); const d = c.getImageData(0, 0, 160, 90).data, seen = new Set(); let sum = 0; for (let i = 0; i < d.length; i += 4) { seen.add(d[i] >> 3 << 10 | d[i + 1] >> 3 << 5 | d[i + 2] >> 3); sum += d[i]; } ok('a picture: ' + seen.size + ' colours, mean ' + Math.round(sum / 14400), seen.size > 60 && sum / 14400 > 90 && sum / 14400 < 220); ok('the graphics card does not complain', P.gl.getError() == 0);
  const a = at(); P.step(1000, 1000, 0, 0); const b = at(), far = Math.hypot(b[0] - a[0], b[1] - a[1]); ok('a second on foot: ' + Math.round(far) + ' mm', far > 1500 && far < 2300); P.look(500, 300); const e = at(); ok('looks round', e[3] == b[3] - 5000 && e[4] == b[4] + 3000); await P.go('winter', '1-1'); ok('the same place again', same(at().slice(0, 2), [0, 0])); } catch (e) { ok(String(e), false); }
const o = document.createElement('pre'); o.id = 'res'; o.textContent = R.join('\\n') + '\\n'; document.body.append(o);</script></body>''')
open(sys.argv[1] + '/try.html', 'w').write(s)
P
python3 -I "$T/try.py" "$T/p"; timeout 120 "$B" --headless=new --no-sandbox --use-angle=swiftshader --enable-unsafe-swiftshader --allow-file-access-from-files --user-data-dir="$T/prof" --virtual-time-budget=60000 --dump-dom "file://$T/p/try.html?still&w=160&h=90" > "$T/dom" 2> /dev/null
sed -n '/<pre id="res">/,/<\/pre>/p' "$T/dom" | sed 's/<[^>]*>//g' | grep . > "$T/res"; cat "$T/res"; [ "$(grep -c '^ok' "$T/res")" = 7 ] && ! grep -q FAIL "$T/res" || fail "in the browser"
echo "patch-web: ok"
