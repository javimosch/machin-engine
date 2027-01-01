#!/usr/bin/env python3
"""The patch viewer as a web page with ready-made worlds: a folder any web server can give out (docs/WORLDS.md).
  ./build-patch-web.py OUT [--worlds earth:120:32,jungle:13:12,winter:102:12,ice:540:12,dry:406:21] [--side 512]
A world is a name or a FILE.world (winter: games/planet/winter.world), then its places and its seeds, a digit each (`planet patch --place`, `--seed`); the first is shown first. Needs ./planet, machin with zig for wasm, glslangValidator (GLSLANG), python3 with Pillow,
and the ground pictures of build-patch.sh: PATCHDATA, default patch-walk.d. Patches are kept in OUT.work and not made again while ./planet and the record stay."""
import array, gzip, hashlib, json, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ME = os.path.dirname(os.path.abspath(__file__)); sys.dont_write_bytecode = True; sys.path.insert(0, ME + '/tools/both'); import forweb
def die(why): print('build-patch-web: ' + why, file=sys.stderr); sys.exit(1)
a = sys.argv[1:]; o = {'--worlds': 'earth:120:32,jungle:13:12,winter:102:12,ice:540:12,dry:406:21', '--side': '512'}; OUT = None
if not a or a[0] in ('-h', '--help'): print(__doc__); sys.exit(0)
while a:
    t = a.pop(0)
    if t in o and a: o[t] = a.pop(0)
    elif t[0] == '-' or OUT: die('unknown option: ' + t)
    else: OUT = os.path.abspath(t)
OUT or die('no OUT'); W = OUT + '.work'; P = ME + '/games/patch'; SIDE = int(o['--side']); DATA = os.environ.get('PATCHDATA', ME + '/patch-walk.d'); read = lambda p: open(p, encoding='utf-8').read()
if os.path.exists(OUT) and os.listdir(OUT) and not os.path.exists(OUT + '/patch.wasm.gz'): die(OUT + ' holds something else')
for f in ('/planet',): os.path.exists(ME + f) or die('missing: .' + f + ' (./build-planet.sh)')
os.path.isdir(DATA + '/ground') or die('no ground pictures in ' + DATA + ' (./build-patch.sh, or PATCHDATA)')
GL = os.environ.get('GLSLANG') or shutil.which('glslangValidator') or ME + '/../machin-vk/third_party/glslang/bin/glslangValidator'; os.path.exists(GL) or die('glslangValidator not found: set GLSLANG')
def put(f, s): open(OUT + '/' + f, 'w').write(s)
def run(*c, **k):
    r = subprocess.run(c, capture_output=True, text=True, **k)
    if r.returncode: die(' '.join(c[:3]) + '\n' + '\n'.join(l[:300] for l in (r.stdout + r.stderr).split('\n') if l[:1] != ' ')[:3000])
    return r.stdout
