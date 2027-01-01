// the page of planet-serve without a server: the picture comes from copies of the renderer on this machine (hand.js).
// ?workers=N (0: in the page itself), ?size=176|352|528 points across, ?bricks=N how many bricks are kept
var LOCAL = (function () {
  var q = new URLSearchParams(location.search), coarse = matchMedia('(pointer: coarse)').matches, cores = navigator.hardwareConcurrency || 2;
  var wide = [176, 352, 528].indexOf(+q.get('size')) >= 0 ? +q.get('size') : 352, high = { 176: 96, 352: 192, 528: 288 }[wide];
  var N = q.has('workers') ? Math.min(8, Math.max(0, parseInt(q.get('workers')) || 0)) : guess(), keep = +q.get('bricks') || { 176: 2048, 352: 3072, 528: 4096 }[wide];
  var S0 = { workers: N, w: wide, h: high, frames: 0, first: 0, whole: 0, brick: 0, log: [] }, hands = [], waiting = null, t0 = performance.now(), cuts = null, img = null, frameNo = 0, last = 0, brickMs = 8, missing = 0, program = null;
  // splats.js, when it is there, draws with the graphics card; ?card=0, or no WebGPU: the processor, as always
  var card = typeof SPLATS === 'function' && q.get('card') !== '0' ? SPLATS({ copy: copy, state: S0, wide: wide, high: high, keep: keep, workers: Math.max(1, N), mod: function () { return program; } }) : null;
  // how many copies by itself: one core is left to the page; a phone heats up and has little memory
  function guess() { var m = navigator.deviceMemory || 4; return Math.max(1, Math.min(cores - 1, m <= 2 ? 1 : coarse || m <= 4 ? 2 : 4)); }
  async function start() {
    cv.width = wide; cv.height = high; img = cx.createImageData(wide, high); say('Loading the renderer');
    var b = await (await fetch('planet.wasm.gz')).blob(), h = new Uint8Array(await b.slice(0, 2).arrayBuffer());
    var mod = await WebAssembly.compile(await (h[0] === 31 && h[1] === 139 ? new Response(b.stream().pipeThrough(new DecompressionStream('gzip'))) : new Response(b)).arrayBuffer());      // some servers unpack it on the way
    program = mod; if (card) try { await card.start(); } catch (e) { card = null; S0.nocard = String(e && e.message || e); console.error(e); }
  }
  // the copies that draw, with the tables of a world
  async function draw(kind, seed, np, tables) {
    if (card) { hands = await card.open(kind, seed, np, tables); return; }
    var n = Math.max(1, N), ports = Array.from({ length: n }, function () { return Array(n).fill(null); });
    for (var i = 0; i < n; i++) for (var j = i + 1; j < n; j++) { var c = new MessageChannel(); ports[i][j] = c.port1; ports[j][i] = c.port2; }
    hands = []; for (var i = 0; i < n; i++) hands.push(copy(function (d) { waiting(d); }));
    await all(hands, function (h, i) { return { mod: program, me: i, of: n, w: wide, h: high, bricks: keep, ports: ports[i] }; });
    await all(hands, function () { return { job: 1, call: [['web_world', kind, seed, np]] }; }); 
    // the tables go from copy to copy, they are 40 MB
    for (var i = 0; i < n; i++) tables = (await all([hands[i]], function () { return { job: 1, put: tables, back: 1 }; }))[i].out;
    cuts = Array.from({ length: n + 1 }, function (_, i) { return Math.round(high * i / n / 4) * 4; });
  }
  // a copy of the program, in a worker when there are workers
  function copy(hear) {
    if (!N) { var h = Hand(hear); h.end = function () {}; return h; }
    var w = new Worker(typeof SPLATS === 'function' ? 'splathand.js' : 'hand.js'); w.onmessage = function (e) { hear(e.data); }; w.onerror = function (e) { hear({ error: e.message || 'a worker did not start' }); };
    var f = function (m) { w.postMessage(m, m.back ? m.put.map(function (x) { return x[2].buffer; }) : (m.ports || []).filter(Boolean)); }; f.end = function () { w.terminate(); }; return f;
  }
  // a word to each of them, and all their answers, in their order
  function all(who, say) { return new Promise(function (ok, no) { var a = [], n = 0; waiting = function (d) { if (d.error) { no(new Error(d.error)); return; } a[d.job === undefined ? d.ready : d.job] = d; if (++n === who.length) ok(a); }; who.forEach(function (h, i) { h(say(h, i)); }); }); }
  // something to look at while the lakes and rivers are worked out: the same place without them, a small picture made larger, by one copy that ends
  // before they begin. All of its bricks at once: with a few missing, mountains hang in the air
  async function land(kind, seed) {
    say('Making the world: the land'); var w = 88, h = 48, one = [copy(function (d) { waiting(d); })], t = performance.now();
    await all(one, function () { return { mod: program, me: 0, of: 1, w: w, h: h, bricks: 1024, ports: [] }; }); await all(one, function () { return { job: 1, call: [['web_world', kind, seed, 0]] }; });
    var d = await new Promise(function (ok, no) { waiting = function (d) { d.error ? no(new Error(d.error)) : ok(d); }; one[0]({ n: 0, line: '/i?fade=0&kind=' + kind + '&seed=' + seed, ms: 50, budget: 0, cuts: [0, h] }); });
    one[0].end(); var c = document.createElement('canvas'); c.width = w; c.height = h; c.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(d.px), w, h), 0, 0); cx.drawImage(c, 0, 0, wide, high);
    S0.land = S0.land || performance.now() - t0; S0.landmb = Math.round(d.bytes / 1048576); S0.landed = [d.bricks, Math.round(performance.now() - t)];
  }
  // lakes and rivers of a world, by copies that are thrown away afterwards: they need much memory that the picture does not
  async function world(kind, seed, show) {
    var tell = function (k) { say('Making the world: lakes and rivers, ' + k + ' %'); };
    hands.forEach(function (h) { h.end(); }); hands = [];
    if (show && N) await land(kind, seed); tell(0);
    var t = performance.now(), n = Math.max(1, Math.min(6, N)), F = 65536, mk = [], P = Array.from({ length: n }, function (_, i) { return [0, 1, 2, 3, 4, 5].filter(function (f) { return f % n === i; }); });
    for (var i = 0; i < n; i++) mk.push(copy(function (d) { waiting(d); }));
    var calls = function (r, np) { return function (i) { return P[i].map(function (f) { return ['web_part', r, f, np]; }); }; }, others = function (a, i, pick) { var o = []; a.forEach(function (d, j) { if (j !== i) d.out.forEach(function (x) { if (!pick || pick.indexOf(x[0]) >= 0 || x[0] >= 20 && pick.indexOf(20) >= 0) o.push(x); }); }); return o; };
    await all(mk, function (h, i) { return { mod: program, me: i, of: n, w: 0, h: 0, bricks: 0 }; });
    var a = await all(mk, function (h, i) { return { job: 1, call: [['web_maker', kind, seed]].concat(calls(0, 0)(i), calls(1, 0)(i)), get: [].concat.apply([], P[i].map(function (f) { return [[0, f * F * 5, F * 5], [1, f * F, F], [2, f * F, F], [6, f * F, F]]; })) }; });
    tell(35); var b = await all(mk, function (h, i) { return { job: 1, put: others(a, i, i ? [1, 6] : [0, 1, 2, 6]), call: calls(2, 0)(i), get: i ? P[i].map(function (f) { return [3, f * F * 8, F * 8]; }) : [] }; }), one = mk.slice(0, 1);
    tell(55); var np = (await all(one, function () { return { job: 1, put: others(b, 0), call: [['web_flood']] }; }))[0].r, c = n > 1 ? await all(one, function () { return { job: 1, get: [[7, 0, np], [8, 0, 6 * F]] }; }) : [];
    tell(60); var d = await all(mk, function (h, i) { return { job: 1, put: i ? c[0].out : [], call: calls(3, np)(i), get: i ? P[i].map(function (w) { return [20 + w, 0, Math.max(0, Math.ceil((np - w) / 6)) * 18]; }) : [] }; });
    mk.slice(1).forEach(function (h) { h.end(); });
    tell(95); var e = await all(one, function () { return { job: 1, put: others(d, 0), call: [['web_levels', np]], get: [[0, 0, 30 * F], [5, 0, 6 * F], [9, 0, np * 13]] }; });
    one[0].end();
    S0.maker = Math.round(Math.max.apply(null, [b, d, e].map(function (l) { return l.reduce(function (t, x) { return t + x.bytes; }, 0); })) / 1048576); await draw(kind, seed, np, e[0].out); S0.world = performance.now() - t; missing = 1000;
  }
  // one picture: the same words to every copy, their rows put together. budget: how many bricks may be made for it (0: all that are missing)
  function picture(line, ms, budget) {
    if (card) return card.picture(line, ms, budget).then(function (r) { missing = r.missing; brickMs = r.brick || brickMs; if (!S0.first) S0.first = performance.now() - t0; if (!missing && !S0.whole) S0.whole = performance.now() - t0; S0.last = r; S0.frames++; return r; });
    return new Promise(function (ok, no) { var n = ++frameNo, parts = [], t = performance.now(); waiting = function (d) { if (d.error) { no(new Error(d.error)); return; } img.data.set(new Uint8ClampedArray(d.px), d.y0 * wide * 4); parts.push(d); if (parts.length < hands.length) return;
        cx.putImageData(img, 0, 0); parts.sort(function (a, b) { return a.me - b.me; }); even(parts); var made = 0, make = 0, mb = 0; parts.forEach(function (p) { made += p.made; make += p.t.make; mb += p.bytes / 1048576; }); if (made) { brickMs = brickMs * 0.7 + make / made * 0.3; S0.brick = brickMs; } missing = parts[0].missing;
        var r = { ms: performance.now() - t, info: parts[0].info, at: parts[0].at, bricks: parts[0].bricks, missing: missing, made: parts[0].new, mb: Math.round(mb), t: parts.map(function (p) { return p.t; }) }; S0.frames++; if (!S0.first) S0.first = performance.now() - t0; if (!missing && !S0.whole) S0.whole = performance.now() - t0; S0.last = r; ok(r); };
      hands.forEach(function (h) { h({ n: n, line: line, ms: ms, budget: budget, cuts: cuts }); }); });
  }
  // rows are cut anew so that every copy has as much to draw as the others
  function even(parts) { var n = parts.length; if (n < 2) return; var cost = []; parts.forEach(function (p) { for (var r = p.y0 / 4; r < p.y1 / 4; r++) cost.push(p.t.light / Math.max(1, (p.y1 - p.y0) / 4)); }); var all = cost.reduce(function (a, b) { return a + b; }, 0), run = 0, k = 1, c = [0]; cost.forEach(function (v, r) { run += v; while (k < n && run >= all * k / n) { c.push((r + 1) * 4); k++; } }); while (c.length <= n) c.push(high); c[n] = high;
    for (var i = 1; i < n; i++) c[i] = Math.min(high - 4 * (n - i), Math.max(c[i - 1] + 4, Math.round((cuts[i] + c[i]) / 8) * 4)); cuts = c; }
  function words() { kb(); var l = '/i?fw=' + S.fw + '&sd=' + S.sd + '&up=' + S.up + '&yw=' + S.yw + '&pt=' + S.pt + '&run=' + S.run + '&fade=' + S.fade + (S.go ? '&go=' + S.go : '') + wargs(); S.go = 0; S.yw = 0; S.pt = 0; return l; }
  function say(s) { hud.textContent = s; }
  async function run() {
    var was = ''; try { await start(); if (q.has('still')) { window.local.ready = true; return; }
      for (;;) { if (document.hidden) { await new Promise(function (r) { setTimeout(r, 300); }); last = 0; }
        var l = words(), w = W.kind + ' ' + W.seed; if (w !== was) { was = w; await world(W.kind, W.seed, true); last = 0; }
        // many bricks missing (a jump): longer pictures, so that the place is there sooner
        var now = performance.now(), ms = last ? now - last : 50, room = missing > 150 ? 250 : 40, budget = Math.max(hands.length, Math.floor(room * hands.length / brickMs)); last = now;
        var r = await picture(l, Math.round(ms), budget); info = r.info; shown(); var p = info.split('|');
        if (r.text) say(wtext(p) + 'height ' + p[0] + '\n' + r.text); else say(wtext(p) + 'height ' + p[0] + '\n' + Math.round(r.ms) + ' ms a picture, ' + r.mb + ' MB\n' + (N ? N + (N > 1 ? ' workers' : ' worker') : 'no workers') + ', ' + wide + ' x ' + high + '\n' + r.bricks + ' bricks' + (missing ? ', ' + missing + ' to come' : '') + '\n' + brickMs.toFixed(1) + ' ms to make one\nfirst ' + (S0.first / 1000).toFixed(1) + ' s' + (S0.whole ? ', whole ' + (S0.whole / 1000).toFixed(1) + ' s' : '') + (S0.nocard ? '\nno WebGPU here: drawn by the processor' : ''));
        await new Promise(function (r) { requestAnimationFrame(r); }); }
    } catch (e) { window.local.error = String(e && e.message || e); console.error(e); say('This page needs WebAssembly and about 600 MB of memory.\n' + window.local.error); }
  }
  window.local = { state: S0, picture: picture, world: world, size: function () { return [wide, high]; }, card: card };
  window.addEventListener('DOMContentLoaded', function () { var go = function (id, what, v, text) { var b = document.getElementById(id); b.innerHTML = text; b.addEventListener('click', function () { var u = new URL(location.href); u.searchParams.set(what, v); location.href = u; }); };
    var steps = [1, 2, 3, 4, 6, 8].filter(function (k) { return k <= Math.max(1, cores); }), i = steps.indexOf(Math.max(1, N)); if (typeof SPLATS === 'function') go('bcard', 'card', card ? 0 : 1, card ? 'DRAWN BY<br>CARD' : 'DRAWN BY<br>CPU'); if (card) { card.buttons(); document.getElementById('bsize').style.display = 'none'; } else ['blod', 'bscale', 'bcopy', 'bbench'].forEach(function (i) { var b = document.getElementById(i); if (b) b.style.display = 'none'; });
    go('bsize', 'size', wide === 176 ? 352 : 176, wide === 176 ? 'SHARP<br>PICTURE' : 'FAST<br>PICTURE'); go('bcores', 'workers', steps[(i + 1) % steps.length], 'CORES<br>' + Math.max(1, N)); });
  return run;
})();
