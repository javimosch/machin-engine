#!/usr/bin/env python3
"""tests/planet-web.py [PAGE]: the planet in a page (build-planet-web.py) draws the picture of ./planet, point for point, with one, two and four
workers and without any; a walk is the same with any number of them; and it stays small; its folder asks
nothing of another site and holds no path, address or name of whoever built it (PRIVATE='word|word': more words to look for). Builds the page unless PAGE is given.
Needs ./planet (build-planet.sh), Chrome (CHROME), python3 with playwright and Pillow. About a minute. No port is opened but planet's own, on 127.0.0.1."""
import sys, os, io, re, gzip, base64, socket, subprocess, tempfile, time, urllib.request
from playwright.sync_api import sync_playwright
from PIL import Image
ME = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); CHROME = os.environ.get('CHROME', '/usr/bin/google-chrome'); T = tempfile.TemporaryDirectory(); bad = 0
def say(ok, s):
    global bad; bad += not ok; print('ok  ' if ok else 'FAIL', s, flush=True)
PAGE = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else T.name + '/page'
if len(sys.argv) < 2 and subprocess.run([ME + '/build-planet-web.py', PAGE]).returncode: sys.exit('planet-web: the page does not build')
# the folder: only its own files, nothing from elsewhere, nothing about the builder
names = sorted(os.listdir(PAGE)); say(names == ['hand.js', 'index.html', 'local.js', 'planet.wasm.gz'], 'the page is four files: ' + ' '.join(names)); found = []
for f in names:
    s = open(PAGE + '/' + f, 'rb').read(); s = (gzip.decompress(s) if f.endswith('.gz') else s).decode('latin-1')
    for what, r in (('another site', r'(?i)\b(?:https?|wss?)://[\w.-]+|(?:src|href)=["\']?//|url\(["\']?//'), ('path', r'/(?:home|Users|root|tmp|data|mnt)/[\w.-]+'), ('address', r'\b(?:10|100|127|172|192)\.\d{1,3}\.\d{1,3}\.\d{1,3}\b'), ('machine', r'(?i)\b%s\b' % re.escape(socket.gethostname())), ('private word', '(?i)' + os.environ.get('PRIVATE', '(?!)'))):
        found += ['%s: %s %s' % (f, what, m[0]) for m in re.finditer(r, s)]
say(not found, 'nothing from another site, nothing private' + ''.join('\n     ' + x for x in found[:9]))
asked = []
# what ./planet draws: every brick made at once (--budget 0)
with socket.socket() as k: k.bind(('127.0.0.1', 0)); PORT = k.getsockname()[1]
srv = subprocess.Popen([ME + '/planet', 'planet-serve', '--worlds', '1', '--more', 'games/planet/winter.world', '--budget', '0', '--threads', '3', '--host', '127.0.0.1', '--port', str(PORT)], cwd=ME, stdout=subprocess.PIPE, text=True)
LOOKS = [(1, 1, 2), (4, 1, 7), (2, 5, 1), (3, 1, 90), (5, 1, 2)]; want = {}
def way(go): return (1, 90) if go == 90 else (go,)        # one goes up into space from where one stands
def ask(line, who): return Image.open(io.BytesIO(urllib.request.urlopen('http://127.0.0.1:%d/f?s=%s&%s' % (PORT, who, line), timeout=60).read())).convert('RGB')
try:
    srv.stdout.readline()
    for k, seed, go in LOOKS:
        for a in way(go): want[k, seed, go] = ask('kind=%d&seed=%d&go=%d&fade=1' % (k, seed, a), '%d-%d-%d' % (k, seed, go))
finally: srv.terminate(); srv.wait()
def page(b, query):
    c = b.new_context(viewport={'width': 1000, 'height': 600}); g = c.new_page(); base = 'http://localhost:8080/'; c.on('request', lambda r: asked.append(r.url))
    def answer(r):
        f = PAGE + '/' + (r.request.url.split('?')[0][len(base):] or 'index.html')
        if os.path.isfile(f): r.fulfill(status=200, body=open(f, 'rb').read(), headers={'content-type': {'.js': 'text/javascript', '.html': 'text/html'}.get(os.path.splitext(f)[1], 'application/octet-stream')})
        else: r.fulfill(status=404, body='')
    c.route(base + '**', answer); g.goto(base + query); g.wait_for_function('window.local && (local.ready || local.error || local.state.whole)', timeout=60000); e = g.evaluate('local.error ?? null')
    if e: say(False, query + ': ' + e)
    return c, g