os.makedirs(W, exist_ok=True)
# ---- shaders: the viewer's own, after the preprocessor, in the browser's dialect ----
F = {'sky': ('sky.vert', 'sky.frag', ''), 'land': ('land.vert', 'land.frag', ''), 'thing': ('thing.vert', 'thing.frag', ''), 'landdeep': ('land.vert', 'deep.frag', 'DEEP'), 'thingdeep': ('thing.vert', 'thingdeep.frag', 'DEEP'), 'many': ('thing.vert', 'thing.frag', 'MANY'), 'manydeep': ('thing.vert', 'thingdeep.frag', 'DEEP MANY')}; COUNT = {'float': 1, 'vec2': 2, 'vec3': 3, 'vec4': 4, 'mat3': 9, 'mat4': 16}; KINDS = ('mesh', 'full'); PR = []; LAYERS = 1; on = False
for l in read(P + '/shaders/uniforms.txt').split('\n'):
    t = l.split()
    if not t: continue
    if t[0] == 'surfaces': LAYERS = int(t[2])
    elif t[0] == 'program':
        on = t[1] in F
        if on: PR.append({'n': t[1], 'size': int(t[2]), 'kind': next(k for k in t[5:] if k in KINDS), 'how': [k for k in t[5:] if k not in KINDS and k[:2] != 'w='], 'uni': {}, 'tex': {}})
    elif on: PR[-1]['uni'][t[0]] = [int(t[1]) // 4, COUNT[t[2]], int(t[3])]
if {p['n'] for p in PR} != set(F): die('uniforms.txt and the programs here do not match')
def shader(f, x, defs):
    n = '%s/s.%s' % (W, x); open(n, 'w').write(read(P + '/shaders/common.glsl') + read(P + '/shaders/leaf.glsl') + read(P + '/shaders/' + f))
    return re.sub(r'(?m)^\s*#line[^\n]*\n|^\s*\n', '', run(GL, '-E', *['-D' + d for d in defs], n)).replace('#extension GL_GOOGLE_include_directive : enable\n', '')
for p in PR:
    v, f, d = F[p['n']]; d = d.split(); s = [shader(v, 'vert', d), shader(f, 'frag', d + (['FRAG'] if f in ('sky.frag', 'land.frag', 'thing.frag') else []))]; A, B = forweb.names(s[0], 'out'), forweb.names(s[1], 'in')
    if any(A.get(k) != B[k] for k in B): die(p['n'] + ': the .vert and the .frag call what they hand over by different names')
    for k, x, t in (('v', 'vert', s[0]), ('f', 'frag', s[1])): p[k] = forweb.es(t, x == 'frag', p, die); n = '%s/%s.%s' % (W, p['n'], x); open(n, 'w').write(p[k]); run(GL, n)
print('%d programs of shaders' % len(PR), flush=True)
# ---- the program ----
src = [ME + '/engine/05_cli.src', ME + '/engine/06_util.src', *(P + '/' + f for f in ('land.src', 'shapes.src', 'plants.src', 'view.src', 'page/web.src'))]; open(W + '/p.mfl', 'w').write(run('machin', 'encode', *src)); run('machin', 'build', W + '/p.mfl', '--target', 'wasm', '-o', W + '/p.wasm'); wasm = forweb.bare(open(W + '/p.wasm', 'rb').read()); print('program built', flush=True)
# ---- the worlds ----
def pack(d):                                                   # page.js unpacks it
    rd = lambda f: open(d + '/' + f, 'rb').read(); j, i = rd('patch.json'), rd('instances.json'); out = [len(j).to_bytes(4, 'little'), len(i).to_bytes(4, 'little'), j, i]
    for g in ('near', 'mid', 'far'):
        h = array.array('i', rd(g + '.height')); n = int(len(h) ** .5 + .5); m = n * n
        if g == 'near': out.append(n.to_bytes(4, 'little'))
        elif n != 257: die(d + ': a grid of another size')
        z = array.array('I', bytes(4 * m)); up = [0] * n
        for y in range(n):
            row = h[y * n:y * n + n]; w = u = 0
            for x in range(n): e = row[x] - w - up[x] + u; w, u = row[x], up[x]; z[y * n + x] = (e << 1 ^ e >> 63) & 0xffffffff
            up = row
        b = z.tobytes(); out += [b[k::4] for k in range(4)]; b = rd(g + '.ground')
        for k in range(8):
            c = b[k::8]
            for y in range(n): r = c[y * n:y * n + n]; out.append(bytes((p - q) & 255 for p, q in zip(r, b'\0' + r)))
    return gzip.compress(b''.join(out), 9, mtime=0)
key0 = hashlib.sha256(open(ME + '/planet', 'rb').read()).hexdigest(); TITLE = {'dry': 'Dry world', 'ice': 'Ice world'}; WORLDS = []; jobs = []
for w in o['--worlds'].split(','):
    w, places, seeds = (w.split(':') + ['', ''])[:3]; re.fullmatch('[0-6]+:[0-9]+', places + ':' + seeds) or die('a world wants its places and seeds: ' + w + ':1:1')
    rec = ME + '/games/planet/%s.world' % w if os.path.exists(ME + '/games/planet/%s.world' % w) else w; name = re.search(r'(?m)^name (\S+)', read(rec))[1] if rec.endswith('.world') else w; WORLDS.append({'name': name, 'title': TITLE.get(name, name.capitalize()), 'rec': rec, 'places': []})
    for p in places:
        for s in seeds: jobs.append((WORLDS[-1], int(s), int(p)))
def bake(j):
    w, s, p = j; d = '%s/%s-%d-%d' % (W, w['name'], s, p); key = key0 + (read(w['rec']) if w['rec'].endswith('.world') else '')
    if not os.path.exists(d + '/key') or read(d + '/key') != key or not os.path.exists(d + '.gz'): shutil.rmtree(d, ignore_errors=True); run(ME + '/planet', 'patch', '--world', w['rec'], '--seed', str(s), '--place', str(p), '--texture', '64', '-o', d); open(d + '.gz', 'wb').write(pack(d)); [os.remove(d + '/' + f) for f in os.listdir(d) if f.endswith('.glb')]; open(d + '/key', 'w').write(key)
    return json.load(open(d + '/patch.json'))
with ThreadPoolExecutor(3) as ex: made = list(ex.map(bake, jobs))
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT + '/worlds'); os.makedirs(OUT + '/ground')
for (w, s, p), j in zip(jobs, made): at = '%d-%d' % (s, p); w['ground'] = j['look']['ground'].split(); w['places'].append({'at': at, 'title': '%s, seed %d' % (j['place'].capitalize(), s)}); shutil.copy('%s/%s-%s.gz' % (W, w['name'], at), '%s/worlds/%s-%s.bin.gz' % (OUT, w['name'], at))
# ---- the ground: colour | height over normal and roughness | open sky, one JPEG a material ----
from PIL import Image
for n in sorted({g for w in WORLDS for g in w['ground']}):
    im = Image.new('RGB', (SIDE * 2, SIDE * 2))
    for k, f in enumerate(('.rgba', '.n.rgba')): b = open(DATA + '/ground/' + n + f, 'rb').read(); s = int((len(b) / 4) ** .5 + .5); r, g, l, h = (c.resize((SIDE, SIDE), Image.BOX) for c in Image.frombytes('RGBA', (s, s), b).split()); im.paste(Image.merge('RGB', (r, g, l)), (0, k * SIDE)); im.paste(Image.merge('RGB', (h, h, h)), (SIDE, k * SIDE))
    im.save('%s/ground/%s.jpg' % (OUT, n), quality=88, subsampling=0)
