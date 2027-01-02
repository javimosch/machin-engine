// A world for a page. The parts that local.js (the visitor's page) and any page of your own share, and one call that does all of it with the graphics card:
//   var w = await WORLD({ kind: 1, seed: 7, go: 1, hour: 17, say: function (text, percent) {} })       docs/WEBGPU-SPLATS.md (i), splats/own.html
// The parts: WORLD.program(file) the compiled program; WORLD.copies(file, how many cores) makes copies of it; WORLD.tables(...) the lakes and rivers
var WORLD = (function () {
  // some servers unpack it on the way
  async function program(file) {
    var r = await fetch(file || 'planet.wasm.gz'); if (!r.ok) throw new Error((file || 'planet.wasm.gz') + ' is not there');
    var b = await r.blob(), h = new Uint8Array(await b.slice(0, 2).arrayBuffer());
    return WebAssembly.compile(await new Response(h[0] === 31 && h[1] === 139 ? b.stream().pipeThrough(new DecompressionStream('gzip')) : b).arrayBuffer());
  }
  // gives copy(hear): a copy of the program in a worker, called with what it is to do; what it says comes to hear. n = 0: in the page itself
  function copies(file, n) {
    return function (hear) {
      if (!n) { var h = Hand(hear); h.end = function () {}; return h; }
      var w = new Worker(file); w.onmessage = function (e) { hear(e.data); }; w.onerror = function (e) { hear({ error: e.message || 'a worker did not start' }); };
      var f = function (m) { w.postMessage(m, m.back ? m.put.map(function (x) { return x[2].buffer; }) : (m.ports || []).filter(Boolean)); }; f.end = function () { w.terminate(); }; return f;
    };
  }
  // lakes and rivers of a world, by up to six copies that are thrown away afterwards: they need much memory that the picture does not.
  // {np: how many ways the rivers have, out: the tables, for every copy that draws, bytes: the most memory it took}
  async function tables(mod, copy, n, kind, seed, tell) {
    var F = 65536, mk = [], hear = null, P; n = Math.max(1, Math.min(6, n)); P = Array.from({ length: n }, function (_, i) { return [0, 1, 2, 3, 4, 5].filter(function (f) { return f % n === i; }); }); tell = tell || function () {};
    var all = function (who, say) { return new Promise(function (ok, no) { var a = [], k = 0; hear = function (d) { if (d.error) { no(new Error(d.error)); return; } a[d.job === undefined ? d.ready : d.job] = d; if (++k === who.length) ok(a); }; who.forEach(function (h, i) { h(say(h, i)); }); }); };
    var calls = function (r, np) { return function (i) { return P[i].map(function (f) { return ['web_part', r, f, np]; }); }; }, others = function (a, i, pick) { var o = []; a.forEach(function (d, j) { if (j !== i) d.out.forEach(function (x) { if (!pick || pick.indexOf(x[0]) >= 0) o.push(x); }); }); return o; };
    try {
      for (var i = 0; i < n; i++) mk.push(copy(function (d) { hear(d); })); tell(0);
      await all(mk, function (h, i) { return { mod: mod, me: i, of: n, w: 0, h: 0, bricks: 0 }; });
      var a = await all(mk, function (h, i) { return { job: 1, call: [['web_maker', kind, seed]].concat(calls(0, 0)(i), calls(1, 0)(i)), get: [].concat.apply([], P[i].map(function (f) { return [[0, f * F * 5, F * 5], [1, f * F, F], [2, f * F, F], [6, f * F, F]]; })) }; });
      tell(35); var b = await all(mk, function (h, i) { return { job: 1, put: others(a, i, i ? [1, 6] : [0, 1, 2, 6]), call: calls(2, 0)(i), get: i ? P[i].map(function (f) { return [3, f * F * 8, F * 8]; }) : [] }; }), one = mk.slice(0, 1);
      tell(55); var np = (await all(one, function () { return { job: 1, put: others(b, 0), call: [['web_flood']] }; }))[0].r, c = n > 1 ? await all(one, function () { return { job: 1, get: [[7, 0, np], [8, 0, 6 * F]] }; }) : [];
      tell(60); var d = await all(mk, function (h, i) { return { job: 1, put: i ? c[0].out : [], call: calls(3, np)(i), get: i ? P[i].map(function (w) { return [20 + w, 0, Math.max(0, Math.ceil((np - w) / 6)) * 18]; }) : [] }; });
      mk.slice(1).forEach(function (h) { h.end(); });
      tell(95); var e = await all(one, function () { return { job: 1, put: others(d, 0), call: [['web_levels', np]], get: [[0, 0, 30 * F], [5, 0, 6 * F], [9, 0, np * 13]] }; });
      return { np: np, out: e[0].out, bytes: Math.max.apply(null, [b, d, e].map(function (l) { return l.reduce(function (t, x) { return t + x.bytes; }, 0); })) };
    } finally { mk.forEach(function (h) { h.end(); }); }
  }
  // the shape of a picture, width by height, as a function: 'canvas' as the canvas is on the screen now, or '16:9'; anything else 22:12
  function shape(v, c) { var p = String(v || '').split(':'), a = p[0] / p[1]; return v === 'canvas' ? function () { var r = c.getBoundingClientRect(); return r.width && r.height ? r.width / r.height : 22 / 12; } : function () { return a > 0 && a < Infinity ? a : 22 / 12; }; }
  // the one call. Ready when the whole first view is there. o, all of it optional: kind 1, seed 1; where: go 1 to 7 (the visitor's places), or spot, a question for world.spot, or at, a
  // place (metres from the middle of the planet); for these two the eye stands there 1.8 m over the ground and looks north (yaw: degrees to the east of it); hour;
  // workers, shape of the picture ('canvas', or '16:9'), fov (70: degrees along its longer side), wide (352) and high (192): how many points it has at scale 0.5, keep (bricks the card
  // has), look (your shader file), say(text, percent)
  async function open(o) {
    o = o || {}; if (!navigator.gpu) throw new Error('No WebGPU in this browser.');
    var small = matchMedia('(pointer: coarse)').matches || (navigator.deviceMemory || 4) <= 4, n = o.workers || Math.max(1, Math.min((navigator.hardwareConcurrency || 2) - 2, small ? 2 : 4)), say = o.say || function () {}, state = {}, hands = [], mod, copy = copies('splathand.js', n), w = { state: state }, kind = 1, seed = 1;
    var c = document.getElementById('c'); if (!c) { c = document.createElement('canvas'); c.id = 'c'; c.style.cssText = 'position:fixed;left:0;top:0;width:100vw;height:100vh'; document.body.prepend(c); }
    say('Loading the renderer', 0); mod = await program(o.file); w.card = SPLATS({ copy: copy, state: state, wide: o.wide || 352, high: o.high || 192, fov: o.fov, shape: shape(new URLSearchParams(location.search).get('shape') || o.shape || (o.wide && o.high ? o.wide + ':' + o.high : 'canvas'), c), keep: o.keep || (small ? 2048 : 3072), workers: n, mod: function () { return mod; }, look: o.look || '' }); await w.card.start(); w.world = window.world;
    // one picture, ms after the last one; words: what the visitor does ('&fw=100', as on the page of the planet), if he walks there at all
    w.picture = function (ms, words) { return w.card.picture('/i?fw=0&sd=0&up=0&yw=0&pt=0&run=0&fade=1&kind=' + kind + '&seed=' + seed + (words || ''), Math.max(1, Math.round(ms || 16))); };
    // pictures until nothing of this view is missing, no shadow is an old one, and the bricks between two levels of detail have come, if there is room for them
    w.settle = async function (words) { var r = await w.picture(1, words), most = Math.max(1, r.missing + r.late), i = 0, idle = 0; while ((r.missing || r.late || r.wish && idle < 30) && i++ < 3000) { say('Making the land', 80 + Math.round(20 * Math.max(0, 1 - (r.missing + r.late) / most))); await new Promise(function (ok) { setTimeout(ok, 8); }); r = await w.picture(1); idle = r.made ? 0 : idle + 1; } say('', 100); return r; };
    // another world, or another place in this one. Changes to the land and the hour are forgotten with the old world
    w.go = async function (p) {
      if (!hands.length || (p.kind || kind) !== kind || (p.seed === undefined ? seed : p.seed) !== seed) { kind = p.kind || kind; seed = p.seed === undefined ? seed : p.seed; hands.forEach(function (h) { h.end(); }); var t = await tables(mod, copy, n + 1, kind, seed, function (k) { say('Lakes and rivers', Math.round(k * 0.75)); }); hands = await w.card.open(kind, seed, t.np, t.out); w.world.eye = null; }
      var at = p.at, s = p.spot && await w.world.spot(p.spot); if (p.spot) { if (!s) throw new Error('This world has no such place.'); at = s.at; w.spot = s; }
      if (at) { var W = w.world, h = (await W.heights(at)).height[0], l = Math.hypot(at[0], at[1], at[2]), f = W.frame(at.map(function (v) { return v / l * (6371000 + h); })), a = (p.yaw || 0) * Math.PI / 180; W.eye = { at: f.put(0, 1.8, 0), ahead: f.turn([Math.sin(a), 0, Math.cos(a)]), up: f.up }; } else if (p.go) w.world.eye = null;
      if (p.hour !== undefined) { if (!at) await w.picture(1, p.go ? '&go=' + p.go : ''); await w.world.hour(p.hour, at); }
      return w.settle(!at && p.go && p.hour === undefined ? '&go=' + p.go : '');
    };
    w.end = function () { hands.forEach(function (h) { h.end(); }); hands = []; };
    kind = o.kind || 1; seed = o.seed === undefined ? 1 : o.seed; await w.go(o); return w;
  }
  open.program = program; open.copies = copies; open.tables = tables; open.shape = shape; return open;
})();
