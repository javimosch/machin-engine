#!/usr/bin/env python3
"""build-planet-web.py OUT: the planet and its worlds as a static page that draws on the visitor's processor: the renderer of planet-serve as wasm,
one copy for each core that is free, no server, no graphics card, no special headers. docs/PLANET-WEB.md.
Needs machin with zig for wasm and python3."""
import sys, os, re, json, gzip, shutil, subprocess, tempfile
ME = os.path.dirname(os.path.abspath(__file__)); sys.dont_write_bytecode = True; sys.path.insert(0, ME + '/tools/both'); import forweb
if len(sys.argv) != 2 or sys.argv[1].startswith('-'): sys.exit(__doc__)
OUT = os.path.abspath(sys.argv[1]); P = ME + '/games/planet/'; W = tempfile.mkdtemp()
def die(s): shutil.rmtree(W, ignore_errors=True); sys.exit('build-planet-web: ' + s)
if os.path.exists(OUT) and os.listdir(OUT) and not os.path.exists(OUT + '/planet.wasm.gz'): die(OUT + ' holds something else')
def once(name, s, a, b):
    if s.count(a) != 1: die('%s: "%s" is there %d times, not once' % (name, a[:60], s.count(a)))
    return s.replace(a, b)
def plain(s):          # a page has no threads: "go f(...)" becomes a call. Every round of work here is independent and only says that it is done
    s = re.sub(r'(?m)^(\s*)go (\w+\()', r'\1\2', s); s = s.replace(':= make(chan int)', ':= 0'); s = re.sub(r'(?m)^\s*(ch <- 1|chan_free\(\w+\))$', '', s)
    return re.sub(r':= <-ch2?\b', ':= 1', s)
def steer(s):          # of the server only what steers: the sessions, the worlds and the steps, nothing that talks to the net
    a, b, c = (s.index(x) for x in ('// a connection that never sends anything', '// move session state b by dt', '// the frame as PNG bytes'))
    return once('serve.src', s[:a] + s[b:c], '        if g_sv_st[k * 24 + 8] >= 0 { close(g_sv_st[k * 24 + 8]) }\n', '')
MORE = ['winter']      # records of games/planet behind the page's WORLD TYPE, after the program's own four (docs/WORLDS.md)
# a pool as large as the page asks for, a splat for each pixel, two numbers of looks for a splat instead of three (the third is the old chart's),
# one world at a time, no room for the trees of the old chart
SWAP = {'10_pool.src': [('func NB() (r) { r = 4096 }', 'var g_nb = []int{4096}\nfunc NB() (r) { r = g_nb[0] }'), ('g_c = make([]float, TOT() * 3)', 'g_c = make([]float, TOT() * 2)'), ('func TOT() (r) { r = NB() * 1024 + EXTRA() }', 'func TOT() (r) { r = NB() * 1024 + EXTRA() + wb_px[0] }')],
        '20_draw.src': [('V3{g_c[e * 3], g_c[e * 3 + 1], g_c[e * 3 + 2]}', 'V3{g_c[e * 2], g_c[e * 2 + 1], 0.0}'), ('func MAXR() (r) { r = 32768 }', 'func MAXR() (r) { r = 8192 }')],
        'trees.src': [('    g_c[b * 3] = c.x\n    g_c[b * 3 + 1] = c.y\n    g_c[b * 3 + 2] = c.z\n', '    g_c[b * 2] = c.x\n    g_c[b * 2 + 1] = c.y\n')],
        'worlds.src': [('func WSLOTS() (r) { r = 8 }', 'func WSLOTS() (r) { r = 1 }')], 'chart.src': [('func NTR() (r) { r = 3072 }', 'func NTR() (r) { r = 16 }')]}
SRC = [ME + '/engine/' + f for f in ('06_util.src', '10_png.src', '20_soft.src', '104_font.src', 'splat/00_base.src', 'splat/10_pool.src', 'splat/20_draw.src', 'splat/30_trace.src')] + [P + f + '.src' for f in ('planet', 'chart', 'cube', 'trees', 'sun', 'worlds_hooks', 'worlds', 'rivers', 'walk', 'real', 'earth', 'seats', 'serve', 'page/web')]
more = [open(P + f + '.world').read() for f in MORE]; names = [re.search(r'(?m)^name (\S+)$', t)[1] for t in more]
L = [W + '/00_more.src']; open(L[0], 'w').write('func WB_MORE() (r) { r = []string{%s} }\n' % ', '.join(json.dumps(t) for t in more))
for f in SRC:
    b = os.path.basename(f); s = open(f).read();
    for a in SWAP.get(b, []): s = once(b, s, *a)
    L.append('%s/%02d_%s' % (W, len(L), b)); open(L[-1], 'w').write(steer(s) if b == 'serve.src' else plain(s))