def look(g): return Image.open(io.BytesIO(base64.b64decode(g.evaluate("document.getElementById('c').toDataURL('image/png')").split(',')[1]))).convert('RGB')
def far(a, b): return sum(p != q for p, q in zip(a.getdata(), b.getdata())) if a.size == b.size else -1
WALK = """async () => { for (let i = 0; i < 24; i++) await local.picture('/i?kind=1&seed=1&fade=1&fw=100&sd=20&up=' + (i < 12 ? -100 : 0) + '&run=1&yw=' + (i % 5 * 90) + '&pt=-20', 50, 24); }"""
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME); walks = {}
    for n, looks in ((4, LOOKS), (2, LOOKS[1:3]), (1, LOOKS[:1]), (0, LOOKS[1:2])):
        c, g = page(b, '?still&workers=%d' % n)
        for k, seed, go in looks:
            g.evaluate('([k, s]) => local.world(k, s)', [k, seed]); r = g.evaluate("async (a) => { let r; for (const l of a) r = await local.picture(l, 1, 0); return [r.bricks, r.mb, local.state.maker, local.state.world]; }", ['/i?kind=%d&seed=%d&go=%d&fade=1' % (k, seed, a) for a in way(go)])
            d = far(want[k, seed, go], look(g)); say(d == 0, 'world %d seed %d place %d, %d workers: %d points differ (%d bricks, %d MB, %d MB while the world is made in %.1f s)' % (k, seed, go, n, d, *r[:3], r[3] / 1000))
            say(max(r[1:3]) <= (300 if n < 2 else 600), 'no more than %d MB' % (300 if n < 2 else 600))
        if n in (4, 1): g.evaluate('() => local.world(1, 1)'); g.evaluate("() => local.picture('/i?kind=1&seed=1&go=1&fade=1', 1, 0)"); g.evaluate(WALK); walks[n] = look(g)
        c.close()
    say(far(walks[4], walks[1]) == 0, 'a walk of 24 pictures with few bricks at a time: the same with 4 workers and with 1')
    # a pool that is too small for the view: coarser bricks, no wrong ones
    c, g = page(b, '?still&workers=2&bricks=1200'); g.evaluate('() => local.world(1, 1)'); g.evaluate("async () => { await local.picture('/i?kind=1&seed=1&go=2&fade=1', 1, 100); for (let i = 0; i < 16; i++) await local.picture('/i?kind=1&seed=1&fade=1', 1, 200); }"); a = look(g); g.evaluate("() => local.picture('/i?kind=1&seed=1&fade=1', 1, 200)")
    w = want[1, 1, 2]; m = sum(abs(x - y) for p_, q_ in zip(a.getdata(), w.getdata()) for x, y in zip(p_, q_)) / (352 * 192 * 3); say(far(a, look(g)) == 0 and m < 12, 'too few bricks for a forest: the picture stands still and is close (%.1f of 255 off)' % m); c.close()
    # the page by itself: it starts, and it says what it costs
    c, g = page(b, '?workers=2&size=176'); s = g.evaluate("[document.getElementById('hud').textContent, document.getElementById('slow') != null, document.getElementById('fps') != null]"); say(bool(re.search(r'\d+ ms a picture, \d+ MB\n2 workers, 176 x 96', s[0])) and s[1] and s[2], 'the page runs and shows its time, memory and workers')
    say(0 < g.evaluate('local.state.land') < g.evaluate('local.state.first') and g.evaluate('local.state.landmb') <= 300, 'the land is there first: %.1f s, the picture with water %.1f s' % tuple(x / 1000 for x in g.evaluate('[local.state.land, local.state.first]'))); c.close()
    c, g = page(b, ''); say(g.evaluate('local.size()') == [352, 192], 'it starts with 352 x 192'); c.close()
    say(all(u.startswith(('http://localhost:8080/', 'data:', 'blob:')) for u in asked), 'while running it asked only for its own files (%d requests)' % len(asked)); b.close()
print('%d failed' % bad if bad else 'planet-web: ok'); sys.exit(1 if bad else 0)
