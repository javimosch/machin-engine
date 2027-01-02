// the card's half of the page: bricks come from the workers as 16 bytes a splat and go into one large texture, a brick in a row; each picture is the
// planner's list of runs, less what cannot be seen (cull.js), as bunches of up to 64 splats from near to far, drawn with one or two calls
// (splats.wgsl). WebGPU in its compatibility mode: no storage buffers, no compute shaders. A brick is made with the shadows of its sun; when the sun has moved on
// by two degrees it is made again (the light is the card's work and follows at once).
// What a game adds (meshes, dust, plates, its own eye, places without plants) is in scene.js, its own code in the shader: hooks.wgsl, L.look
// ?scale=auto|0.5|0.75|1 points of the picture (1: 704 x 384)   ?lod=0|1|2 detail of the ground (0: as the processor draws it)
// ?cap=N most splats in a picture (0: no limit)   ?cull=0..3 what is left out: nothing, outside the picture, behind hills too, behind what the last picture showed too
// L: wide x high, how many points a picture has at scale 0.5; shape(): its width by its height now, wide by high without it
// For comparing: ?corners=0 all splats triangles cut to discs, 2 all with eight corners, 1 (default) only the large ones   ?pull=0 every splat an instance   ?hide=0 no test of each splat against the last picture   ?flat=1 no light   ?filter=painting the filter of scene.js   ?bench=1 all of it in one table
function SPLATS(L) {
  var q = new URLSearchParams(location.search), PR = 6371000, HEAD = 832, SLOT = 1537 * 16, TILE = 8, BUNCH = 32768, FLY = 2, LARGE = 3, opt = { corners: q.has('corners') ? +q.get('corners') : 1, pull: q.get('pull') !== '0', hide: q.get('hide') !== '0', flat: q.get('flat') === '1', part: 1, filter: null }, culls = q.has('cull') ? +q.get('cull') : 3, now = function () { return performance.now(); };
  var dev, ctx, pipes, show, plain, mod, lv, ls, lb, lt, format, big, view, own, none, things = null, gMet, edges = false, bunch, corners, loose, gView, gShow, gBig, gDim, ids, depth, back, soft, cv2, tiles, wider, dim = null, seen = null, before = null, flying = 0, landed = null, doneAt = 0, counts = null, spare = [], sights = 0, heads = [], makers = [], planner = null, got = [], asked = new Map(), world = 0, brick = 0, bytes = {}, lost = null, adapter = '', culler = CULL(PR), scene = null, W = 0, H = 0, base = Math.sqrt(L.wide * L.high / 264), code = '', ink = null, brush = null, gInk = null, inked = null;
  // ---- how much is drawn. set: what the visitor wants. Too slow: the ladder goes down a step, first the points, down to 352 x 192, then the detail
  var LOD = [1, 1, 0.75], REACH = [100, 50, 40], CAP = [0, 500000, 250000], LADDER = [[1, 1], [0.75, 1], [0.5, 1], [0.5, 0.85], [0.5, 0.7], [0.5, 0.55]], set = { lod: 1, scale: 'auto', cap: -1 }, step = 2, less = 0, calm = 0, pace = 0, wait = 0, refuse = 0, cardMs = 0;
  function choose(s) { if (s.cull !== undefined) culls = +s.cull; if (s.lod !== undefined) set.lod = Math.min(2, Math.max(0, Math.round(+s.lod) || 0)); if (s.scale !== undefined) set.scale = +s.scale > 0 ? Math.min(2, Math.max(0.25, +s.scale)) : 'auto'; if (s.cap !== undefined) set.cap = s.cap === null ? -1 : Math.max(0, +s.cap || 0); less = 0; step = 2; wait = 20; }
  choose({ lod: q.has('lod') ? q.get('lod') : 1, scale: q.get('scale') || 'auto', cap: q.get('cap') });
  var auto = function () { return set.scale === 'auto' && !q.has('still'); }, cap = function () { return set.cap >= 0 ? set.cap : CAP[set.lod]; };
  var detail = function () { return Math.max(4, Math.round(base * (+q.get('detail') || LOD[set.lod]) * (auto() ? LADDER[step][1] : 1)) - less); }, scale = function () { return auto() ? LADDER[step][0] : set.scale === 'auto' ? 1 : set.scale; };
  function steer(ms, splats, missing) {
    cardMs = cardMs ? cardMs * 0.85 + ms * 0.15 : ms; if (--wait > 0 || missing > 40 || trial) return; var k = detail(), c = cap();
    if (c && splats > c && k > 6) { less++; wait = 12; } else if (less && splats * (k + 1) * (k + 1) / k / k < c * 0.85) { less--; wait = 30; }
    if (!auto() || trial) return; refuse = Math.max(0, refuse - 1); calm = cardMs < 16 ? calm + 1 : 0;
    // up again only after a while of ease, and not soon after that step was too much
    if (cardMs > 30 && step < LADDER.length - 1) { step++; refuse = 600; cardMs = 0; wait = 15; } else if (calm > 60 && step > 0 && !refuse) { step--; calm = 0; cardMs = 0; wait = 15; }
  }
  // ---- the card
  // the shader: splats.wgsl, and behind it hooks.wgsl, of which every function that the program's own file (L.look) has too is left out
  async function shader() {
    var get = async function (f) { var r = await fetch(f); if (!r.ok) throw new Error(f + ' is not there'); return r.text(); }, t = await Promise.all([get('splats.wgsl'), get('hooks.wgsl'), L.look ? get(L.look) : '']); edges = /^fn at_edge\(/m.test(t[2]);
    return code = t[0] + t[1].split(/^(?=fn )/m).filter(function (f) { var n = /^fn (\w+)\(/.exec(f); return !n || !new RegExp('^fn ' + n[1] + '\\(', 'm').test(t[2]); }).join('') + t[2];
  }
  async function start() {
    var a = navigator.gpu && await navigator.gpu.requestAdapter({ featureLevel: 'compatibility', powerPreference: 'high-performance' });
    if (!a) throw new Error('No WebGPU in this browser.');
    dev = await a.requestDevice(); adapter = [a.info.vendor, a.info.architecture].join(' ').trim(); L.state.core = dev.features.has('core-features-and-limits'); L.state.adapter = adapter;
    dev.lost.then(function (i) { lost = 'The graphics card stopped: ' + i.message; }); dev.onuncapturederror = function (e) { if (!lost) { lost = e.error.message; console.error(lost); } };
    // phone.html has a 2D canvas; the card's own lies on it, and the fingers go through
    cv2 = document.createElement('canvas'); cv2.style.cssText = 'position:fixed;visibility:hidden'; cv2.id = 'card'; var c = document.getElementById('c'); c.after(cv2); var fit = function () { var r = c.getBoundingClientRect(); cv2.style.cssText = 'position:fixed;transform:none;margin:0;max-width:none;max-height:none;object-fit:fill;image-rendering:auto;pointer-events:none;left:' + r.left + 'px;top:' + r.top + 'px;width:' + r.width + 'px;height:' + r.height + 'px;visibility:' + cv2.style.visibility; }; fit(); addEventListener('resize', fit); if (typeof ResizeObserver === 'function') new ResizeObserver(fit).observe(c);
    ctx = cv2.getContext('webgpu'); format = navigator.gpu.getPreferredCanvasFormat(); ctx.configure({ device: dev, format: format, alphaMode: 'opaque' });
    mod = dev.createShaderModule({ code: await shader() }); var U = GPUBufferUsage, T = GPUTextureUsage, no = 'unfilterable-float';
    var lay = function (l) { return dev.createBindGroupLayout({ entries: l }); }, tex = function (b, v, t) { return { binding: b, visibility: v, texture: { sampleType: t } }; }, one = function (layouts, fs, f) { return dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: layouts }), vertex: { module: mod, entryPoint: 'full' }, fragment: { module: mod, entryPoint: fs, targets: [{ format: f }] } }); };
    lv = lay([{ binding: 0, visibility: 3, buffer: {} }, { binding: 1, visibility: 3, buffer: {} }]); ls = lay([tex(0, 2, 'uint'), tex(1, 2, 'uint'), tex(2, 2, 'float'), { binding: 3, visibility: 2, sampler: {} }, tex(5, 2, no), tex(9, 2, 'uint')]); lb = lay([tex(0, 1, 'uint'), tex(6, 1, no), tex(8, 1, 'uint')]); lt = lay([tex(7, 2, no)]);
    pipes = { eight: pipe(lb, 'eight', 'keep', ROW), whole: pipe(lb, 'disc', 'whole', ROW), faded: pipe(lb, 'disc', 'faded', ROW), tiny: pipe(lb, 'tiny', 'faded', []) };
    show = one([lv, ls], 'show', format); plain = one([lv, ls], 'flat_', format); tiles = one([lv, ls], 'furthest', 'r32float'); wider = one([lv, lt], 'wider', 'r32float'); for (var i = 0; i < 3; i++) spare.push(dev.createBuffer({ size: 1024 * 256, usage: U.MAP_READ | U.COPY_DST }));
    big = dev.createTexture({ size: [1537, L.keep], format: 'rgba32uint', usage: T.TEXTURE_BINDING | T.COPY_DST }); view = dev.createBuffer({ size: 736, usage: U.UNIFORM | U.COPY_DST }); own = dev.createBuffer({ size: 2048, usage: U.UNIFORM | U.COPY_DST }); none = dev.createTexture({ size: [1, 1], format: 'rgba32uint', usage: T.TEXTURE_BINDING }); bunch = dev.createBuffer({ size: BUNCH * 32, usage: U.VERTEX | U.COPY_DST }); loose = dev.createTexture({ size: [1024, BUNCH / 512], format: 'rgba32uint', usage: T.TEXTURE_BINDING | T.COPY_DST });
    var eight = new Uint16Array(64 * 18); for (var i = 0; i < 64; i++) eight.set([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6, 0, 6, 7].map(function (k) { return i * 8 + k; }), i * 18); corners = dev.createBuffer({ size: eight.byteLength, usage: U.INDEX | U.COPY_DST }); dev.queue.writeBuffer(corners, 0, eight);
    back = dev.createTexture({ size: [16, 9], format: 'rgba16float', usage: T.TEXTURE_BINDING | T.COPY_DST }); soft = dev.createSampler({ magFilter: 'linear', minFilter: 'linear' });
    gView = dev.createBindGroup({ layout: lv, entries: [{ binding: 0, resource: { buffer: view } }, { binding: 1, resource: { buffer: own } }] }); size(scale());
    if (typeof SCENE === 'function') scene = window.world = SCENE({ dev: dev, room: room, pipe: pipe, mod: mod, view: gView, format: format, blind: blind, ask: function (m) { return planner.land(news(m)); }, reshape: reshape, state: L.state, PR: PR });
  }
  // for a pipeline of the first pass: uniforms with an offset of their own for each call
  function room(n, binding) { return dev.createBindGroupLayout({ entries: [{ binding: binding || 0, visibility: 3, buffer: { hasDynamicOffset: true, minBindingSize: n } }] }); }
  var ROW = [{ arrayStride: 32, stepMode: 'instance', attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x4' }, { shaderLocation: 1, offset: 16, format: 'float32' }, { shaderLocation: 2, offset: 20, format: 'unorm16x2' }, { shaderLocation: 3, offset: 24, format: 'uint32x2' }] }];
  function pipe(layout, vs, fs, buffers, target, always) { return dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, layout] }), vertex: { module: mod, entryPoint: vs, buffers: buffers }, fragment: { module: mod, entryPoint: fs, targets: [target || { format: 'r32uint' }] }, primitive: { topology: always === 'over' ? 'triangle-strip' : 'triangle-list' }, depthStencil: always === 'over' ? undefined : { format: 'depth32float', depthWriteEnabled: !always, depthCompare: always ? 'always' : 'greater' } }); }
  // the last picture says nothing about the next one
  function blind() { before = null; culler.was(null); sights++; }
  // what the planner must be told first: the places without plants, when they have changed
  function news(m) { if (scene && planner.clear !== scene.cleared()) { planner.clear = scene.cleared(); m.clear = new Float64Array(planner.clear); } return m; }
  // the angle across the picture: L.fov or world.fov (70) degrees along its longer side
  function across() { var d = Math.min(120, Math.max(5, scene && scene.fov || L.fov || 70)); return W >= H ? d : 2 * Math.atan(Math.tan(d * Math.PI / 360) * W / H) * 180 / Math.PI; }
  // the picture's points: as many in every shape; the browser makes a smaller picture as large as the page wants it, smoothly
  function size(s) {
    var m = Math.max(8, Math.round(base * 2 * s)), a = Math.min(3, Math.max(1 / 3, L.shape && L.shape() || L.wide / L.high)), w = Math.min(2048, 2048 * a, Math.round(Math.sqrt(264 * m * m * a))), h = Math.round(w / a); w = Math.round(w); if (W === w && H === h) return; W = w; H = h; if (ids) { ids.destroy(); depth.destroy(); dim.destroy(); seen.destroy(); } if (things) things.destroy(); things = null; if (ink) ink.destroy(); ink = null; blind(); cv2.width = W; cv2.height = H; var T = GPUTextureUsage;
    ids = dev.createTexture({ size: [W, H], format: 'r32uint', usage: T.RENDER_ATTACHMENT | T.TEXTURE_BINDING }); depth = dev.createTexture({ size: [W, H], format: 'depth32float', usage: T.RENDER_ATTACHMENT | T.TEXTURE_BINDING });
    var small = { size: [Math.ceil(W / TILE), Math.ceil(H / TILE)], format: 'r32float', usage: T.RENDER_ATTACHMENT | T.TEXTURE_BINDING | T.COPY_SRC }; dim = dev.createTexture(small); seen = dev.createTexture(small);
    gShow = points(none);
    gBig = dev.createBindGroup({ layout: lb, entries: [{ binding: 0, resource: big.createView() }, { binding: 6, resource: seen.createView() }, { binding: 8, resource: loose.createView() }] }); gDim = dev.createBindGroup({ layout: lt, entries: [{ binding: 7, resource: dim.createView() }] });
  }
  // the filter (filter.wgsl), fetched when it is wanted for the first time; until it is there the picture is the usual one
  function painter() {
    if (brush) return brush.pipe; brush = { pipe: null }; var tex = function (b, t) { return { binding: b, visibility: 2, texture: { sampleType: t } }; }, no = 'unfilterable-float';
    fetch('filter.wgsl').then(function (r) { if (!r.ok) throw new Error('filter.wgsl is not there'); return r.text(); }).then(async function (t) {
      var m = dev.createShaderModule({ code: code + t }), l = dev.createBindGroupLayout({ entries: [tex(0, 'uint'), tex(1, 'uint'), tex(5, no), tex(9, 'uint'), tex(10, no), { binding: 11, visibility: 2, buffer: {} }] }); brush.layout = l; brush.own = dev.createBuffer({ size: 448, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
      brush.pipe = await dev.createRenderPipelineAsync({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, l] }), vertex: { module: m, entryPoint: 'full' }, fragment: { module: m, entryPoint: 'brush', targets: [{ format: format }] } }); }).catch(function (e) { lost = lost || String(e && e.message || e); }); return null;
  }
  // what the second pass reads. t: the picture of the meshes, made when there is one for the first time
  function points(t) { return dev.createBindGroup({ layout: ls, entries: [{ binding: 0, resource: big.createView() }, { binding: 1, resource: ids.createView() }, { binding: 2, resource: back.createView() }, { binding: 3, resource: soft }, { binding: 5, resource: depth.createView() }, { binding: 9, resource: t.createView() }] }); }
  // the workers of a world: one that plans, the others make bricks. All of them get its lakes and rivers
  async function open(kind, seed, np, tables) {
    world++; blind(); asked.clear(); got = []; heads = []; bytes = {}; makers = []; cv2.style.visibility = 'hidden'; if (scene) scene.away();
    var all = [], lands = new Map(), box = function () { var h = L.copy(function (d) { if (d.error) { lost = lost || d.error; if (h.ok) h.ok(d); return; } if (d.made) came(h, d); else if (d.land) { lands.get(d.land)(d); lands.delete(d.land); } else { var f = h.ok; h.ok = null; if (f) f(d); } }); h.ask = function (m) { return new Promise(function (ok, no) { h.ok = function (d) { if (d.error) no(new Error(d.error)); else ok(d); }; h(m); }); }; h.land = function (m) { return new Promise(function (ok) { m.land = ++h.n; lands.set(m.land, ok); h(m); }); }; h.n = 0; return h; };
    for (var i = 0; i <= L.workers; i++) all.push(box());
    await Promise.all(all.map(function (h) { return h.ask({ mod: L.mod(), me: 0, of: 1, w: 16, h: 16, bricks: 1, ports: [] }); }));
    planner = all[0]; makers = all.slice(1); planner.id = 0; makers.forEach(function (h, i) { h.id = i + 1; h.todo = 0; });
    await Promise.all(all.map(function (h, i) { return h.ask({ job: 1, call: [i ? ['web_rooms'] : ['web_planner', L.keep], ['web_world', kind, seed, np]] }); }));
    for (var i = 0; i < all.length; i++) tables = (await all[i].ask({ job: 1, put: tables, back: 1 })).out;
    return all;
  }
  // another land under the same world: all copies get the list, and every brick is made anew
  function reshape(a) { return alone(function () { return anew(a); }); }
  // a picture and a change of the land never at the same time
  var turn = null; async function alone(f) { while (turn) await turn; var done; turn = new Promise(function (ok) { done = ok; }); try { return await f(); } finally { turn = null; done(); } }
  async function anew(a) { world++; blind(); asked.clear(); got = []; heads = []; wants = []; makers.forEach(function (h) { h({ shape: a, keep: 0 }); }); await planner.ask({ shape: a, keep: L.keep }); }
  var rate = { n: 0, t: 0, now: 0 };
  function came(h, d) { h.todo--; bytes[h.id] = d.bytes; brick = brick ? brick * 0.95 + d.ms * 0.05 : d.ms; if (d.world !== world) return; rate.n++; got.push(d); feed(); }
  var wants = [], sun = 0;      // where the planner's sun stands: the workers make their bricks for it
  // two bricks on the way to each worker, so that none waits for the page
  function feed() { for (;;) { var h = makers.reduce(function (a, b) { return b.todo < a.todo ? b : a; }); if (h.todo >= 2) return; var w; do { w = wants.shift(); } while (w && asked.has(w.join())); if (!w) return; asked.set(w.join(), 1); h.todo++; h({ brick: w, world: world, sun: sun }); } }
  var BF = new Float32Array(BUNCH * 8), BU = new Uint32Array(BF.buffer), q0 = q.has('still'), paces = [], last = 0, missed = 1000;
  function picture(line, ms) { return alone(function () { return draw(line, ms); }); }
  async function draw(line, ms) {
    // after a jump all that has come; on the way a few at a time, so that no picture waits for the copying
    if (trial) line = trial.line(line); size(scale()); var t = now(), come = got.splice(0, missed > 150 ? got.length : 16), k = detail(); if (last && t - last < 5000) { paces.push(t - last); if (trial) trial.frame.push(t - last); if (paces.length > 90) paces.shift(); } last = t; var pw = Math.round(k * W / Math.sqrt(W * H / 264)), ph = Math.ceil(pw * H / W - 0.001); if (t - rate.t > 1000) { rate.now = rate.n * 1000 / (t - rate.t); rate.n = 0; rate.t = t; }
    var p = await planner.ask(news({ eye: scene && scene.look(), plan: [pw, ph, +q.get('reach') || REACH[set.lod], Math.round(across() * 1e6), W, H], line: line, ms: ms, got: come.map(function (d) { return d.made.concat(d.sun); }) })); if (lost) throw new Error(lost); bytes[0] = p.bytes; sun = p.sun; var t2 = now();
    come.forEach(function (d, i) { var s = p.slots[i], n = (d.b.byteLength - HEAD) / 16, f = new Float64Array(d.b, 0, 3), g = new Float32Array(d.b, 24, 2); heads[s] = { key: d.made, at: [f[0], f[1], f[2]], half: g[0], disc: g[1], g: new Float32Array(d.b.slice(64, HEAD)) }; if (n) { dev.queue.writeTexture({ texture: big, origin: [0, s] }, d.b, { offset: HEAD, bytesPerRow: n * 16 }, [n, 1]); dev.queue.writeTexture({ texture: big, origin: [1536, s] }, new Float32Array([f[0], f[1], f[2], g[0]]), { bytesPerRow: 16 }, [1, 1]); } asked.delete(d.made.join()); });
    var A = new Int32Array(p.asks), need = 0, late = []; wants = []; for (var i = 0; i < A.length; i += 4) { need += A[i + 3] & 1; (A[i + 3] > 1 ? late : wants).push([A[i], A[i + 1], A[i + 2]]); } missed = need;
    // a view may need more than there is room for: what is drawn is not thrown out for what is new, and the far ones stay coarse
    wants.length = Math.min(wants.length, Math.max(0, L.keep - p.bricks - 64 - asked.size)); wants = wants.concat(late); feed(); var t3 = now();
    // the card draws one picture while the next is made here; only a third one waits
    while (flying >= FLY && !lost) await new Promise(function (ok) { landed = ok; }); if (lost) throw new Error(lost); var t4 = now(), n = encode(p, pw), t5 = now();
    flying++; dev.queue.onSubmittedWorkDone().then(function () { var t = now(), ms = t - Math.max(t5, doneAt); doneAt = t; flying--; if (landed) { landed(); landed = null; } if (trial) trial.card.push(ms); steer(ms, n.splats, need); }, function () { flying--; if (landed) { landed(); landed = null; } });
    cv2.style.visibility = 'visible'; var mb = L.keep * SLOT; for (var b in bytes) mb += bytes[b];
    var s = { plan: t2 - t, copies: come.length, upload: t3 - t2, waits: t4 - t3, encode: t5 - t4, card: cardMs, runs: n.runs, draws: n.draws, bunches: n.bunches, splats: n.splats, layers: n.layers, planned: n.planned, cull: culler.stat(), wide: W, high: H, scale: scale(), detail: k / base, step: step, kept: p.bricks, missing: need, late: late.length, busy: makers.filter(function (h) { return h.todo; }).length, rate: rate.now, mb: Math.round(mb / 1048576), frame: 0, worst: 0 };
    if (paces.length) { s.frame = paces.reduce(function (a, b) { return a + b; }) / paces.length; s.worst = paces.slice().sort(function (a, b) { return a - b; })[Math.floor(paces.length * 0.95)]; } L.state.card = s; if (trial) trial.saw(s); L.state.info = p.info;
    return { ms: now() - t, info: p.info, at: p.at, bricks: p.bricks, missing: need, wish: A.length / 4 - need - late.length, late: late.length, made: come.length + got.length, mb: s.mb, brick: brick, t: s, text: text(s) };
  }
  function text(s) {
    var k = function (n) { return Math.round(n / 1000); };
    return s.frame.toFixed(0) + ' ms a picture, worst ' + s.worst.toFixed(0) + '\n' + k(s.splats) + ' thousand splats (' + k(s.planned) + '), ' + s.draws + ' calls\n' + s.layers.toFixed(1) + ' layers, ' + s.wide + ' x ' + s.high + (auto() ? ' auto' : '') + '\ndetail ' + set.lod + ' (' + s.detail.toFixed(2) + '), cap ' + (cap() ? k(cap()) : 'none') +
      '\ncard ' + s.card.toFixed(0) + ' ms, plan ' + s.plan.toFixed(0) + ', list ' + s.encode.toFixed(0) + ', waits ' + s.waits.toFixed(0) + '\n' + s.kept + ' bricks' + (s.missing ? ', ' + s.missing + ' to come' : '') + (s.late ? ', ' + s.late + ' with old shadows' : '') + ', ' + s.mb + ' MB\n' + s.busy + ' of ' + makers.length + ' workers, ' + s.rate.toFixed(0) + ' bricks/s\n' + adapter + (L.state.core ? '' : ', compatibility mode');
  }
  // the same in one line, to copy and send
  function report() { var s = L.state.card, p = (L.state.info || '').split('|'); return s ? 'splats v4 | ' + (1000 / Math.max(s.frame, 1)).toFixed(1) + ' fps | ' + [p[4], '#' + p[5], p[6], p[0]].join(' ') + ' | lod ' + set.lod + ' scale ' + set.scale + ' cap ' + cap() + (opt.pull ? opt.corners === 1 ? '' : ' corners ' + opt.corners : ' pull 0') + (opt.hide ? '' : ' hide 0') + (opt.flat ? ' flat' : '') + ' cull ' + culls + ' | ' + text(s).replace(/\n/g, ' | ') + ' | screen ' + innerWidth + ' x ' + innerHeight + ' x ' + devicePixelRatio : 'nothing drawn yet'; }
  function encode(p, pw) {
    var C = new Float64Array(p.cam, 0, 3), F = new Float32Array(p.cam), U = new Float32Array(184), R = new Int32Array(p.runs), Q = new Float32Array(p.runs), runs = [], splats = 0, planned = 0, area = 0, calls = [], lastCall = null; if (scene) scene.keep(C, U, 52);
    for (var a = 0; a < 3; a++) for (var b = 0; b < 3; b++) U[a * 4 + b] = F[8 + a * 3 + b];
    U[3] = F[17]; U[7] = F[18]; U[11] = W / 2 / F[17]; U[12] = W; U[13] = H; U[14] = Math.min(4, Math.max(1, Math.ceil(W / pw - 0.01))); for (var i = 0; i < 18; i++) U[16 + i] = F[24 + i];
    // the last picture's eye. He has moved: what is near has shifted against what is behind it, so look further around
    var cam = { fwd: F.subarray(8, 11), rgt: F.subarray(11, 14), up: F.subarray(14, 17), th: F[17], tv: F[18], zen: F.subarray(26, 29), h: F[24], pos: C }, was = before, move = was ? Math.hypot(C[0] - was.pos[0], C[1] - was.pos[1], C[2] - was.pos[2]) : 0, wide = 1 + Math.ceil(move * U[11] / Math.max(2, F[24] - 20000) / TILE);
    U[15] = 1; if (was && opt.hide && culls > 2 && wide <= 5 && was.th === cam.th && was.tv === cam.tv) { U[15] = wide; U.set([C[0] - was.pos[0], C[1] - was.pos[1], C[2] - was.pos[2], 1], 36); U.set(was.fwd, 40); U.set(was.rgt, 44); U.set(was.up, 48); }
    U[43] = scene ? scene.count() : 0;
    before = { pos: Array.from(C), fwd: Array.from(cam.fwd), rgt: Array.from(cam.rgt), up: Array.from(cam.up), th: cam.th, tv: cam.tv };
    for (var i = 0; i < R.length; i += 4) { var h = heads[R[i]]; if (h) runs.push({ h: h, slot: R[i], plant: R[i + 1], lo: Q[i + 2], hi: Q[i + 3], o: [h.at[0] - C[0], h.at[1] - C[1], h.at[2] - C[2]] }); }
    // what stays, from near to far; groups that follow each other in the same brick go together
    var see = function (r, g, d) { var G = r.h.g, a = g * 24, first = G[a + 20], n = G[a + 21], z = Math.max(d, 0.5); if (!n) return; var large = !(edges && r.plant) && (opt.corners === 2 || opt.corners === 1 && Math.sqrt(G[a + 22] / n) * U[11] / z > LARGE); if (opt.part < 1) n = Math.ceil(n * opt.part);
      splats += n; area += Math.min(W * H, Math.max(n, 3.14159 * G[a + 22] * opt.part * (U[11] / z) * (U[11] / z))) * (Math.min(1, r.hi) - Math.max(0, r.lo)); if (lastCall && lastCall.r === r && lastCall.first + lastCall.n === first && lastCall.large === large) lastCall.n += n; else calls.push(lastCall = { r: r, first: first, n: n, large: large }); };
    runs.forEach(function (r) { for (var g = r.plant ? 4 : 0, e = g + 4; g < e; g++) planned += r.h.g[g * 24 + 21]; });
    culler.trust(culls > 2); if (culls) culler.cull(runs, cam, culls > 1, see); else runs.sort(function (a, b) { return Math.hypot.apply(0, a.o) - Math.hypot.apply(0, b.o); }).forEach(function (r) { for (var g = r.plant ? 4 : 0, e = g + 4; g < e; g++) see(r, g, Math.hypot.apply(0, r.o)); });
    // bunches of 64: first the large splats, then the small ones (triangles cut to discs: fewer corners), then those that are cut by the pattern between two levels
    var n = 0, ends = []; for (var pass = 0; pass < 3; pass++) { for (var i = 0; i < calls.length; i++) { var c = calls[i], r = c.r, near = scene && r.plant ? scene.near(r.o, r.h.half * 1.74 + r.h.disc) : 0; if ((r.lo > 0 || r.hi < 1 ? 2 : c.large ? 0 : 1) !== pass) continue; for (var j = 0; j < c.n && n < BUNCH; j += 64, n++) { var q = n * 8; BF[q] = r.o[0]; BF[q + 1] = r.o[1]; BF[q + 2] = r.o[2]; BF[q + 3] = r.h.half; BF[q + 4] = r.h.disc; BU[q + 5] = (Math.round(Math.max(0, r.lo) * 65535) | Math.round(Math.min(1, r.hi) * 65535) << 16) >>> 0; BU[q + 6] = (r.slot << 11 | c.first + j) >>> 0; BU[q + 7] = Math.min(64, c.n - j) | near << 8; } } ends.push(n); }
    dev.queue.writeBuffer(view, 0, U); if (n) { if (opt.pull) dev.queue.writeBuffer(bunch, 0, BF, 0, n * 8); else dev.queue.writeTexture({ texture: loose }, BF, { bytesPerRow: 16384 }, [1024, Math.ceil(n / 512)]); } dev.queue.writeTexture({ texture: back }, half(new Float32Array(p.back)), { bytesPerRow: 128 }, [16, 9]); if (scene) { scene.before(cam); dev.queue.writeBuffer(own, 0, scene.own, 0, 512); }
    var en = dev.createCommandEncoder(), draws = 0, splat = function (g, P) { var go = function (w, from, n) { if (!n) return; draws++; g.setPipeline(P[w]); g.setBindGroup(1, gBig); if (w === 'tiny') { g.draw(3, n * 64); return; } g.setVertexBuffer(0, bunch, from * 32, n * 32); if (w === 'eight') { g.setIndexBuffer(corners, 'uint16'); g.drawIndexed(1152, n); } else g.draw(192, n); }; if (!opt.pull) go('tiny', 0, n); else { go('eight', 0, ends[0]); go('whole', ends[0], ends[1] - ends[0]); go('faded', ends[1], n - ends[1]); } };
    if (counts) counts.go(en, splat); draws = 0;
    // meshes first, into a picture of their own, then the splats with the same depth
    var first = function (to, load) { var g = en.beginRenderPass({ colorAttachments: [{ view: to.createView(), loadOp: 'clear', storeOp: 'store', clearValue: [0, 0, 0, 0] }], depthStencilAttachment: { view: depth.createView(), depthLoadOp: load, depthStoreOp: 'store', depthClearValue: 0 } }); g.setBindGroup(0, gView); return g; }, met = scene && scene.any(), group = gShow, g;
    if (met) { if (!things) { things = dev.createTexture({ size: [W, H], format: 'rgba32uint', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING }); gMet = points(things); } group = gMet; g = first(things, 'clear'); scene.draw(g); g.end(); }
    g = first(ids, met ? 'load' : 'clear'); splat(g, pipes); g.end();
    // with a filter: the light into a picture of its own, the filter from there onto the page, soft plates on top of it
    var want = scene && opt.filter !== false && scene.painted(C, opt.filter), over = scene && scene.plates(depth), P = want && painter(), t = met ? things : none;
    if (P) { if (!ink) { ink = dev.createTexture({ size: [W, H], format: format, usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING }); gInk = null; } if (!gInk || inked !== t) { inked = t; gInk = dev.createBindGroup({ layout: brush.layout, entries: [{ binding: 0, resource: big.createView() }, { binding: 1, resource: ids.createView() }, { binding: 5, resource: depth.createView() }, { binding: 9, resource: t.createView() }, { binding: 10, resource: ink.createView() }, { binding: 11, resource: { buffer: brush.own } }] }); }
      dev.queue.writeBuffer(brush.own, 0, want); full(en, ink, opt.flat ? plain : show, group); full(en, ctx.getCurrentTexture(), P, gInk, over); } else full(en, ctx.getCurrentTexture(), opt.flat ? plain : show, group, over);
    L.state.filter = !!P;
    full(en, dim, tiles, group); full(en, seen, wider, gDim);
    var read = F[24] < 30000 && spare.pop(); if (read) en.copyTextureToBuffer({ texture: dim }, { buffer: read, bytesPerRow: 1024 }, [dim.width, dim.height]); else if (F[24] >= 30000) culler.was(null); dev.queue.submit([en.finish()]); if (counts) counts.hear(); if (read) hear(read, before);
    if (q0) { var o = document.getElementById('c'); o.width = W; o.height = H; o.getContext('2d').drawImage(cv2, 0, 0); }        // for tests: the picture can only be read now
    return { runs: runs.length, draws: draws, bunches: n, splats: splats, planned: planned, layers: area / W / H };
  }
  function full(en, to, p, group, more) { var g = en.beginRenderPass({ colorAttachments: [{ view: to.createView(), loadOp: 'clear', storeOp: 'store' }] }); g.setPipeline(p); g.setBindGroup(0, gView); g.setBindGroup(1, group); g.draw(3); if (more) more(g); g.end(); }
  // the true layers of the next picture: all points the splats have, and those that pass the test of the depth in this order. {sent, passed}, a point of the picture
  function layers() {
    return new Promise(function (ok) {
      var T = GPUTextureUsage, row = Math.ceil(W * 4 / 256) * 256, w = W, h = H, sets = [true, false].map(function (always) { var t = { format: 'rgba8unorm', blend: { color: { srcFactor: 'one', dstFactor: 'one' }, alpha: { srcFactor: 'one', dstFactor: 'one' } } }; return { P: { eight: pipe(lb, 'eight', 'one_', ROW, t, always), whole: pipe(lb, 'disc', 'one_disc', ROW, t, always), faded: pipe(lb, 'disc', 'one_disc', ROW, t, always), tiny: pipe(lb, 'tiny', 'one_disc', [], t, always) }, to: dev.createTexture({ size: [w, h], format: 'rgba8unorm', usage: T.RENDER_ATTACHMENT | T.COPY_SRC }), b: dev.createBuffer({ size: row * h, usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST }) }; }), deep = dev.createTexture({ size: [w, h], format: 'depth32float', usage: T.RENDER_ATTACHMENT });
      counts = { go: function (en, splat) { sets.forEach(function (s) { var g = en.beginRenderPass({ colorAttachments: [{ view: s.to.createView(), loadOp: 'clear', storeOp: 'store', clearValue: [0, 0, 0, 0] }], depthStencilAttachment: { view: deep.createView(), depthLoadOp: 'clear', depthStoreOp: 'discard', depthClearValue: 0 } }); g.setBindGroup(0, gView); splat(g, s.P); g.end(); en.copyTextureToBuffer({ texture: s.to }, { buffer: s.b, bytesPerRow: row }, [w, h]); }); },
        hear: function () { counts = null; Promise.all(sets.map(function (s) { return s.b.mapAsync(GPUMapMode.READ).then(function () { var a = new Uint8Array(s.b.getMappedRange()), sum = 0; for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) sum += a[y * row + x * 4]; s.b.destroy(); s.to.destroy(); return sum / w / h; }); })).then(function (r) { deep.destroy(); ok({ sent: r[0], passed: r[1] }); }, function () { ok({ sent: 0, passed: 0 }); }); } };
    });
  }
  // how far one sees in every part of this picture, for the culling of the next ones
  function hear(b, cam) { var o = { cam: cam, w: W, h: H, cols: dim.width, rows: dim.height, row: 256 }, mine = sights; b.mapAsync(GPUMapMode.READ).then(function () { o.far = new Float32Array(b.getMappedRange().slice(0)); b.unmap(); spare.push(b); if (mine === sights) culler.was(o); }, function () {}); }
  // numbers of 16 bits, for a texture every card can smooth (the values are 0 to 2)
  function half(f) { var o = new Uint16Array(f.length); for (var i = 0; i < f.length; i++) { var v = f[i]; if (v < 6.2e-5) continue; var e = Math.floor(Math.log2(v)), m = Math.round((v / Math.pow(2, e) - 1) * 1024); if (m === 1024) { m = 0; e++; } o[i] = (e + 15) << 10 | m; } return o; }
  // ---- one button: the same view in every way of drawing it, about 4 seconds each, as one table to copy. It looks from where the visitor stands
  var trial = null, WAYS = [['default', {}], ['flat (no light)', { flat: true }], ['half the splats', { part: 0.5 }], ['points x4', { scale: 1 }], ['all discs', { corners: 0 }], ['all corners', { corners: 2 }], ['instances', { pull: false }], ['splats not tested', { hide: false }], ['hidden ones too', { hide: false, cull: 1 }], ['painting', { filter: 'painting' }], ['default again', {}], ['lod 2', { lod: 2 }], ['walking', { walk: true }]];
  async function bench(tell, secs) {
    if (trial) return null; var keep = [Object.assign({}, opt), Object.assign({}, set), culls], out = [], rest = function (ms) { return new Promise(function (ok) { setTimeout(ok, ms); }); }, mean = function (a) { return a.length ? a.reduce(function (x, y) { return x + y; }, 0) / a.length : 0; }, mid = function (a) { return a.length ? a.slice().sort(function (x, y) { return x - y; })[a.length >> 1] : 0; }, now_ = null, n = 0, still = 0, walk = false;
    var clear = function () { trial.frame = []; trial.card = []; trial.list = []; trial.waits = []; }; secs = secs || 3.5;
    trial = { line: function (l) { l = l.replace(/([?&])(fw|sd|up|yw|pt)=-?\d+/g, '$1$2=0').replace(/&go=\d+/, ''); return walk ? l.replace('fw=0', 'fw=100').replace('yw=0', 'yw=40') : l; }, saw: function (s) { now_ = s; n++; still = s.missing || s.copies || s.busy ? 0 : still + 1; trial.list.push(s.encode); trial.waits.push(s.waits); } }; clear();
    try {
      for (var i = 0; i < WAYS.length && !lost; i++) { var w = WAYS[i][1]; tell('BENCH ' + (i + 1) + ' of ' + WAYS.length + ': ' + WAYS[i][0]);
        Object.assign(opt, { corners: 1, pull: true, hide: true, flat: false, part: 1, filter: false }); ['corners', 'pull', 'hide', 'flat', 'part', 'filter'].forEach(function (k) { if (w[k] !== undefined) opt[k] = w[k]; }); choose({ lod: w.lod === undefined ? 1 : w.lod, scale: w.scale || 0.5, cap: 0, cull: w.cull === undefined ? 3 : w.cull }); walk = !!w.walk;
        // until no more bricks come, then some pictures to settle
        still = 0; for (var t = now(), m = n; now() - t < 20000 && (n < m + 4 || !walk && still < 8); ) await rest(50); m = n; for (t = now(); now() - t < 500 || n < m + 4; ) await rest(50);
        clear(); m = n; for (t = now(); now() - t < secs * 1000 || n < m + 4; ) await rest(50); var a = { way: WAYS[i][0], ms: mean(trial.frame), card: mid(trial.card), list: mid(trial.list), waits: mid(trial.waits), splats: now_.splats, draws: now_.draws, wide: now_.wide, high: now_.high, missing: now_.missing }, l = await layers(); a.sent = l.sent; a.passed = l.passed; out.push(a); }
    } finally { trial = null; Object.assign(opt, keep[0]); choose({ lod: keep[1].lod, scale: keep[1].scale, cap: keep[1].cap < 0 ? null : keep[1].cap, cull: keep[2] }); paces = []; }
    var p = (L.state.info || '').split('|'), pad = function (v, k) { v = String(v); return k < 0 ? v.padEnd(-k) : v.padStart(k); }; L.state.bench = out;
    return 'splats v4 bench | ' + [p[4], '#' + p[5], p[6], p[0]].join(' ') + ' | ' + adapter + (L.state.core ? '' : ', compatibility mode') + ' | screen ' + innerWidth + ' x ' + innerHeight + ' x ' + devicePixelRatio + '\n' + pad('way', -19) + '  fps   ms card list wait layers pass thousand calls points\n' + out.map(function (a) { return pad(a.way, -19) + pad((1000 / Math.max(a.ms, 1)).toFixed(1), 5) + pad(a.ms.toFixed(0), 5) + pad(a.card.toFixed(0), 5) + pad(a.list.toFixed(0), 5) + pad(a.waits.toFixed(0), 5) + pad(a.sent.toFixed(1), 7) + pad(a.passed.toFixed(1), 5) + pad(Math.round(a.splats / 1000), 9) + pad(a.draws, 6) + ' ' + a.wide + 'x' + a.high + (a.missing ? ' (' + a.missing + ' bricks missing)' : ''); }).join('\n');
  }
  function sheet() {
    var d = document.getElementById('bench'); if (d) { if (trial) return; d.remove(); } d = document.createElement('div'); d.id = 'bench'; d.style.cssText = 'position:fixed;left:50%;top:8px;transform:translateX(-50%);z-index:20;max-width:96vw;background:#000d;color:#fff;border-radius:8px;padding:8px 12px;font:11px monospace'; var pre = document.createElement('pre'), put = function (name, f) { var b = document.createElement('button'); b.textContent = name; b.style.cssText = 'min-height:44px;min-width:90px;margin:4px 8px 0 0;font:inherit'; b.addEventListener('click', function () { f(b); }); d.appendChild(b); };
    pre.style.cssText = 'margin:0;overflow:auto;max-height:70vh;user-select:text;-webkit-user-select:text'; d.appendChild(pre); document.body.appendChild(d);
    bench(function (s) { pre.textContent = s + '\nplease wait, about a minute'; }, +q.get('secs')).then(function (s) { pre.textContent = s; put('COPY TABLE', function (b) { give(s, b, 'COPY TABLE'); }); put('CLOSE', function () { d.remove(); }); }, function (e) { pre.textContent = String(e); put('CLOSE', function () { d.remove(); }); });
  }
  function give(s, b, said) { var by = function () { prompt('Copy this:', s); }; if (navigator.clipboard) navigator.clipboard.writeText(s).then(function () { b.innerHTML = 'COPIED'; setTimeout(function () { b.innerHTML = said; }, 1500); }, by); else by(); }
  // buttons that change it while it runs; the address keeps what was chosen
  function buttons() {
    var names = ['FULL', 'LIGHT', 'LIGHTER'], scales = ['auto', 1, 0.75, 0.5], put = function (id, text, f) { var b = document.getElementById(id); if (!b) return; b.innerHTML = text(); b.addEventListener('click', function () { f(b); if (id !== 'bcopy') b.innerHTML = text(); var u = new URL(location.href); u.searchParams.set('lod', set.lod); u.searchParams.set('scale', set.scale); history.replaceState(null, '', u); paces = []; }); };
    put('blod', function () { return 'DETAIL<br>' + names[set.lod]; }, function () { choose({ lod: (set.lod + 1) % 3 }); }); put('bscale', function () { return 'POINTS<br>' + String(set.scale).toUpperCase(); }, function () { choose({ scale: scales[(scales.indexOf(set.scale) + 1) % 4] }); });
    put('bcopy', function () { return 'COPY<br>NUMBERS'; }, function (b) { give(report(), b, 'COPY<br>NUMBERS'); }); var b = document.getElementById('bbench'); if (b) b.addEventListener('click', sheet);
    // as soon as the place is there
    if (+q.get('bench')) { var tick = setInterval(function () { if (L.state.card && !L.state.card.missing) { clearInterval(tick); sheet(); } }, 300); }
  }
  return { start: start, open: open, picture: picture, choose: choose, report: report, buttons: buttons, bench: bench, layers: layers, opt: opt };
}