def run(*c):
    r = subprocess.run(c, capture_output=True, text=True)
    if r.returncode: die((r.stdout + r.stderr)[-3000:])
    return r.stdout
# machin writes the C; one function in it is replaced (page/noise.h), and the compiler is called as machin calls it, with more zeal
open(W + '/p.mfl', 'w').write(run('machin', 'encode', *L)); c = run('machin', 'build', W + '/p.mfl', '--target', 'wasm', '--emit-c')
zig = os.environ.get('ZIG') or shutil.which('zig') or die('zig is not there'); m = re.findall(r'(?m)^double mfl_vn_0\(double v_x, double v_y, double v_z\) \{$', c); len(m) == 1 or die('vn() is not where it was in what machin writes')
c = c.replace(m[0], open(P + 'page/noise.h').read() + m[0] + ' return pv_vn(v_x, v_y, v_z);'); 
# zig's malloc gives a large block up to twice its size. What is never given back (the main arena) gets pages of its own
a = '    mfl_blk* b = malloc(sizeof(mfl_blk) + sz);\n'; c = once('p.c', c, a, '    mfl_blk* b = sz > 200000 && mfl_arena_cur == &mfl_main_arena ? (mfl_blk*)(__builtin_wasm_memory_grow(0, (sizeof(mfl_blk) + sz + 65535) >> 16) << 16) : malloc(sizeof(mfl_blk) + sz);\n    if ((size_t)b == (size_t)-65536) b = 0;\n    if (!b) { fputs("out of memory\\n", stderr); abort(); }\n'); open(W + '/p.c', 'w').write(c)
run(zig, 'cc', '-target', 'wasm32-wasi', '-mexec-model=reactor', '-mcpu=generic+simd128+nontrapping_fptoint+bulk_memory+sign_ext', '-O3', '-fno-vectorize', '-fno-slp-vectorize', '-ffp-contract=off', '-fno-strict-aliasing', '-fwrapv', '-std=gnu11', '-w', '-Wl,-z,stack-size=1048576', '-o', W + '/p.wasm', W + '/p.c')
wasm = forweb.bare(open(W + '/p.wasm', 'rb').read())
os.makedirs(OUT, exist_ok=True); open(OUT + '/planet.wasm.gz', 'wb').write(gzip.compress(wasm, 9, mtime=0))
# the page is the one planet-serve sends, with other hands
h = open(P + 'web/phone.html').read(); h = once('phone.html', h, '<body>', '<body data-worlds="1" data-kinds="' + ','.join(['earth', 'dry', 'ice', 'jungle'] + names) + '">'); h = once('phone.html', h, '\nstreamLoop();\n', '\nLOCAL();\n'); h = once('phone.html', h, '<script>\n', '<script src="hand.js"></script>\n<script src="local.js"></script>\n<script>\n')
h = once('phone.html', h, '<div id="stick">', '<div id="slow">This draws on your processor, not on the graphics card: it can be slow on phones. <button id="bslow">OK</button></div>\n<div id="stick">'); h = once('phone.html', h, '<div class="b w wonly" id="borb">', '<div class="b w" id="bsize"></div><div class="b w" id="bcores"></div><div class="b w wonly" id="borb">')
h = once('phone.html', h, '</style>', '#slow{position:fixed;left:50%;top:max(40px,env(safe-area-inset-top));transform:translateX(-50%);z-index:8;max-width:min(92vw,560px);background:#000c;color:#fff;border-radius:8px;padding:6px 12px;text-align:center}#slow button{margin-left:8px;min-height:40px;min-width:52px;border-radius:8px;border:1px solid #fff8;background:#0000;color:#fff;font:inherit}\n</style>')
h = once('phone.html', h, '\nLOCAL();\n', "\ndocument.getElementById('bslow').onclick=function(){document.getElementById('slow').remove();};\nLOCAL();\n")
open(OUT + '/index.html', 'w').write(h)
for f in ('hand.js', 'local.js'): shutil.copy(P + 'page/' + f, OUT)
shutil.rmtree(W); print('%s: %d KB, program %d KB (%d packed)' % (OUT, sum(os.path.getsize(OUT + '/' + f) for f in os.listdir(OUT)) >> 10, len(wasm) >> 10, os.path.getsize(OUT + '/planet.wasm.gz') >> 10))
