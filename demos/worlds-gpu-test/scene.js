// what a game puts into the page of the splats (docs/WEBGPU-SPLATS.md): window.world. Questions about the ground, answered by the worker that plans;
// meshes and dust, drawn into the same picture. Places are metres from the middle of the planet, in double precision (plain numbers); near a place a
// flat frame is easier: x east, y up, z north. ?demo=mesh: a box that spins on the ground and 200 specks of dust
function SCENE(C) {
  var dev = C.dev, PR = C.PR, MOST = 256, U = GPUBufferUsage, layout = C.room(64, 4), things = dev.createBuffer({ size: MOST * 256, usage: U.UNIFORM | U.COPY_DST }), group = dev.createBindGroup({ layout: layout, entries: [{ binding: 4, resource: { buffer: things, size: 64 } }] }), list = [], data = new Float32Array(MOST * 64), W = { camera: null, onframe: null, tell: null };
  var solid = C.pipe(layout, 'mesh', 'solid', [{ arrayStride: 28, attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x3' }, { shaderLocation: 1, offset: 12, format: 'float32x3' }, { shaderLocation: 2, offset: 24, format: 'unorm8x4' }] }]), puff = C.pipe(layout, 'dust', 'puff', [{ arrayStride: 20, stepMode: 'instance', attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x4' }, { shaderLocation: 1, offset: 16, format: 'unorm8x4' }] }]);
  var len = function (a) { return Math.hypot(a[0], a[1], a[2]); }, mul = function (a, k) { return [a[0] * k, a[1] * k, a[2] * k]; }, dot = function (a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }, sub = function (a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }, cross = function (a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; };
  // ---- the ground
  // a flat frame at a place: put(x, y, z) gives the place in the world, take(p) the way back, turn(v) turns a direction into the world's
  W.frame = function (at) { var u = mul(at, 1 / len(at)), e = Math.abs(u[1]) > 0.999 ? cross([1, 0, 0], u) : cross([0, 1, 0], u); e = mul(e, 1 / len(e)); var n = cross(u, e); return { at: at.slice(), east: e, up: u, north: n,
    turn: function (v) { return [0, 1, 2].map(function (i) { return e[i] * v[0] + u[i] * v[1] + n[i] * v[2]; }); }, put: function (x, y, z) { return [0, 1, 2].map(function (i) { return at[i] + e[i] * x + u[i] * y + n[i] * z; }); }, take: function (p) { var d = sub(p, at); return [dot(d, e), dot(d, u), dot(d, n)]; } }; };
  W.place = function (lat, lon, high) { var a = lat * Math.PI / 180, o = lon * Math.PI / 180, r = PR + (high || 0); return [Math.cos(a) * Math.cos(o) * r, Math.sin(a) * r, -Math.cos(a) * Math.sin(o) * r]; };
  // heights over the sea and depths of water under many places (x, y, z of each): in portions, for the same worker plans the pictures
  W.heights = async function (p) { var h = new Float64Array(p.length / 3), deep = new Float64Array(h.length), ms = 0; for (var i = 0; i < h.length; i += 256) { var d = await C.ask({ ground: Float64Array.from(p.slice(i * 3, (i + 256) * 3)) }); ms += d.ms; for (var j = 0; j < d.ground.length / 2; j++) { h[i + j] = d.ground[j * 2]; deep[i + j] = d.ground[j * 2 + 1]; } } return { height: h, water: deep, ms: ms }; };
  W.height = async function (lat, lon) { return (await W.heights(W.place(lat, lon))).height[0]; };
  // a square of ground around a place, to be asked at once and as often as one likes: heights every `step` metres, trunks and boulders as upright cylinders
  W.land = async function (at, reach, step) {
    step = step || 1; var n = Math.ceil(reach / step), m = 2 * n + 1, f0 = W.frame(mul(at, PR / len(at))), P = new Float64Array(m * m * 3), i, j, k; if (m > 513) throw new Error('world.land: more than 513 points across');
    for (j = 0; j < m; j++) for (i = 0; i < m; i++) P.set(f0.put((i - n) * step, 0, (j - n) * step), (j * m + i) * 3);
    var g = await W.heights(P), s = (await C.ask({ ground: new Float64Array(0), solids: Float64Array.from(at), reach: reach })).solids, base = g.height[n * m + n], f = W.frame(mul(at, (PR + base) / len(at))), Y = new Float32Array(m * m), solids = [];
    for (j = 0; j < m; j++) for (i = 0; i < m; i++) { var x = (i - n) * step, z = (j - n) * step; Y[j * m + i] = g.height[j * m + i] - base - (x * x + z * z) / (2 * PR); }
    for (k = 0; k < s.length; k += 5) { var c = f.take([s[k], s[k + 1], s[k + 2]]); solids.push({ x: c[0], y: c[1], z: c[2], r: s[k + 3], top: c[1] + s[k + 4] }); }
    var L = { frame: f, reach: n * step, step: step, solids: solids, ms: g.ms };
    L.inside = function (x, z) { return Math.abs(x) <= n * step && Math.abs(z) <= n * step; };
    L.height = function (x, z) { var a = Math.min(m - 1.001, Math.max(0, x / step + n)), b = Math.min(m - 1.001, Math.max(0, z / step + n)), i = Math.floor(a), j = Math.floor(b), q = j * m + i; a -= i; b -= j; return (Y[q] * (1 - a) + Y[q + 1] * a) * (1 - b) + (Y[q + m] * (1 - a) + Y[q + m + 1] * a) * b; };
    L.water = function (x, z) { var i = Math.round(Math.min(n, Math.max(-n, x / step))) + n, j = Math.round(Math.min(n, Math.max(-n, z / step))) + n; return g.water[j * m + i]; };
    L.normal = function (x, z) { var a = (L.height(x - step, z) - L.height(x + step, z)) / (2 * step), b = (L.height(x, z - step) - L.height(x, z + step)) / (2 * step), l = Math.hypot(a, 1, b); return [a / l, 1 / l, b / l]; };
    // a ball: does it touch the ground or a solid, how deep, and which way is out
    L.touch = function (x, y, z, r) { var N = L.normal(x, z), o = { hit: false, deep: 0, normal: N, height: L.height(x, z), solid: null }, d = r - (y - o.height) * N[1]; if (d > 0) { o.hit = true; o.deep = d; }
      solids.forEach(function (s) { var dx = x - s.x, dz = z - s.z, l = Math.hypot(dx, dz), over = y - s.top, e; if (l >= s.r + r || over >= r || y + r < s.y) return; if (over > 0 && l > s.r) { var q = Math.hypot(l - s.r, over); e = r - q; if (e > o.deep) { o.hit = true; o.deep = e; o.solid = s; o.normal = [dx / l * (l - s.r) / q, over / q, dz / l * (l - s.r) / q]; } return; }
        e = over > 0 ? r - over : s.r + r - l; if (e > o.deep) { o.hit = true; o.deep = e; o.solid = s; o.normal = over > 0 || l < 1e-6 ? [0, 1, 0] : [dx / l, 0, dz / l]; } }); return o; };
    // a ray from (x, y, z) along (a, b, c), at most `far` metres: {t, solid} or null
    L.ray = function (x, y, z, a, b, c, far) { var l = Math.hypot(a, b, c), best = null, was = 0; a /= l; b /= l; c /= l; var gap = function (t) { return y + b * t - L.height(x + a * t, z + c * t); };
      solids.forEach(function (s) { var dx = x - s.x, dz = z - s.z, A = a * a + c * c, B = dx * a + dz * c, D = B * B - A * (dx * dx + dz * dz - s.r * s.r), t; if (A > 1e-12 && D >= 0) { t = (-B - Math.sqrt(D)) / A; if (t >= 0 && t <= far && y + b * t <= s.top && y + b * t >= s.y && (!best || t < best.t)) best = { t: t, solid: s }; } if (b < 0 && y > s.top) { t = (s.top - y) / b; if (t <= far && Math.hypot(dx + a * t, dz + c * t) <= s.r && (!best || t < best.t)) best = { t: t, solid: s }; } });
      if (gap(0) <= 0) return { t: 0, solid: null }; for (var t = 0; t < far;) { t = Math.min(far, t + step / 2); if (!L.inside(x + a * t, z + c * t) || best && was > best.t) break; if (gap(t) <= 0) { for (var i = 0; i < 20; i++) { var h = (was + t) / 2; if (gap(h) <= 0) t = h; else was = h; } if (!best || t < best.t) best = { t: t, solid: null }; break; } was = t; } return best; };
    return L;
  };
  // ---- things to draw
  // corners: x, y, z, then the way the side faces (3), then red, green, blue (0 to 1, as on a screen); three corners are a triangle
  W.mesh = function (v) { var n = v.length / 9, b = new ArrayBuffer(n * 28), f = new Float32Array(b), c = new Uint8Array(b); for (var i = 0; i < n; i++) { for (var k = 0; k < 6; k++) f[i * 7 + k] = v[i * 9 + k]; for (k = 0; k < 3; k++) c[i * 28 + 24 + k] = Math.round(v[i * 9 + 6 + k] * 255); c[i * 28 + 27] = 255; } var o = dev.createBuffer({ size: b.byteLength, usage: U.VERTEX | U.COPY_DST }); dev.queue.writeBuffer(o, 0, b); return { buffer: o, n: n }; };
  W.box = function (x, y, z, c) { var v = []; [[0, 1, 2], [1, 2, 0], [2, 0, 1]].forEach(function (a) { [-1, 1].forEach(function (s) { [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]].forEach(function (q) { var p = [0, 0, 0], n = [0, 0, 0], h = [x / 2, y / 2, z / 2]; p[a[0]] = s * h[a[0]]; n[a[0]] = s; p[a[1]] = q[0] * h[a[1]]; p[a[2]] = q[1] * h[a[2]]; v.push.apply(v, p.concat(n, c)); }); }); }); return W.mesh(v); };
  // for the next picture only, so once in every onframe. how: {at: place in the world, x, y, z: its axes (length = scale), glow: shines by itself}
  W.drawMesh = function (m, how) { if (list.length < MOST) list.push({ pipe: solid, buffer: m.buffer, n: m.n, how: how }); };
  W.dust = function (most) { return { buffer: dev.createBuffer({ size: most * 20, usage: U.VERTEX | U.COPY_DST }), most: most, room: new ArrayBuffer(most * 20) }; };
  // specks: x, y, z, radius, red, green, blue, how dense (0 to 1) of each, in the frame `how`
  W.drawDust = function (d, specks, how) { var n = Math.min(d.most, specks.length / 8), f = new Float32Array(d.room), c = new Uint8Array(d.room); if (!n || list.length >= MOST) return; for (var i = 0; i < n; i++) for (var k = 0; k < 4; k++) { f[i * 5 + k] = specks[i * 8 + k]; c[i * 20 + 16 + k] = Math.round(Math.min(1, Math.max(0, specks[i * 8 + 4 + k])) * 255); } dev.queue.writeBuffer(d.buffer, 0, d.room, 0, n * 20); list.push({ pipe: puff, buffer: d.buffer, n: n, how: how, specks: true }); };
  // ---- asked by splats.js: before a picture, in its first pass, and when another world comes
  var last = 0;
  function before(cam) { var t = performance.now(), dt = Math.min(0.1, (t - last) / 1000); last = t; W.camera = { at: Array.from(cam.pos), ahead: Array.from(cam.fwd), right: Array.from(cam.rgt), up: Array.from(cam.up), zenith: Array.from(cam.zen) }; list = []; if (demo) demo(W.camera, dt); if (W.onframe) W.onframe(W.camera, dt);
    list.forEach(function (o, i) { var h = o.how, a = i * 64, d = sub(h.at, W.camera.at), ax = [h.x || [1, 0, 0], h.y || [0, 1, 0], h.z || [0, 0, 1]]; data.set([d[0], d[1], d[2], h.glow ? 1 : 0], a); ax.forEach(function (v, k) { data.set([v[0], v[1], v[2], 0], a + 4 + k * 4); }); }); if (list.length) dev.queue.writeBuffer(things, 0, data, 0, list.length * 64); }
  function draw(g) { list.forEach(function (o, i) { g.setPipeline(o.pipe); g.setBindGroup(1, group, [i * 256]); g.setVertexBuffer(0, o.buffer); if (o.specks) g.draw(3, o.n); else g.draw(o.n); }); }
  function away() { if (W.onaway) W.onaway(); era++; spot = null; W.camera = null; }
  // ---- the example
  var demo = null, spot = null, era = 0, turn = 0, box = null, dust = null, specks = null;
  if (new URLSearchParams(location.search).get('demo') === 'mesh') demo = function (cam, dt) {
    if (!box) { box = W.box(1.5, 1.5, 1.5, [0.85, 0.35, 0.12]); dust = W.dust(200); }
    // the ground ahead, once, and again when he has gone far
    if (!spot || spot.L && len(sub(spot.L.frame.at, cam.at)) > 300) { var f = W.frame(cam.at), a = f.take([0, 1, 2].map(function (i) { return cam.at[i] + cam.ahead[i]; })), l = Math.hypot(a[0], a[2]) || 1, mine = era; var here = spot = { L: null }; W.land(f.put(a[0] / l * 7, 0, a[2] / l * 7), 24, 1).then(function (L) { if (mine === era) here.L = L; }, function (e) { console.error(e); });
      specks = Array.from({ length: 200 }, function () { return { x: Math.random() * 16 - 8, z: Math.random() * 16 - 8, y: Math.random() * 3, v: 0.2 + Math.random() * 0.5, r: 0.015 + Math.random() * 0.04 }; }); }
    var L = spot.L; if (!L) return; turn += dt; var c = Math.cos(turn), s = Math.sin(turn), F = L.frame, low = Math.min(L.height(0, 0), L.height(1, 0), L.height(-1, 0), L.height(0, 1), L.height(0, -1)); C.state.demo = { height: L.height(0, 0), solids: L.solids.length, ms: L.ms };
    W.drawMesh(box, { at: F.put(0, low + 0.75, 0), x: F.turn([c, 0, -s]), y: F.up, z: F.turn([s, 0, c]) });
    // the wind carries the dust; what touches the ground goes up again
    var A = []; specks.forEach(function (p) { p.x += dt * 1.2; if (p.x > 8) p.x -= 16; p.y -= p.v * dt; var h = L.height(p.x, p.z); if (p.y < 0.05) p.y = 3; A.push(p.x, h + p.y, p.z, p.r, 0.80, 0.72, 0.58, 0.8); }); W.drawDust(dust, A, { at: F.at, x: F.east, y: F.up, z: F.north });
  };
  W.before = before; W.draw = draw; W.away = away; return W;
}
