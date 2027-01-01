// the card's half of the page: bricks come from the workers as 16 bytes a splat and go into one large vertex buffer; each picture is the planner's
// list of runs, drawn in two passes (splats.wgsl). WebGPU in its compatibility mode: no storage buffers, no compute shaders.
// The sun stands still: a brick is made with its shadows. ?scale=N points of the screen for one of the plan (2), ?hex=1 six-cornered splats, drawn without throwing points away
function SPLATS(L) {
  var q = new URLSearchParams(location.search), K = Math.min(4, Math.max(1, +q.get('scale') || 2)), W = L.wide * K, H = L.high * K, hex = q.get('hex') === '1', SLOT = 1536 * 16, RUNS = 6000;
  var dev, ctx, pipes, show, big, view, runbuf, gView, gRun, gShow, ids, depth, back, cv2, heads = [], makers = [], planner = null, free = [], got = [], asked = new Map(), world = 0, hear = null, drawn = Promise.resolve(), brick = 0, cardMs = 0, bytes = {}, lost = null, adapter = '', made = 0, t1 = 0, split = {};
  async function start() {
    var a = navigator.gpu && await navigator.gpu.requestAdapter({ featureLevel: 'compatibility', powerPreference: 'high-performance' });
    if (!a) throw new Error('No WebGPU in this browser.');
    dev = await a.requestDevice(); adapter = [a.info.vendor, a.info.architecture].join(' ').trim(); L.state.core = dev.features.has('core-features-and-limits'); L.state.adapter = adapter;
    dev.lost.then(function (i) { lost = 'The graphics card stopped: ' + i.message; }); dev.onuncapturederror = function (e) { if (!lost) { lost = e.error.message; console.error(lost); } };
    // phone.html has a 2D canvas; the card's own lies on it, and the fingers go through
    cv2 = document.createElement('canvas'); cv2.width = W; cv2.height = H; cv2.style.cssText = 'position:fixed;visibility:hidden'; cv2.id = 'card'; var c = document.getElementById('c'); c.after(cv2); var fit = function () { var r = c.getBoundingClientRect(); cv2.style.cssText = 'position:fixed;transform:none;margin:0;max-width:none;max-height:none;object-fit:fill;pointer-events:none;left:' + r.left + 'px;top:' + r.top + 'px;width:' + r.width + 'px;height:' + r.height + 'px;visibility:' + cv2.style.visibility; }; fit(); addEventListener('resize', fit); cv2.fit = fit;
    ctx = cv2.getContext('webgpu'); var format = navigator.gpu.getPreferredCanvasFormat(); ctx.configure({ device: dev, format: format, alphaMode: 'opaque' });
    var mod = dev.createShaderModule({ code: await (await fetch('splats.wgsl')).text() }), U = GPUBufferUsage, T = GPUTextureUsage;
    var lv = dev.createBindGroupLayout({ entries: [{ binding: 0, visibility: 3, buffer: {} }] }), lr = dev.createBindGroupLayout({ entries: [{ binding: 0, visibility: 3, buffer: { hasDynamicOffset: true, minBindingSize: 32 } }] });
    var ls = dev.createBindGroupLayout({ entries: [{ binding: 1, visibility: 2, texture: { sampleType: 'uint' } }, { binding: 2, visibility: 2, texture: {} }, { binding: 3, visibility: 2, sampler: {} }] });
    var make = function (vs, fs) { return dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, lr] }), vertex: { module: mod, entryPoint: vs, buffers: [{ arrayStride: 16, stepMode: 'instance', attributes: [{ shaderLocation: 0, offset: 0, format: 'uint32x4' }] }] },
      fragment: { module: mod, entryPoint: fs, targets: [{ format: 'rgba32uint' }] }, primitive: { topology: vs === 'six' ? 'triangle-strip' : 'triangle-list' }, depthStencil: { format: 'depth32float', depthWriteEnabled: true, depthCompare: 'greater' } }); };
    pipes = { round: make('disc', 'round'), six: make('six', 'keep') };
    show = dev.createRenderPipeline({ layout: dev.createPipelineLayout({ bindGroupLayouts: [lv, ls] }), vertex: { module: mod, entryPoint: 'full' }, fragment: { module: mod, entryPoint: 'show', targets: [{ format: format }] } });
    big = dev.createBuffer({ size: L.keep * SLOT, usage: U.VERTEX | U.COPY_DST }); view = dev.createBuffer({ size: 144, usage: U.UNIFORM | U.COPY_DST }); runbuf = dev.createBuffer({ size: RUNS * 256, usage: U.UNIFORM | U.COPY_DST });
    ids = dev.createTexture({ size: [W, H], format: 'rgba32uint', usage: T.RENDER_ATTACHMENT | T.TEXTURE_BINDING }); depth = dev.createTexture({ size: [W, H], format: 'depth32float', usage: T.RENDER_ATTACHMENT }); back = dev.createTexture({ size: [16, 9], format: 'rgba16float', usage: T.TEXTURE_BINDING | T.COPY_DST });
    gView = dev.createBindGroup({ layout: lv, entries: [{ binding: 0, resource: { buffer: view } }] }); gRun = dev.createBindGroup({ layout: lr, entries: [{ binding: 0, resource: { buffer: runbuf, size: 32 } }] });
    gShow = dev.createBindGroup({ layout: ls, entries: [{ binding: 1, resource: ids.createView() }, { binding: 2, resource: back.createView() }, { binding: 3, resource: dev.createSampler({ magFilter: 'linear', minFilter: 'linear' }) }] });
  }
  // the workers of a world: one that plans, the others make bricks. All of them get its lakes and rivers
  async function open(kind, seed, np, tables) {
    world++; asked.clear(); got = []; heads = []; free = []; bytes = {}; makers = []; made = 0; t1 = 0; cv2.style.visibility = 'hidden';
    var all = [], box = function () { var h = L.copy(function (d) { if (d.error) { lost = lost || d.error; if (h.ok) h.ok(d); return; } if (d.made) came(h, d); else { var f = h.ok; h.ok = null; if (f) f(d); } }); h.ask = function (m) { return new Promise(function (ok, no) { h.ok = function (d) { if (d.error) no(new Error(d.error)); else ok(d); }; h(m); }); }; return h; };
    for (var i = 0; i <= L.workers; i++) all.push(box());
    await Promise.all(all.map(function (h) { return h.ask({ mod: L.mod(), me: 0, of: 1, w: 16, h: 16, bricks: 1, ports: [] }); }));
    planner = all[0]; makers = all.slice(1); planner.id = 0; makers.forEach(function (h, i) { h.id = i + 1; h.todo = 0; });
    await Promise.all(all.map(function (h, i) { return h.ask({ job: 1, call: [i ? ['web_rooms'] : ['web_planner', L.keep], ['web_world', kind, seed, np]] }); }));
    for (var i = 0; i < all.length; i++) tables = (await all[i].ask({ job: 1, put: tables, back: 1 })).out;
    return all;
  }
  function came(h, d) {
    h.todo--; bytes[h.id] = d.bytes; brick = brick ? brick * 0.95 + d.ms * 0.05 : d.ms; if (d.world !== world) return; made++; got.push(d); feed();
  }
  var wants = [];
  // two bricks on the way to each worker, so that none waits for the page
  function feed() { for (;;) { var h = makers.reduce(function (a, b) { return b.todo < a.todo ? b : a; }); if (h.todo >= 2) return; var w; do { w = wants.shift(); } while (w && asked.has(w.join())); if (!w) return; asked.set(w.join(), 1); h.todo++; h({ brick: w, world: world }); } }
  async function picture(line, ms) {
    var t = performance.now(), come = got; got = [];
    var p = await planner.ask({ plan: [L.wide, L.high], line: line.replace(/&tm=-?\d+/, ''), ms: ms, got: come.map(function (d) { return d.made; }) }); if (lost) throw new Error(lost); bytes[0] = p.bytes; var t2 = performance.now();
    come.forEach(function (d, i) { var s = p.slots[i], n = (d.b.byteLength - 64) / 16, f = new Float64Array(d.b, 0, 3), g = new Float32Array(d.b, 24, 2), k = new Int32Array(d.b, 32, 2); heads[s] = [f[0], f[1], f[2], g[0], g[1], k[0], k[1]]; if (n) dev.queue.writeBuffer(big, s * SLOT, d.b, 64); asked.delete(d.made.join()); });
    var A = new Int32Array(p.asks), need = 0; wants = []; for (var i = 0; i < A.length; i += 4) { need += A[i + 3]; wants.push([A[i], A[i + 1], A[i + 2]]); }
    // a view may need more than there is room for: what is drawn is not thrown out for what is new, and the far ones stay coarse
    wants.length = Math.min(wants.length, Math.max(0, L.keep - p.bricks - 64 - asked.size)); feed();
    await drawn; if (lost) throw new Error(lost); var t3 = performance.now(), n = encode(p), t4 = performance.now();
    drawn = dev.queue.onSubmittedWorkDone().then(function () { var c = performance.now() - t4; cardMs = cardMs ? cardMs * 0.8 + c * 0.2 : c; });
    split = { plan: p.ms, upload: t3 - t2, encode: t4 - t3, card: cardMs, runs: n.runs, splats: n.splats };
    var done = performance.now(); cv2.style.visibility = 'visible'; var mb = L.keep * SLOT; for (var k in bytes) mb += bytes[k]; if (!t1) t1 = t;
    return { ms: done - t, info: p.info, at: p.at, bricks: p.bricks, missing: need, wish: A.length / 4 - need, made: come.length, mb: Math.round(mb / 1048576), brick: brick, t: split, text: '\n' + Math.round(n.splats / 1000) + ' thousand splats, card ' + cardMs.toFixed(0) + ' ms, plan ' + p.ms.toFixed(0) + ' ms\n' + adapter + (L.state.core ? '' : ', compatibility mode') };
  }
  function encode(p) {
    var C = new Float64Array(p.cam, 0, 3), F = new Float32Array(p.cam), U = new Float32Array(36), R = new Int32Array(p.runs), Q = new Float32Array(p.runs), e = [C[0], C[1], C[2]], list = [], splats = 0;
    for (var a = 0; a < 3; a++) for (var b = 0; b < 3; b++) U[a * 4 + b] = F[8 + a * 3 + b];
    U[3] = F[17]; U[7] = F[18]; U[11] = W / 2 / F[17]; U[12] = W; U[13] = H; U[14] = K; for (var i = 0; i < 18; i++) U[16 + i] = F[24 + i];
    for (var i = 0; i < R.length; i += 4) { var h = heads[R[i]], n = h && h[5 + R[i + 1]]; if (!n) continue; var x = h[0] - e[0], y = h[1] - e[1], z = h[2] - e[2]; list.push({ d: Math.hypot(x, y, z) - h[3], o: [x, y, z, h[3], Q[i + 2], Q[i + 3], h[4], 0], at: R[i] * SLOT + (R[i + 1] ? h[5] * 16 : 0), n: n }); }
    list.sort(function (a, b) { return a.d - b.d; }); if (list.length > RUNS) list.length = RUNS;
    var u = new Float32Array(list.length * 64); list.forEach(function (r, i) { u.set(r.o, i * 64); splats += r.n; });
    dev.queue.writeBuffer(view, 0, U); if (list.length) dev.queue.writeBuffer(runbuf, 0, u); dev.queue.writeTexture({ texture: back }, half(new Float32Array(p.back)), { bytesPerRow: 128 }, [16, 9]);
    var en = dev.createCommandEncoder(), g = en.beginRenderPass({ colorAttachments: [{ view: ids.createView(), loadOp: 'clear', storeOp: 'store', clearValue: [0, 0, 0, 0] }], depthStencilAttachment: { view: depth.createView(), depthLoadOp: 'clear', depthStoreOp: 'discard', depthClearValue: 0 } }), was = null;
    g.setBindGroup(0, gView); list.forEach(function (r, i) { var w = hex && r.o[4] <= 0 && r.o[5] >= 1 ? 'six' : 'round'; if (w !== was) g.setPipeline(pipes[was = w]); g.setBindGroup(1, gRun, [i * 256]); g.setVertexBuffer(0, big, r.at, r.n * 16); g.draw(w === 'six' ? 6 : 3, r.n); }); g.end();
    g = en.beginRenderPass({ colorAttachments: [{ view: ctx.getCurrentTexture().createView(), loadOp: 'clear', storeOp: 'store' }] }); g.setPipeline(show); g.setBindGroup(0, gView); g.setBindGroup(1, gShow); g.draw(3); g.end(); dev.queue.submit([en.finish()]);
    if (q.has('still')) { var o = document.getElementById('c'); o.width = W; o.height = H; o.getContext('2d').drawImage(cv2, 0, 0); }        // for tests: the picture can only be read now
    return { runs: list.length, splats: splats };
  }
  // numbers of 16 bits, for a texture every card can smooth (the values are 0 to 2)
  function half(f) { var o = new Uint16Array(f.length); for (var i = 0; i < f.length; i++) { var v = f[i]; if (v < 6.2e-5) continue; var e = Math.floor(Math.log2(v)), m = Math.round((v / Math.pow(2, e) - 1) * 1024); if (m === 1024) { m = 0; e++; } o[i] = (e + 15) << 10 | m; } return o; }
  return { start: start, open: open, picture: picture };
}
