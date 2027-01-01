// the card's half of the page: bricks come from the workers as 16 bytes a splat and go into one large vertex buffer; each picture is the planner's
// list of runs, less what cannot be seen (cull.js), drawn in two passes (splats.wgsl). WebGPU in its compatibility mode: no storage buffers, no
// compute shaders. The sun stands still: a brick is made with its shadows. What a game adds (meshes, dust) is in scene.js
// ?scale=auto|0.5|0.75|1 points of the picture (1: 704 x 384)   ?lod=0|1|2 detail of the ground (0: as the processor draws it)
// ?cap=N most splats in a picture (0: no limit)   ?pull=0|1 splats as instances or from a texture   ?hex=1 six-cornered splats, drawn without throwing points away   ?cull=0..3 what is left out: nothing, outside the picture, behind hills too, behind trees too
function SPLATS(L) {
  var q = new URLSearchParams(location.search), PR = 6371000, HEAD = 832, SLOT = 1536 * 16, RUNS = 6000, UNIT = 32, hex = q.get('hex') === '1', pull = !hex && q.get('pull') !== '0', culls = q.has('cull') ? +q.get('cull') : 3, now = function () { return performance.now(); };
  var dev, ctx, pipes, show, mod, lv, ls, format, big, view, runbuf, gView, gRun, gShow, gBig, ids, depth, back, soft, cv2, tiles, dim = null, spare = [], sights = 0, heads = [], makers = [], planner = null, got = [], asked = new Map(), world = 0, drawn = Promise.resolve(), brick = 0, bytes = {}, lost = null, adapter = '', culler = CULL(PR), scene = null, W = 0, H = 0;
  // ---- how much is drawn. set: what the visitor wants. Too slow: the ladder goes down a step, both the points and the detail, for it is not known which of them holds the card up
  var LOD = [1, 1, 0.75], REACH = [100, 50, 40], CAP = [0, 500000, 250000], LADDER = [[1, 1], [0.85, 1], [0.75, 0.9], [0.625, 0.8], [0.5, 0.7], [0.5, 0.55]], set = { lod: 1, scale: 'auto', cap: -1 }, step = 1, less = 0, calm = 0, pace = 0, wait = 0, refuse = 0, cardMs = 0;
  function choose(s) { if (s.cull !== undefined) culls = +s.cull; if (s.lod !== undefined) set.lod = Math.min(2, Math.max(0, Math.round(+s.lod) || 0)); if (s.scale !== undefined) set.scale = +s.scale > 0 ? Math.min(2, Math.max(0.25, +s.scale)) : 'auto'; if (s.cap !== undefined) set.cap = s.cap === null ? -1 : Math.max(0, +s.cap || 0); less = 0; step = 1; wait = 20; }
  choose({ lod: q.has('lod') ? q.get('lod') : 1, scale: q.get('scale') || 'auto', cap: q.get('cap') });
  var auto = function () { return set.scale === 'auto' && !q.has('still'); }, cap = function () { return set.cap >= 0 ? set.cap : CAP[set.lod]; };
  var detail = function () { return Math.max(4, Math.round(L.wide / 22 * (+q.get('detail') || LOD[set.lod]) * (auto() ? LADDER[step][1] : 1)) - less); }, scale = function () { return auto() ? LADDER[step][0] : set.scale === 'auto' ? 1 : set.scale; };
  function steer(ms, splats, missing) {
    cardMs = cardMs ? cardMs * 0.85 + ms * 0.15 : ms; if (--wait > 0 || missing > 40) return; var k = detail(), c = cap();
    if (c && splats > c && k > 6) { less++; wait = 12; } else if (less && splats * (k + 1) * (k + 1) / k / k < c * 0.85) { less--; wait = 30; }
    if (!auto()) return; refuse = Math.max(0, refuse - 1); calm = cardMs < 16 ? calm + 1 : 0;
    // up again only after a while of ease, and not soon after that step was too much
    if (cardMs > 30 && step < LADDER.length - 1) { step++; refuse = 600; cardMs = 0; wait = 15; } else if (calm > 60 && step > 0 && !refuse) { step--; calm = 0; cardMs = 0; wait = 15; }
  }
  // ---- the card
  async function start() {
    var a = navigator.gpu && await navigator.gpu.requestAdapter({ featureLevel: 'compatibility', powerPreference: 'high-performance' });
    if (!a) throw new Error('No WebGPU in this browser.');
    dev = await a.requestDevice(); adapter = [a.info.vendor, a.info.architecture].join(' ').trim(); L.state.core = dev.features.has('core-features-and-limits'); L.state.adapter = adapter;
    dev.lost.then(function (i) { lost = 'The graphics card stopped: ' + i.message; }); dev.onuncapturederror = function (e) { if (!lost) { lost = e.error.message; console.error(lost); } };
    // phone.html has a 2D canvas; the card's own lies on it, and the fingers go through
    cv2 = document.createElement('canvas'); cv2.style.cssText = 'position:fixed;visibility:hidden'; cv2.id = 'card'; var c = document.getElementById('c'); c.after(cv2); var fit = function () { var r = c.getBoundingClientRect(); cv2.style.cssText = 'position:fixed;transform:none;margin:0;max-width:none;max-height:none;object-fit:fill;image-rendering:auto;pointer-events:none;left:' + r.left + 'px;top:' + r.top + 'px;width:' + r.width + 'px;height:' + r.height + 'px;visibility:' + cv2.style.visibility; }; fit(); addEventListener('resize', fit);
    ctx = cv2.getContext('webgpu'); format = navigator.gpu.getPreferredCanvasFormat(); ctx.configure({ device: dev, format: format, alphaMode: 'opaque' });
    mod = dev.createShaderModule({ code: await (await fetch('splats.wgsl')).text() }); var U = GPUBufferUsage, T = GPUTextureUsage, lr = room(UNIT);
    lv = dev.createBindGroupLayout({ entries: [{ binding: 0, visibility: 3, buffer: {} }] }); ls = dev.createBindGroupLayout({ entries: [{ binding: 1, visibility: 2, texture: { sampleType: 'uint' } }, { binding: 2, visibility: 2, texture: {} }, { binding: 3, visibility: 2, sampler: {} }] });
    var splat = [{ arrayStride: 16, stepMode: 'instance', attributes: [{ shaderLocation: 0, offset: 0, format: 'uint32x4' }] }];
    if (pull) { var lb = dev.createBindGroupLayout({ entries: [{ binding: 0, visibility: 1, texture: { sampleType: 'uint' } }] }); pipes = { round: pipe(lr, 'pulled', 'round', [], null, lb), whole: pipe(lr, 'pulled', 'whole', [], null, lb) }; } else pipes = { round: pipe(lr, 'disc', 'round', splat), whole: pipe(lr, 'disc', 'whole', splat), six: pipe(lr, 'six', 'keep', splat, 'triangle-strip') };
    show = dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, ls] }), vertex: { module: mod, entryPoint: 'full' }, fragment: { module: mod, entryPoint: 'show', targets: [{ format: format }] } });
    tiles = dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, ls] }), vertex: { module: mod, entryPoint: 'full' }, fragment: { module: mod, entryPoint: 'furthest', targets: [{ format: 'r32float' }] } }); for (var i = 0; i < 3; i++) spare.push(dev.createBuffer({ size: 512 * 64, usage: U.MAP_READ | U.COPY_DST }));
    if (pull) big = dev.createTexture({ size: [1536, L.keep], format: 'rgba32uint', usage: T.TEXTURE_BINDING | T.COPY_DST }); else big = dev.createBuffer({ size: L.keep * SLOT, usage: U.VERTEX | U.COPY_DST }); view = dev.createBuffer({ size: 144, usage: U.UNIFORM | U.COPY_DST }); runbuf = dev.createBuffer({ size: RUNS * 256, usage: U.UNIFORM | U.COPY_DST });
    back = dev.createTexture({ size: [16, 9], format: 'rgba16float', usage: T.TEXTURE_BINDING | T.COPY_DST }); soft = dev.createSampler({ magFilter: 'linear', minFilter: 'linear' });
    if (pull) gBig = dev.createBindGroup({ layout: lb, entries: [{ binding: 0, resource: big.createView() }] });
    gView = dev.createBindGroup({ layout: lv, entries: [{ binding: 0, resource: { buffer: view } }] }); gRun = dev.createBindGroup({ layout: lr, entries: [{ binding: 0, resource: { buffer: runbuf, size: UNIT } }] }); size(scale());
    if (typeof SCENE === 'function') scene = window.world = SCENE({ dev: dev, room: room, pipe: pipe, view: gView, ask: function (m) { return planner.land(m); }, state: L.state, PR: PR });
  }
  // for a pipeline of the first pass: uniforms with an offset of their own for each call
  function room(n, binding) { return dev.createBindGroupLayout({ entries: [{ binding: binding || 0, visibility: 3, buffer: { hasDynamicOffset: true, minBindingSize: n } }] }); }
  function pipe(layout, vs, fs, buffers, topology, more) { return dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: more ? [lv, layout, more] : [lv, layout] }), vertex: { module: mod, entryPoint: vs, buffers: buffers }, fragment: { module: mod, entryPoint: fs, targets: [{ format: 'rgba32uint' }] }, primitive: { topology: topology || 'triangle-list' }, depthStencil: { format: 'depth32float', depthWriteEnabled: true, depthCompare: 'greater' } }); }
  // the picture's points; the browser makes a smaller picture as large as the page wants it, smoothly
  function size(s) {
    var m = Math.max(8, Math.round(L.wide / 11 * s)); if (W === m * 22) return; W = m * 22; H = m * 12; if (ids) { ids.destroy(); depth.destroy(); dim.destroy(); } culler.was(null); sights++; cv2.width = W; cv2.height = H; var T = GPUTextureUsage;
    ids = dev.createTexture({ size: [W, H], format: 'rgba32uint', usage: T.RENDER_ATTACHMENT | T.TEXTURE_BINDING }); depth = dev.createTexture({ size: [W, H], format: 'depth32float', usage: T.RENDER_ATTACHMENT });
    dim = dev.createTexture({ size: [Math.ceil(W / 16), Math.ceil(H / 16)], format: 'r32float', usage: T.RENDER_ATTACHMENT | T.COPY_SRC });
    gShow = dev.createBindGroup({ layout: ls, entries: [{ binding: 1, resource: ids.createView() }, { binding: 2, resource: back.createView() }, { binding: 3, resource: soft }] });
  }
  // the workers of a world: one that plans, the others make bricks. All of them get its lakes and rivers
  async function open(kind, seed, np, tables) {
    world++; culler.was(null); sights++; asked.clear(); got = []; heads = []; bytes = {}; makers = []; cv2.style.visibility = 'hidden'; if (scene) scene.away();
    var all = [], lands = new Map(), box = function () { var h = L.copy(function (d) { if (d.error) { lost = lost || d.error; if (h.ok) h.ok(d); return; } if (d.made) came(h, d); else if (d.land) { lands.get(d.land)(d); lands.delete(d.land); } else { var f = h.ok; h.ok = null; if (f) f(d); } }); h.ask = function (m) { return new Promise(function (ok, no) { h.ok = function (d) { if (d.error) no(new Error(d.error)); else ok(d); }; h(m); }); }; h.land = function (m) { return new Promise(function (ok) { m.land = ++h.n; lands.set(m.land, ok); h(m); }); }; h.n = 0; return h; };
    for (var i = 0; i <= L.workers; i++) all.push(box());
    await Promise.all(all.map(function (h) { return h.ask({ mod: L.mod(), me: 0, of: 1, w: 16, h: 16, bricks: 1, ports: [] }); }));
    planner = all[0]; makers = all.slice(1); planner.id = 0; makers.forEach(function (h, i) { h.id = i + 1; h.todo = 0; });
    await Promise.all(all.map(function (h, i) { return h.ask({ job: 1, call: [i ? ['web_rooms'] : ['web_planner', L.keep], ['web_world', kind, seed, np]] }); }));
    for (var i = 0; i < all.length; i++) tables = (await all[i].ask({ job: 1, put: tables, back: 1 })).out;
    return all;
  }
  var rate = { n: 0, t: 0, now: 0 };
  function came(h, d) { h.todo--; bytes[h.id] = d.bytes; brick = brick ? brick * 0.95 + d.ms * 0.05 : d.ms; if (d.world !== world) return; rate.n++; got.push(d); feed(); }
  var wants = [];
  // two bricks on the way to each worker, so that none waits for the page
  function feed() { for (;;) { var h = makers.reduce(function (a, b) { return b.todo < a.todo ? b : a; }); if (h.todo >= 2) return; var w; do { w = wants.shift(); } while (w && asked.has(w.join())); if (!w) return; asked.set(w.join(), 1); h.todo++; h({ brick: w, world: world }); } }
  var paces = [], last = 0, missed = 1000;
  async function picture(line, ms) {
    // after a jump all that has come; on the way a few at a time, so that no picture waits for the copying
    var t = now(), come = got.splice(0, missed > 150 ? got.length : 16), k = detail(); if (last && t - last < 5000) { paces.push(t - last); if (paces.length > 90) paces.shift(); } last = t; if (t - rate.t > 1000) { rate.now = rate.n * 1000 / (t - rate.t); rate.n = 0; rate.t = t; }
    var p = await planner.ask({ plan: [k * 22, k * 12, +q.get('reach') || REACH[set.lod]], line: line.replace(/&tm=-?\d+/, ''), ms: ms, got: come.map(function (d) { return d.made; }) }); if (lost) throw new Error(lost); bytes[0] = p.bytes; var t2 = now();
    come.forEach(function (d, i) { var s = p.slots[i], n = (d.b.byteLength - HEAD) / 16, f = new Float64Array(d.b, 0, 3), g = new Float32Array(d.b, 24, 2); heads[s] = { key: d.made, at: [f[0], f[1], f[2]], half: g[0], disc: g[1], g: new Float32Array(d.b.slice(64, HEAD)) }; if (n) { if (pull) dev.queue.writeTexture({ texture: big, origin: [0, s] }, d.b, { offset: HEAD, bytesPerRow: n * 16 }, [n, 1]); else dev.queue.writeBuffer(big, s * SLOT, d.b, HEAD); } asked.delete(d.made.join()); });
    var A = new Int32Array(p.asks), need = 0; wants = []; for (var i = 0; i < A.length; i += 4) { need += A[i + 3]; wants.push([A[i], A[i + 1], A[i + 2]]); } missed = need;
    // a view may need more than there is room for: what is drawn is not thrown out for what is new, and the far ones stay coarse
    wants.length = Math.min(wants.length, Math.max(0, L.keep - p.bricks - 64 - asked.size)); feed(); var t3 = now();
    await drawn; if (lost) throw new Error(lost); var t4 = now(), n = encode(p, k), t5 = now();
    drawn = dev.queue.onSubmittedWorkDone().then(function () { steer(now() - t5, n.splats, need); });
    cv2.style.visibility = 'visible'; var mb = L.keep * SLOT; for (var b in bytes) mb += bytes[b];
    var s = { plan: t2 - t, copies: come.length, upload: t3 - t2, waits: t4 - t3, encode: t5 - t4, card: cardMs, runs: n.runs, draws: n.draws, splats: n.splats, layers: n.layers, planned: n.planned, cull: culler.stat(), wide: W, high: H, scale: scale(), detail: k * 22 / L.wide, step: step, kept: p.bricks, missing: need, busy: makers.filter(function (h) { return h.todo; }).length, rate: rate.now, mb: Math.round(mb / 1048576), frame: 0, worst: 0 };
    if (paces.length) { s.frame = paces.reduce(function (a, b) { return a + b; }) / paces.length; s.worst = paces.slice().sort(function (a, b) { return a - b; })[Math.floor(paces.length * 0.95)]; } L.state.card = s; L.state.info = p.info;
    return { ms: now() - t, info: p.info, at: p.at, bricks: p.bricks, missing: need, wish: A.length / 4 - need, made: come.length + got.length, mb: s.mb, brick: brick, t: s, text: text(s) };
  }
  function text(s) {
    var k = function (n) { return Math.round(n / 1000); };
    return s.frame.toFixed(0) + ' ms a picture, worst ' + s.worst.toFixed(0) + '\n' + k(s.splats) + ' thousand splats (' + k(s.planned) + '), ' + s.draws + ' calls\n' + s.layers.toFixed(1) + ' layers, ' + s.wide + ' x ' + s.high + (auto() ? ' auto' : '') + '\ndetail ' + set.lod + ' (' + s.detail.toFixed(2) + '), cap ' + (cap() ? k(cap()) : 'none') +
      '\ncard ' + s.card.toFixed(0) + ' ms, plan ' + s.plan.toFixed(0) + ', list ' + s.encode.toFixed(0) + ', waits ' + s.waits.toFixed(0) + '\n' + s.kept + ' bricks' + (s.missing ? ', ' + s.missing + ' to come' : '') + ', ' + s.mb + ' MB\n' + s.busy + ' of ' + makers.length + ' workers, ' + s.rate.toFixed(0) + ' bricks/s\n' + adapter + (L.state.core ? '' : ', compatibility mode');
  }
  // the same in one line, to copy and send
  function report() { var s = L.state.card, p = (L.state.info || '').split('|'); return s ? 'splats v2 | ' + (1000 / Math.max(s.frame, 1)).toFixed(1) + ' fps | ' + [p[4], '#' + p[5], p[6], p[0]].join(' ') + ' | lod ' + set.lod + ' scale ' + set.scale + ' cap ' + cap() + (hex ? ' hex' : pull ? ' pull' : '') + ' cull ' + culls + ' | ' + text(s).replace(/\n/g, ' | ') + ' | screen ' + innerWidth + ' x ' + innerHeight + ' x ' + devicePixelRatio : 'nothing drawn yet'; }
  function encode(p, k) {
    var C = new Float64Array(p.cam, 0, 3), F = new Float32Array(p.cam), U = new Float32Array(36), R = new Int32Array(p.runs), Q = new Float32Array(p.runs), runs = [], splats = 0, planned = 0, area = 0, u = [], calls = [], lastCall = null; size(scale());
    for (var a = 0; a < 3; a++) for (var b = 0; b < 3; b++) U[a * 4 + b] = F[8 + a * 3 + b];
    U[3] = F[17]; U[7] = F[18]; U[11] = W / 2 / F[17]; U[12] = W; U[13] = H; U[14] = Math.min(4, Math.max(1, Math.ceil(W / (k * 22) - 0.01))); for (var i = 0; i < 18; i++) U[16 + i] = F[24 + i];
    for (var i = 0; i < R.length; i += 4) { var h = heads[R[i]]; if (h) runs.push({ h: h, slot: R[i], plant: R[i + 1], lo: Q[i + 2], hi: Q[i + 3], o: [h.at[0] - C[0], h.at[1] - C[1], h.at[2] - C[2]], u: -1 }); }
    // what stays, from near to far; groups that follow each other in the same brick are one call
    var see = function (r, g, d) { var G = r.h.g, a = g * 24, first = G[a + 20], n = G[a + 21], z = Math.max(d, 0.5); if (!n) return; if (r.u < 0) { if (u.length >= RUNS * 8) return; r.u = u.length / 8; u.push(r.o[0], r.o[1], r.o[2], r.h.half, r.lo, r.hi, r.h.disc, r.slot); }
      splats += n; area += Math.min(W * H, Math.max(n, 3.14159 * G[a + 22] * (U[11] / z) * (U[11] / z))) * (Math.min(1, r.hi) - Math.max(0, r.lo)); if (lastCall && lastCall.r === r && lastCall.first + lastCall.n === first) lastCall.n += n; else calls.push(lastCall = { r: r, first: first, n: n }); };
    runs.forEach(function (r) { for (var g = r.plant ? 4 : 0, e = g + 4; g < e; g++) planned += r.h.g[g * 24 + 21]; });
    var cam = { fwd: F.subarray(8, 11), rgt: F.subarray(11, 14), up: F.subarray(14, 17), th: F[17], tv: F[18], zen: F.subarray(26, 29), h: F[24], pos: C };
    culler.trust(culls > 2); if (culls) culler.cull(runs, cam, culls > 1, see); else runs.sort(function (a, b) { return Math.hypot.apply(0, a.o) - Math.hypot.apply(0, b.o); }).forEach(function (r) { for (var g = r.plant ? 4 : 0, e = g + 4; g < e; g++) see(r, g, Math.hypot.apply(0, r.o)); });
    var V = new Float32Array(Math.max(1, u.length / 8) * 64); for (var i = 0; i < u.length; i += 8) for (var j = 0; j < 8; j++) V[i * 8 + j] = u[i + j];
    dev.queue.writeBuffer(view, 0, U); dev.queue.writeBuffer(runbuf, 0, V); dev.queue.writeTexture({ texture: back }, half(new Float32Array(p.back)), { bytesPerRow: 128 }, [16, 9]); if (scene) scene.before(cam);
    var en = dev.createCommandEncoder(), g = en.beginRenderPass({ colorAttachments: [{ view: ids.createView(), loadOp: 'clear', storeOp: 'store', clearValue: [0, 0, 0, 0] }], depthStencilAttachment: { view: depth.createView(), depthLoadOp: 'clear', depthStoreOp: 'discard', depthClearValue: 0 } }), was = null, bound = -1;
    g.setBindGroup(0, gView); if (scene) scene.draw(g); if (pull) g.setBindGroup(2, gBig);
    calls.forEach(function (c) { var r = c.r, w = r.lo > 0 || r.hi < 1 ? 'round' : hex ? 'six' : 'whole', at = r.slot * SLOT + c.first * 16; if (w !== was) g.setPipeline(pipes[was = w]); if (bound !== r.u) g.setBindGroup(1, gRun, [(bound = r.u) * 256]); if (pull) g.draw(c.n * 3, 1, c.first * 3); else { g.setVertexBuffer(0, big, at, c.n * 16); g.draw(w === 'six' ? 6 : 3, c.n); } }); g.end();
    g = en.beginRenderPass({ colorAttachments: [{ view: ctx.getCurrentTexture().createView(), loadOp: 'clear', storeOp: 'store' }] }); g.setPipeline(show); g.setBindGroup(0, gView); g.setBindGroup(1, gShow); g.draw(3); g.end(); var read = F[24] < 30000 && spare.pop(); if (read) look(en, read); else if (F[24] >= 30000) culler.was(null); dev.queue.submit([en.finish()]); if (read) hear(read, { pos: Array.from(C), fwd: Array.from(cam.fwd), rgt: Array.from(cam.rgt), up: Array.from(cam.up), th: cam.th, tv: cam.tv });
    if (q.has('still')) { var o = document.getElementById('c'); o.width = W; o.height = H; o.getContext('2d').drawImage(cv2, 0, 0); }        // for tests: the picture can only be read now
    return { runs: u.length / 8, draws: calls.length, splats: splats, planned: planned, layers: area / W / H };
  }
  // how far one sees in every part of this picture, for the culling of the next ones
  function look(en, b) { var g = en.beginRenderPass({ colorAttachments: [{ view: dim.createView(), loadOp: 'clear', storeOp: 'store' }] }); g.setPipeline(tiles); g.setBindGroup(0, gView); g.setBindGroup(1, gShow); g.draw(3); g.end(); en.copyTextureToBuffer({ texture: dim }, { buffer: b, bytesPerRow: 512 }, [dim.width, dim.height]); }
  function hear(b, cam) { var o = { cam: cam, w: W, h: H, cols: dim.width, rows: dim.height, row: 128 }, mine = sights; b.mapAsync(GPUMapMode.READ).then(function () { o.far = new Float32Array(b.getMappedRange().slice(0)); b.unmap(); spare.push(b); if (mine === sights) culler.was(o); }, function () {}); }
  // numbers of 16 bits, for a texture every card can smooth (the values are 0 to 2)
  function half(f) { var o = new Uint16Array(f.length); for (var i = 0; i < f.length; i++) { var v = f[i]; if (v < 6.2e-5) continue; var e = Math.floor(Math.log2(v)), m = Math.round((v / Math.pow(2, e) - 1) * 1024); if (m === 1024) { m = 0; e++; } o[i] = (e + 15) << 10 | m; } return o; }
  // buttons that change it while it runs; the address keeps what was chosen
  function buttons() {
    var names = ['FULL', 'LIGHT', 'LIGHTER'], scales = ['auto', 1, 0.75, 0.5], put = function (id, text, f) { var b = document.getElementById(id); if (!b) return; b.innerHTML = text(); b.addEventListener('click', function () { f(b); b.innerHTML = text(); var u = new URL(location.href); u.searchParams.set('lod', set.lod); u.searchParams.set('scale', set.scale); history.replaceState(null, '', u); paces = []; }); };
    put('blod', function () { return 'DETAIL<br>' + names[set.lod]; }, function () { choose({ lod: (set.lod + 1) % 3 }); }); put('bscale', function () { return 'POINTS<br>' + String(set.scale).toUpperCase(); }, function () { choose({ scale: scales[(scales.indexOf(set.scale) + 1) % 4] }); });
    var said = 'COPY<br>NUMBERS'; put('bcopy', function () { return said; }, function (b) { var s = report(), by = function () { prompt('Copy this:', s); }; if (navigator.clipboard) navigator.clipboard.writeText(s).then(function () { b.innerHTML = 'COPIED'; setTimeout(function () { b.innerHTML = said; }, 1500); }, by); else by(); });
  }
  return { start: start, open: open, picture: picture, choose: choose, report: report, buttons: buttons };
}
