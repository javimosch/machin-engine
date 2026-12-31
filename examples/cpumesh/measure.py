#!/usr/bin/env python3
"""Opens a cpumesh page in headless Chrome and prints what it measured, as JSON lines.
usage: measure.py PAGE.html [--n 60] [--shot OUT.png] WxH:PEOPLE:WORKERS[:TRIANGLES[:MS]] ...
Each case: the median and 95 % picture time in ms (draw: the slowest worker; all: until the canvas has it) and the hash of the picture at MS (1000).
This is Chrome on this machine. A phone is slower: only a real one can tell by how much."""
import argparse, base64, fcntl, json, os, select, shutil, subprocess, sys, tempfile, time
a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
a.add_argument('page'); a.add_argument('cases', nargs='+'); a.add_argument('--n', type=int, default=60)
a.add_argument('--shot'); a.add_argument('--chrome', default=os.environ.get('CHROME', '')); a.add_argument('--limit', type=int, default=60)
o = a.parse_args()
chrome = o.chrome or next((p for p in map(shutil.which, ('google-chrome', 'chromium', 'chromium-browser')) if p), '')
if not chrome: print('no Chrome: set CHROME', file=sys.stderr); sys.exit(92)
cases = []
for c in o.cases:
    f = c.split(':'); w, h = f[0].split('x')
    cases.append(dict(w=int(w), h=int(h), people=int(f[1]), workers=int(f[2]), tri=int(f[3]) if len(f) > 3 else 0, ms=int(f[4]) if len(f) > 4 else 1000))
r3, w3 = os.pipe(); r4, w4 = os.pipe()      # Chrome reads its orders on 3 and answers on 4: no port, no server
def fds():
    a3, a4 = os.dup(r3), os.dup(w4); b3, b4 = fcntl.fcntl(a3, fcntl.F_DUPFD, 10), fcntl.fcntl(a4, fcntl.F_DUPFD, 10); os.dup2(b3, 3); os.dup2(b4, 4)
def fail(why): print(why, file=sys.stderr); sys.exit(105)
until = time.time() + o.limit; left = b''; num = 0
def ask(method, session=None, **params):
    global left, num
    num += 1; m = dict(id=num, method=method, params=params)
    if session: m['sessionId'] = session
    os.write(w3, json.dumps(m).encode() + b'\0')
    while True:
        while b'\0' not in left:
            if not select.select([r4], [], [], max(0, until - time.time()))[0]: fail('no answer in %d s' % o.limit)
            b = os.read(r4, 1 << 20)
            if not b: fail('Chrome has stopped')
            left += b
        line, left = left.split(b'\0', 1); d = json.loads(line)
        if d.get('id') == num:
            if 'error' in d: fail(d['error']['message'])
            return d['result']
def run(js):
    r = ask('Runtime.evaluate', sess, expression='(async()=>{%s})()' % js, awaitPromise=True, returnByValue=True)
    if 'exceptionDetails' in r: fail(r['exceptionDetails'].get('exception', {}).get('description', 'the page failed'))
    return r['result'].get('value')
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
    p = subprocess.Popen([chrome, '--headless=new', '--no-sandbox', '--disable-gpu', '--no-first-run', '--window-size=844,390', '--user-data-dir=' + t,
                          '--remote-debugging-pipe', 'about:blank'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, preexec_fn=fds, close_fds=False)
    os.close(r3); os.close(w4)
    try:
        tab = ask('Target.createTarget', url='about:blank')['targetId']
        sess = ask('Target.attachToTarget', targetId=tab, flatten=True)['sessionId']
        ask('Page.navigate', sess, url='file://' + os.path.abspath(o.page))
        run("while(!window.cpumesh?.ready){await new Promise(r=>setTimeout(r,50));if(performance.now()>15000)throw Error('not ready: '+document.getElementById('fps')?.textContent)}")
        for c in cases:
            d = run("const c=%s;await cpumesh.set(c);const s=await cpumesh.shot(c.ms),png=document.getElementById('view').toDataURL();await cpumesh.bench(20);"
                    "return{...c,triangles:s.triangles,hash:s.hash,...await cpumesh.bench(%d),png}" % (json.dumps(c), o.n))
            png = d.pop('png')
            if o.shot: open(o.shot, 'wb').write(base64.b64decode(png.split(',')[1]))
            print(json.dumps({k: round(v, 2) if isinstance(v, float) else v for k, v in d.items()}), flush=True)
    finally: p.terminate(); p.wait()