open(OUT + '/patch.wasm.gz', 'wb').write(gzip.compress(wasm, 9, mtime=0))
for f in ('engine/web/core.js', 'engine/web/gl.js', 'games/patch/page/page.js', 'games/patch/page/index.html'): open(OUT + '/' + os.path.basename(f), 'w').write(re.sub(r'(?m)^ *//.*\n', '', read(ME + '/' + f)))
h = hashlib.sha256(wasm); [h.update(open(d + '/' + f, 'rb').read()) for d, _, n in sorted(os.walk(OUT)) for f in sorted(n)]; V = h.hexdigest()[:8]; q = lambda x: json.dumps(x, separators=(',', ':'))
open(OUT + '/gen.js', 'w').write('export const PROGS = %s,\nPACK = {}, GRID = [1, 1], LAYERS = %d, V = %s,\nWORLDS = %s;\n' % (q(PR), LAYERS, q(V), q([{k: w[k] for k in ('name', 'title', 'ground', 'places')} for w in WORLDS])))
[put(f, re.sub(r"from '\./(\w+\.js)'", r"from './\1?%s'" % V, read(OUT + '/' + f))) for f in ('page.js', 'core.js', 'gl.js')]; page = read(OUT + '/index.html').replace('page.js"', 'page.js?%s"' % V); open(OUT + '/index.html', 'w').write(page)
open(OUT + '/README.txt', 'w').write('Worlds to walk in: a web page, all of it in this folder.\nTry it:      python3 -m http.server 8000     and open http://127.0.0.1:8000/\nGive it out: copy the folder to any web server (https for a phone; nothing runs on the server). Opened as a file it does not work.\nLinks:       index.html?world=winter&place=1-1   (place: seed-place, as in the lists)\nHands:       left thumb walks, right thumb looks; or W A S D, Shift, mouse. Needs WebGL2 (any phone since 2021: iOS 16.4, Android Chrome).\n')
for d, _, n in os.walk(OUT):
    for f in n:
        b = open(d + '/' + f, 'rb').read(); b = gzip.decompress(b) if f.endswith('.gz') else b; m = None if f.endswith('.jpg') else re.search(rb'/home/\w+|/Users/\w+|/root/|/tmp/', b)
        if m: die('private: %r in %s' % (b[max(0, m.start() - 30):m.end() + 30], f))
z = {d: sum(os.path.getsize(OUT + '/' + d + f) for f in os.listdir(OUT + '/' + d) if os.path.isfile(OUT + '/' + d + f)) for d in ('', 'worlds/', 'ground/')}; print('%s: %d places, %.1f MB (page %.0f kB, a place %.1f MB, a world\'s ground %.1f MB)' % (OUT, len(jobs), sum(z.values()) / 1e6, z[''] / 1e3, z['worlds/'] / len(jobs) / 1e6, z['ground/'] * 4 / len(os.listdir(OUT + '/ground')) / 1e6))
