// measure.mjs: runs on the machine that has the graphics card. Serves site/ on 127.0.0.1, opens it headless as a phone and
// times pictures. Reads job.json, writes one line "RESULT {json}". Started by run.mjs; see docs/PHONE-CHECK.md.
import { spawn } from 'child_process'; import http from 'http'; import crypto from 'crypto'; import fs from 'fs'; import os from 'os'; import path from 'path';
const J = JSON.parse(fs.readFileSync('job.json', 'utf8')), root = path.resolve('site', J.root), sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript', '.jpg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css' };
const srv = http.createServer((q, r) => { let p = decodeURIComponent(new URL(q.url, 'http://x').pathname).slice(1) || 'index.html'; if (p.endsWith('/')) p += 'index.html'; if (p == '_yard') { r.writeHead(200, { 'content-type': 'text/html' }); return r.end('<p>yard</p>'); }
  const f = path.resolve(root, path.normalize(p)); if (f != root && !f.startsWith(root + path.sep) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': TYPES[path.extname(f)] ?? 'application/octet-stream', 'cache-control': 'no-store' });
  // the hooks of the places file go to the end of the page's own module, where its private names can be reached
  if (path.basename(f) == J.module) return r.end(fs.readFileSync(f, 'utf8') + '\n;' + J.inject); fs.createReadStream(f).pipe(r); });
await new Promise((ok) => srv.listen(0, '127.0.0.1', ok)); const base = `http://127.0.0.1:${srv.address().port}/`;
const socket = (url) => new Promise((ok, no) => { const u = new URL(url), q = http.request({ host: u.hostname, port: u.port, path: u.pathname, headers: { Connection: 'Upgrade', Upgrade: 'websocket', 'Sec-WebSocket-Version': 13, 'Sec-WebSocket-Key': crypto.randomBytes(16).toString('base64') } }); q.on('error', no); q.on('upgrade', (r, s) => { let b = Buffer.alloc(0), parts = []; const o = { onmessage: null, send(t) { const d = Buffer.from(t), n = d.length, h = n < 126 ? Buffer.from([0x81, 128 | n]) : n < 65536 ? Buffer.from([0x81, 254, n >> 8, n & 255]) : (() => { const x = Buffer.alloc(10); x[0] = 0x81; x[1] = 255; x.writeUInt32BE(n, 6); return x; })(); s.write(Buffer.concat([h, Buffer.alloc(4), d])); } };
  s.on('data', (d) => { b = Buffer.concat([b, d]); for (;;) { if (b.length < 2) return; let n = b[1] & 127, at = 2; if (n == 126) { if (b.length < 4) return; n = b.readUInt16BE(2); at = 4; } else if (n == 127) { if (b.length < 10) return; n = b.readUInt32BE(6); at = 10; } if (b.length < at + n) return; const op = b[0] & 15, fin = b[0] & 128; if (op < 3) { parts.push(b.subarray(at, at + n)); if (fin) { const t = Buffer.concat(parts).toString(); parts = []; o.onmessage?.({ data: t }); } } b = b.subarray(at + n); } }); s.on('error', () => {}); ok(o); }); q.end(); });
const known = process.platform == 'win32'
  ? ['C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe', 'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe', 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe']
  : ['/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'];
const exe = J.browser || known.find((f) => fs.existsSync(f));
const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'phone-check-'));
let br = null;
const end = async (result) => { console.log('RESULT ' + JSON.stringify(result)); br?.kill(); await sleep(1500); try { fs.rmSync(prof, { recursive: true, force: true }); } catch {} process.exit(0); };
if (!exe || !fs.existsSync(exe)) await end({ error: 'no browser found; set "browser" in the config' });
br = spawn(exe, ['--headless=new', '--remote-debugging-port=0', '--user-data-dir=' + prof, '--no-first-run', '--no-default-browser-check', '--mute-audio', '--disable-sync', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--ignore-gpu-blocklist', ...(J.software ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : []), 'about:blank'], { stdio: 'ignore' });
br.on('error', () => {});
setTimeout(() => end({ error: 'out of time: use --only to cut the run into turns' }), J.timeout * 1000);
const logs = [];
try {
  const door = path.join(prof, 'DevToolsActivePort'); for (let i = 0; !(fs.existsSync(door) && fs.readFileSync(door, 'utf8').includes('\n')); i++) { if (i > 300) throw new Error('no browser'); await sleep(100); }
  const dp = +fs.readFileSync(door, 'utf8').split('\n')[0], tab = JSON.parse(await new Promise((ok, no) => http.get(`http://127.0.0.1:${dp}/json`, (r) => { let t = ''; r.on('data', (d) => (t += d)); r.on('end', () => ok(t)); }).on('error', no))).find((t) => t.type == 'page'), S = await socket(tab.webSocketDebuggerUrl); let id = 0; const wait = new Map();
  S.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id) { wait.get(d.id)?.(d); wait.delete(d.id); } else if (d.method == 'Runtime.exceptionThrown') logs.push(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text); };
  const send = (method, params = {}) => new Promise((ok, no) => { const i = ++id; wait.set(i, (d) => (d.error ? no(new Error(method + ': ' + d.error.message)) : ok(d.result))); S.send(JSON.stringify({ id: i, method, params })); });
  const ev = async (e) => { const r = await send('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text); return r.result.value; };
  const until = async (e, ms) => { const t = Date.now(); for (;;) { try { if (await ev(e)) return; } catch (x) { if (!/context|navigat/i.test(x.message)) throw x; } if (Date.now() - t > ms) throw new Error('waited in vain for ' + e); await sleep(100); } };
  await send('Runtime.enable'); await send('Page.enable');
  const N = J.software ? { warm: 2, timed: 4, queued: 0 } : { warm: 30, timed: 60, queued: 30 };
  const [width, height, dpr] = J.software ? [J.device[0], J.device[1], 1] : J.device;
  await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: dpr, mobile: true, screenOrientation: width > height ? { type: 'landscapePrimary', angle: 90 } : { type: 'portraitPrimary', angle: 0 } });
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  // the yardstick: 2048 x 1024 points of 512 multiply-adds on four numbers (8.6 thousand million operations a draw); also what waiting for the card costs by itself
  await send('Page.navigate', { url: base + '_yard' }); await until("document.body?.textContent=='yard'", 20000);
  const yard = () => J.software ? ev(`(() => { const g = document.createElement('canvas').getContext('webgl2'), x = g.getExtension('WEBGL_debug_renderer_info'); return { ms: 0, sync: 0, chip: x ? g.getParameter(x.UNMASKED_RENDERER_WEBGL) : '?' }; })()`) : ev(`(async () => { const c = window.__yc ??= Object.assign(document.createElement('canvas'), { width: 2048, height: 1024 }), g = c.getContext('webgl2', { antialias: false }), p = g.createProgram(), px = new Uint8Array(4);
    for (const [t, x] of [[g.VERTEX_SHADER, '#version 300 es\\nvoid main(){gl_Position=vec4(vec2(gl_VertexID&1,gl_VertexID>>1)*4.-1.,0,1);}'], [g.FRAGMENT_SHADER, '#version 300 es\\nprecision highp float;uniform float k;out vec4 o;void main(){vec4 v=vec4(gl_FragCoord.xy,1,2)*.001;for(int i=0;i<512;i++)v=v*k+.0001;o=fract(v);}']]) { const s = g.createShader(t); g.shaderSource(s, x); g.compileShader(s); g.attachShader(p, s); } g.linkProgram(p); g.useProgram(p);
    const med = (a) => a.sort((x, y) => x - y)[a.length >> 1], A = [], B = []; const one = (n) => { const t = performance.now(); for (let i = 0; i < n; i++) { g.uniform1f(g.getUniformLocation(p, 'k'), .999); g.drawArrays(g.TRIANGLES, 0, 3); } if (!n) g.clear(g.COLOR_BUFFER_BIT); g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); return performance.now() - t; };
    for (let i = 0; i < 40; i++) one(4); for (let i = 0; i < 40; i++) A.push(one(4)); for (let i = 0; i < 60; i++) B.push(one(0)); const sync = med(B), x = g.getExtension('WEBGL_debug_renderer_info');
    return { ms: (med(A) - sync) / 4, sync, chip: x ? g.getParameter(x.UNMASKED_RENDERER_WEBGL) : '?' }; })()`);
  const Y = await yard(); if (!J.software && /swiftshader|llvmpipe|basic render/i.test(Y.chip)) throw new Error('the browser draws without the graphics card: ' + Y.chip);
  const rows = [];
  for (const mode of ['smallest', 'own']) {
    await send('Page.navigate', { url: 'about:blank' }); const t0 = Date.now(); await send('Page.navigate', { url: base + (mode == 'smallest' ? J.query : '') }); await until(J.ready, 180000);
    const ready_s = (Date.now() - t0) / 1000;
    for (const P of J.places) { try {
      await ev(P.go); const m = await ev(`(async () => { const H = window.__phone, g = H.gl(), px = new Uint8Array(4), T = g.getExtension('EXT_disjoint_timer_query_webgl2'), wall = [], cpu = [], q = []; if (${mode == 'smallest'} && H.floor) H.floor(${J.floor ?? 1});
        const sync = () => g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); const fb = () => g.bindFramebuffer(g.FRAMEBUFFER, null);
        for (let i = 0; i < ${N.warm}; i++) { H.draw(); fb(); sync(); if (i % 10 == 9) await new Promise((r) => requestAnimationFrame(r)); }
        for (let i = 0; i < ${N.timed}; i++) { let a; if (T) { a = g.createQuery(); g.beginQuery(T.TIME_ELAPSED_EXT, a); } const t = performance.now(); H.draw(); const c = performance.now(); if (T) { g.endQuery(T.TIME_ELAPSED_EXT); q.push(a); } fb(); sync(); wall.push(performance.now() - t); cpu.push(c - t); if (i % 10 == 9) await new Promise((r) => setTimeout(r, 0)); }
        await new Promise((r) => setTimeout(r, 100)); const bad = T && g.getParameter(T.GPU_DISJOINT_EXT), card = bad ? [] : q.filter((a) => g.getQueryParameter(a, g.QUERY_RESULT_AVAILABLE)).map((a) => g.getQueryParameter(a, g.QUERY_RESULT) / 1e6).filter((v) => v > 0.001);
        // the picture queued behind a long job of known length: the card finds all of its work ready and never waits for our code. What the pair takes longer than the long job alone is the card's own work. ok: the same reading for two draws of the yardstick, whose time is known
        const f = g.createFramebuffer(), tx = g.createTexture(), p = g.createProgram(), P = (k) => g.getParameter(k), old = { f: P(g.FRAMEBUFFER_BINDING), t: P(g.TEXTURE_BINDING_2D) };
        for (const [t, x] of [[g.VERTEX_SHADER, '#version 300 es\\nvoid main(){gl_Position=vec4(vec2(gl_VertexID&1,gl_VertexID>>1)*4.-1.,0,1);}'], [g.FRAGMENT_SHADER, '#version 300 es\\nprecision highp float;uniform float k;out vec4 o;void main(){vec4 v=vec4(gl_FragCoord.xy,1,2)*.001;for(int i=0;i<512;i++)v=v*k+.0001;o=fract(v);}']]) { const s = g.createShader(t); g.shaderSource(s, x); g.compileShader(s); g.attachShader(p, s); } g.linkProgram(p); const loc = g.getUniformLocation(p, 'k');
        g.bindTexture(g.TEXTURE_2D, tx); g.texStorage2D(g.TEXTURE_2D, 1, g.RGBA8, 2048, 1024); g.bindFramebuffer(g.FRAMEBUFFER, f); g.framebufferTexture2D(g.FRAMEBUFFER, g.COLOR_ATTACHMENT0, g.TEXTURE_2D, tx, 0); g.bindTexture(g.TEXTURE_2D, old.t); g.bindFramebuffer(g.FRAMEBUFFER, old.f);
        const work = (n) => { const o = { p: P(g.CURRENT_PROGRAM), v: P(g.VERTEX_ARRAY_BINDING), f: P(g.DRAW_FRAMEBUFFER_BINDING), r: P(g.READ_FRAMEBUFFER_BINDING), w: P(g.VIEWPORT), m: P(g.COLOR_WRITEMASK) }, on = [g.BLEND, g.DEPTH_TEST, g.SCISSOR_TEST, g.CULL_FACE, g.STENCIL_TEST, g.RASTERIZER_DISCARD].filter((k) => g.isEnabled(k)); on.forEach((k) => g.disable(k));
          g.useProgram(p); g.bindVertexArray(null); g.bindFramebuffer(g.FRAMEBUFFER, f); g.viewport(0, 0, 2048, 1024); g.colorMask(true, true, true, true); g.uniform1f(loc, 0.999); for (let i = 0; i < n; i++) g.drawArrays(g.TRIANGLES, 0, 3); g.flush();
          on.forEach((k) => g.enable(k)); g.useProgram(o.p); g.bindVertexArray(o.v); g.bindFramebuffer(g.DRAW_FRAMEBUFFER, o.f); g.bindFramebuffer(g.READ_FRAMEBUFFER, o.r); g.viewport(...o.w); g.colorMask(...o.m); };
        const alone = [], both = [], known = [], run = (a, h) => { fb(); sync(); const t = performance.now(); work(12); h?.(); fb(); sync(); a.push(performance.now() - t); };
        for (let i = 0; i < ${N.queued}; i++) { run(alone); run(both, () => H.draw()); run(known, () => work(2)); if (i % 5 == 4) await new Promise((r) => setTimeout(r, 0)); } const mid = (a) => a.sort((x, y) => x - y)[a.length >> 1], queued = ${N.queued} ? mid(both) - mid(alone) : null, check = ${N.queued} ? (mid(known) - mid(alone)) / 2 : null;
        return { wall, cpu, card, queued, check, size: g.canvas.width + 'x' + g.canvas.height, tier: H.tier ? H.tier() : null }; })()`);
      const at = (a, f) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y); return +s[Math.min(s.length - 1, Math.floor(s.length * f))].toFixed(2); };
      const timer = m.card.length > N.timed / 2 && !J.software;
      rows.push({ place: P.name, mode, size: m.size, tier: m.tier, ready_s, here_ms: at(m.wall, 0.5), here_p90_ms: at(m.wall, 0.9), code_ms: at(m.cpu, 0.5), card_ms: timer ? at(m.card, 0.5) : null, card_p90_ms: timer ? at(m.card, 0.9) : null, queued_ms: m.queued == null ? null : +m.queued.toFixed(2), queued_check_ms: m.check == null ? null : +m.check.toFixed(2) });
    } catch (e) { rows.push({ place: P.name, mode, failed: e.message.split('\n')[0].slice(0, 160) }); } }
  }
  const after = await yard();
  await end({ chip: Y.chip, yard_before_ms: +Y.ms.toFixed(3), yard_after_ms: +after.ms.toFixed(3), sync_ms: +Y.sync.toFixed(3), rows, page_errors: logs.slice(0, 3).map((l) => String(l).slice(0, 200)) });
} catch (e) { await end({ error: e.message.split('\n')[0].slice(0, 200), page_errors: logs.slice(-3).map((l) => String(l).slice(0, 200)) }); }
