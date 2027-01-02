// what a game puts into the page of the splats (docs/WEBGPU-SPLATS.md): window.world. Questions about the ground, answered by the worker that plans;
// meshes and dust, drawn into the same picture. Places are metres from the middle of the planet, in double precision (plain numbers); near a place a
// flat frame is easier: x east, y up, z north. The examples, ?demo=mesh and others, are in examples.js
function SCENE(C) {
  var dev = C.dev, PR = C.PR, MOST = 256, U = GPUBufferUsage, layout = C.room(64, 4), things = dev.createBuffer({ size: MOST * 256, usage: U.UNIFORM | U.COPY_DST }), group = dev.createBindGroup({ layout: layout, entries: [{ binding: 4, resource: { buffer: things, size: 64 } }] }), list = [], data = new Float32Array(MOST * 64), W = { camera: null, onframe: null, eye: null, fov: null, filter: null, clear: [], see: null, own: new Float32Array(512), dev: dev, mod: C.mod, pipe: null, onthings: null };
  // a pipeline of the program's own for the picture of the meshes, as the two here; onthings(pass) draws with it
  W.pipe = function (group, vs, fs, buffers) { return C.pipe(group, vs, fs, buffers, { format: 'rgba32uint' }); };
  var solid = W.pipe(layout, 'mesh', 'solid', [{ arrayStride: 28, attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x3' }, { shaderLocation: 1, offset: 12, format: 'float32x3' }, { shaderLocation: 2, offset: 24, format: 'unorm8x4' }] }]), puff = W.pipe(layout, 'dust', 'puff', [{ arrayStride: 20, stepMode: 'instance', attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x4' }, { shaderLocation: 1, offset: 16, format: 'unorm8x4' }] }]);
  var len = function (a) { return Math.hypot(a[0], a[1], a[2]); }, mul = function (a, k) { return [a[0] * k, a[1] * k, a[2] * k]; }, dot = function (a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }, sub = function (a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }, cross = function (a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; };
  // ---- the ground
  // a flat frame at a place: put(x, y, z) gives the place in the world, take(p) the way back, turn(v) turns a direction into the world's
  W.frame = function (at) { var u = mul(at, 1 / len(at)), e = Math.abs(u[1]) > 0.999 ? cross([1, 0, 0], u) : cross([0, 1, 0], u); e = mul(e, 1 / len(e)); var n = cross(u, e); return { at: at.slice(), east: e, up: u, north: n,
    turn: function (v) { return [0, 1, 2].map(function (i) { return e[i] * v[0] + u[i] * v[1] + n[i] * v[2]; }); }, put: function (x, y, z) { return [0, 1, 2].map(function (i) { return at[i] + e[i] * x + u[i] * y + n[i] * z; }); }, take: function (p) { var d = sub(p, at); return [dot(d, e), dot(d, u), dot(d, n)]; } }; };
  W.place = function (lat, lon, high) { var a = lat * Math.PI / 180, o = lon * Math.PI / 180, r = PR + (high || 0); return [Math.cos(a) * Math.cos(o) * r, Math.sin(a) * r, -Math.cos(a) * Math.sin(o) * r]; };
  // heights over the sea and depths of water under many places (x, y, z of each): in portions, for the same worker plans the pictures
  W.heights = async function (p) { var h = new Float64Array(p.length / 3), deep = new Float64Array(h.length), ms = 0; for (var i = 0; i < h.length; i += 256) { var d = await C.ask({ ground: Float64Array.from(p.slice(i * 3, (i + 256) * 3)) }); ms += d.ms; for (var j = 0; j < d.ground.length / 2; j++) { h[i + j] = d.ground[j * 2]; deep[i + j] = d.ground[j * 2 + 1]; } } return { height: h, water: deep, ms: ms }; };
  W.height = async function (lat, lon) { return (await W.heights(W.place(lat, lon))).height[0]; };
  // a function of your own in the program (export func in a .src, build-planet-web.py --with), whole numbers in and out. Only the copy that plans the pictures
  // hears it: it is for questions, not for changes of the land
  W.call = async function (name) { var c = (await C.ask({ ground: new Float64Array(0), call: Array.from(arguments) })).call; if (!c.there) throw new Error('world.call: the program has no ' + name); return c.r; };
  // where to begin: an even, dry place with a view, always the same one for the same question in the same world. turn: another one; land: 'any', 'green',
  // 'dry' or 'snow'; hills: with mountains behind. {at, rise}, or null: this world has none
  W.spot = async function (o) { o = o || {}; var land = ['any', 'green', 'dry', 'snow'].indexOf(o.land || 'any'); if (land < 0) throw new Error('world.spot: land is any, green, dry or snow'); return found([1, o.turn || 0, land, o.hills ? 1 : 0]); };
  // an even, dry place (r metres around, differing by at most `rise`) between `from` and `to` metres from a place, to which one can walk straight, or the
  // best there is: {at, rise, steep: the steepest of the way, height by length}; null: water all around
  W.walkto = function (at, o) { o = o || {}; return found([2, at[0], at[1], at[2], o.from || 20, o.to || 80, o.r || 3, o.rise === undefined ? 1 : o.rise]); };
  var found = async function (q) { var d = await C.ask({ ground: new Float64Array(0), find: q }), a = d.find, u = [a[0], a[1], a[2]]; return a[3] < 0 ? null : { at: mul(u, PR + (await W.heights(mul(u, PR))).height[0]), rise: a[3], steep: a[4] }; };
  // the time of day: local solar time (6 sunrise, 12 noon, 18 sunset) at a place, without one where the picture is taken. The light is that of the new
  // hour in the next picture; shadows follow brick by brick, the nearest first (picture(...).late: how many are still to come). Without h: what time it is
  W.hour = async function (h, at) { at = at || W.camera && W.camera.at; if (!at) throw new Error('world.hour: no picture yet, so say where'); return (await C.ask({ ground: new Float64Array(0), hour: Float64Array.from([at[0], at[1], at[2], h === undefined ? -1 : (h % 24 + 24) % 24]) })).hour; };
  // one's own changes to the land around a place: roads, yards, pads for houses (docs/WEBGPU-SPLATS.md). f: a frame; list: what changes, in x, y, z of it
  W.shape = async function (f, list, looks) {
    var u0 = f.up, h0 = len(f.at) - PR, south = mul(f.north, -1), A = [Math.min(1700, list.length), f.at[0], f.at[1], f.at[2]].concat(f.east, u0, south, [h0, 0, 0]), put = function (p) { var q = f.put(p[0], p[1], p[2]), l = len(q), k = (PR + h0) / dot(q, u0); return [dot(q, f.east) * k, l - PR, dot(q, south) * k]; };
    while (A.length < 32) A.push(0); for (var i = 0; i < 12; i++) { var s = (looks || [])[i] || {}, c = s.colour || [0, 0, 0]; A = A.concat(c, s.second || c, [s.patches || 2.6, s.tracks || 0, s.wide || 0.5, s.stones || 0, s.green || 0, s.grass ? 1 : 0]); }
    var out = new Float64Array(176 + A[0] * 14); out.set(A); list.slice(0, 1700).forEach(function (e, i) { var box = e.box || e.shade, a = put(box || e.line), b = box ? [e.hx, e.yaw || 0, e.hz] : put(e.line.slice(3)); out.set([e.shade ? 0 : e.look || 0].concat(a, b, [box ? 0 : e.half, e.soft || 0, e.shade ? 0 : e.level === undefined ? 1 : e.level, e.shade ? 2 : box ? 1 : 0, e.shade ? e.tall || 0 : e.under ? 1 : 0]), 176 + i * 14); });
    await C.reshape(out); };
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
  // the ground around somebody who moves, kept so that it can be asked at once: squares of 8 m with a height every half metre, water, trunks and solids of
  // your own. f: a frame (world.frame, or your own with at, put, take, turn); o: where it begins (x, z), reach (20 m), step (0.5: what one steps up), tall
  // (1.8: what fits under things). The rules of the walk are those of walk.src and games/patch/land.src. docs/WEBGPU-SPLATS.md (l)
  W.around = async function (f, o) {
    o = o || {}; var SIDE = 8, M = 17, reach = o.reach || 20, step = o.step === undefined ? 0.5 : o.step, tall = o.tall || 1.8, tiles = new Map(), era = 0, busy = false, px = o.x || 0, pz = o.z || 0, tx = 0, tz = 0, asking = false, G = { frame: f, trunks: [], solids: [], hit: 0 };
    // yaw goes from east to north, whichever way the frame's z runs
    var ax = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map(function (v) { return f.turn(v); }), hand = dot(cross(ax[1], ax[0]), ax[2]) < 0 ? -1 : 1;
    function wanted(x, z, far, have) { var l = [], n = Math.ceil(far / SIDE), a = Math.floor(x / SIDE), b = Math.floor(z / SIDE); for (var j = b - n; j <= b + n; j++) for (var i = a - n; i <= a + n; i++) { var d = Math.hypot((i + 0.5) * SIDE - x, (j + 0.5) * SIDE - z); if (d < far + SIDE * 0.71 && !have.has(i + ',' + j)) l.push({ i: i, j: j, d: d }); } return l.sort(function (p, q) { return p.d - q.d; }); }
    async function squares(l) {
      var P = new Float64Array(l.length * M * M * 3), k = 0; l.forEach(function (t) { for (var b = 0; b < M; b++) for (var a = 0; a < M; a++, k += 3) P.set(f.put(t.i * SIDE + a * 0.5, 0, t.j * SIDE + b * 0.5), k); });
      var h = await W.heights(P); return l.map(function (t, n) { var y = new Float32Array(M * M), w = new Float32Array(M * M); for (var q = 0; q < M * M; q++) { var i = n * M * M + q, p = [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]; y[q] = f.take(mul(p, (PR + h.height[i]) / len(p)))[1]; w[q] = h.water[i]; } return [t.i + ',' + t.j, { y: y, water: w }]; });
    }
    async function stems(x, z) { var s = (await C.ask({ ground: new Float64Array(0), solids: Float64Array.from(f.put(x, 0, z)), reach: Math.ceil(reach) + 25 })).solids, l = []; for (var k = 0; k < s.length; k += 5) { var c = f.take([s[k], s[k + 1], s[k + 2]]); l.push({ x: c[0], y: c[1], z: c[2], r: s[k + 3], top: c[1] + s[k + 4] }); } return l; }
    // all of it anew, after world.shape or a change of world.clear. What was known stays until the new is there
    G.again = async function () { var mine = ++era, x = px, z = pz, r = await Promise.all([squares(wanted(x, z, reach, new Map())), stems(x, z)]); if (mine !== era) return; tiles = new Map(r[0]); G.trunks = r[1]; tx = x; tz = z; busy = asking = false; };
    // in every picture: who is at (x, z) and moves with (vx, vz) metres a second. What lies ahead comes first, three squares at a time: the same worker plans the pictures
    G.follow = function (x, z, vx, vz) {
      vx = vx || 0; vz = vz || 0; px = x; pz = z; var mine = era, l = busy ? [] : wanted(x + vx, z + vz, reach + Math.hypot(vx, vz), tiles).slice(0, 3);
      if (l.length) { busy = true; squares(l).then(function (r) { if (mine !== era) return; r.forEach(function (t) { tiles.set(t[0], t[1]); }); busy = false; }, function () { if (mine === era) busy = false; }); }
      if (!asking && Math.hypot(x - tx, z - tz) > 12) { asking = true; stems(x + vx, z + vz).then(function (r) { if (mine !== era) return; G.trunks = r; tx = x; tz = z; asking = false; }, function () { if (mine === era) asking = false; }); }
      if (tiles.size > 600) tiles.forEach(function (t, k) { var q = k.split(','); if (Math.hypot((+q[0] + 0.5) * SIDE - x, (+q[1] + 0.5) * SIDE - z) > Math.max(100, reach * 3)) tiles.delete(k); });
    };
    var tile = function (x, z) { return tiles.get(Math.floor(x / SIDE) + ',' + Math.floor(z / SIDE)); }, part = function (v) { return (v / SIDE - Math.floor(v / SIDE)) * (M - 1); };
    G.knows = function (x, z) { return !!tile(x, z); };
    // height in the frame, depth of the water, the way the ground faces. Where nothing is known yet: undefined
    G.height = function (x, z) { var t = tile(x, z); if (!t) return undefined; var a = part(x), b = part(z), i = Math.min(M - 2, Math.floor(a)), j = Math.min(M - 2, Math.floor(b)), q = j * M + i, y = t.y; a -= i; b -= j; return (y[q] * (1 - a) + y[q + 1] * a) * (1 - b) + (y[q + M] * (1 - a) + y[q + M + 1] * a) * b; };
    G.water = function (x, z) { var t = tile(x, z); return t ? t.water[Math.round(part(z)) * M + Math.round(part(x))] : undefined; };
    G.normal = function (x, z) { var e = 0.5, h = [G.height(x - e, z), G.height(x + e, z), G.height(x, z - e), G.height(x, z + e)]; if (h.indexOf(undefined) >= 0) return undefined; var a = h[0] - h[1], b = h[2] - h[3], l = Math.hypot(a, 1, b); return [a / l, 1 / l, b / l]; };
    // how deep a circle stands in a solid, and the way out: [x, z, deep]
    function inside(s, x, z, r) {
      var dx = x - s.x, dz = z - s.z; if (s.hx === undefined) { var d = Math.hypot(dx, dz); return d < 1e-6 ? [1, 0, s.r + r] : [dx / d, dz / d, s.r + r - d]; }
      var c = Math.cos(s.yaw || 0), n = Math.sin(s.yaw || 0) * hand, a = dx * c + dz * n, b = dz * c - dx * n, ex = Math.abs(a) - s.hx, ez = Math.abs(b) - s.hz, sa = a < 0 ? -1 : 1, sb = b < 0 ? -1 : 1, u, v, deep;
      if (ex > 0 && ez > 0) { var l = Math.hypot(ex, ez); u = ex / l * sa; v = ez / l * sb; deep = r - l; } else if (ex > ez) { u = sa; v = 0; deep = r - ex; } else { u = 0; v = sb; deep = r - ez; }
      return [u * c - v * n, u * n + v * c, deep];
    }
    // what one stands on at (x, z) with the feet at y: the ground, or the top of a solid with stand: true that is not more than a step higher
    G.floor = function (x, z, y) { var best = G.height(x, z); G.solids.forEach(function (s) { var h = s.floor ? s.floor(x, z, y) : s.stand && inside(s, x, z, 0)[2] >= 0 ? s.top : undefined; if (h !== undefined && (y === undefined || h <= y + step) && !(h <= best)) best = h; }); return best; };
    function worst(x, z, r, y) { var w = null, see = function (e) { if (e && e[2] > 0 && (!w || e[2] > w[2])) w = e; }, all = function (s) { if (s.push) see(s.push(x, z, r, y)); else if (s.x !== undefined && (y === undefined || (s.top === undefined || s.top > y + step) && !(s.low >= y + tall))) see(inside(s, x, z, r)); }; G.trunks.forEach(all); G.solids.forEach(all); return w; }
    // a circle of radius r with the feet at y is pushed out of what it stands in: [x, z]; hit: how deep it was
    G.push = function (x, z, r, y) { G.hit = 0; for (var i = 0; i < 4; i++) { var w = worst(x, z, r, y); if (!w) break; G.hit = Math.max(G.hit, w[2]); x += w[0] * (w[2] + 0.002); z += w[1] * (w[2] + 0.002); } return [x, z]; };
    // from (x, y, z) by (dx, dz): where one really gets, sliding along things, never through them, and not onto ground that is not known yet. {x, y, z, hit}: y is the
    // floor there, hit how deep he ran into something. Short steps, or a fast one jumps over a trunk; in deep water 0.4 of the way
    G.walk = function (x, y, z, dx, dz, r) {
      r = r || 0.35; var slow = G.water(x, z) > 1.2 ? 0.4 : 1, n = Math.floor(Math.hypot(dx, dz) * slow / Math.min(0.25, r)) + 1, hit = 0; dx *= slow / n; dz *= slow / n;
      for (var i = 0; i < n; i++) { var p = G.push(x + dx, z + dz, r, y), h; hit = Math.max(hit, G.hit); if (worst(p[0], p[1], r - 0.001, y) && !worst(x, z, r - 0.001, y)) break; h = G.floor(p[0], p[1], y); if (h === undefined) break; x = p[0]; z = p[1]; y = h; }
      return { x: x, y: y, z: z, hit: hit };
    };
    await G.again(); return G;
  };
  // ---- things to draw
  // corners: x, y, z, then the way the side faces (3), then red, green, blue (0 to 1, as on a screen); three corners are a triangle. per = 10: one
  // number more, the kind of the surface (0 dull, 7 shines by itself, 8 to 255 for the program's at_light)
  W.mesh = function (v, per) { per = per || 9; var n = v.length / per, b = new ArrayBuffer(n * 28), f = new Float32Array(b), c = new Uint8Array(b); for (var i = 0; i < n; i++) { for (var k = 0; k < 6; k++) f[i * 7 + k] = v[i * per + k]; for (k = 0; k < 3; k++) c[i * 28 + 24 + k] = Math.round(v[i * per + 6 + k] * 255); c[i * 28 + 27] = per > 9 ? v[i * per + 9] : 0; } var o = dev.createBuffer({ size: b.byteLength, usage: U.VERTEX | U.COPY_DST }); dev.queue.writeBuffer(o, 0, b); return { buffer: o, n: n }; };
  W.box = function (x, y, z, c) { var v = []; [[0, 1, 2], [1, 2, 0], [2, 0, 1]].forEach(function (a) { [-1, 1].forEach(function (s) { [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]].forEach(function (q) { var p = [0, 0, 0], n = [0, 0, 0], h = [x / 2, y / 2, z / 2]; p[a[0]] = s * h[a[0]]; n[a[0]] = s; p[a[1]] = q[0] * h[a[1]]; p[a[2]] = q[1] * h[a[2]]; v.push.apply(v, p.concat(n, c)); }); }); }); return W.mesh(v); };
  // for the next picture only, so once in every onframe. how: {at: place in the world, x, y, z: its axes (length = scale), glow: shines by itself,
  // kind: of all of it, tint: [r, g, b] its colours times these}
  W.drawMesh = function (m, how) { if (list.length < MOST) list.push({ pipe: solid, buffer: m.buffer, n: m.n, how: how }); };
  W.dust = function (most) { return { buffer: dev.createBuffer({ size: most * 20, usage: U.VERTEX | U.COPY_DST }), most: most, room: new ArrayBuffer(most * 20) }; };
  // specks: x, y, z, radius, red, green, blue, how dense (0 to 1) of each, in the frame `how`
  W.drawDust = function (d, specks, how) { var n = Math.min(d.most, specks.length / 8), f = new Float32Array(d.room), c = new Uint8Array(d.room); if (!n || list.length >= MOST) return; for (var i = 0; i < n; i++) for (var k = 0; k < 4; k++) { f[i * 5 + k] = specks[i * 8 + k]; c[i * 20 + 16 + k] = Math.round(Math.min(1, Math.max(0, specks[i * 8 + 4 + k])) * 255); } dev.queue.writeBuffer(d.buffer, 0, d.room, 0, n * 20); list.push({ pipe: puff, buffer: d.buffer, n: n, how: how, specks: true }); };
  // soft plates over the finished picture: smoke, rain, glows. 12 numbers each: x, y, z, size, then red, green, blue of the light it adds and how much
  // of what is behind it takes away (0 to 1, as on a screen), then the shape: 0 smoke (turned by, seed), 1 a glow (turned by), 2 a line, 3 a beam that
  // fades along its way (both: half of its length as x, y, z; size is half its width). how: {at, x, y, z} as for a mesh
  W.drawPlates = function (a, how) { soft.push([a, how]); };
  var soft = [], PLATES = 4096, PF = new Float32Array(PLATES * 12), cloth = new Float32Array(PLATES * 12), ranks = new Float32Array(PLATES), order = [], plates = 0, pbuf = null, ppipe, play, pgroup, pdepth = null;
  function gather() {
    plates = 0; soft.forEach(function (s) { var a = s[0], h = s[1], o = sub(h.at, W.camera.at), X = h.x || [1, 0, 0], Y = h.y || [0, 1, 0], Z = h.z || [0, 0, 1], big = len(X);
      for (var i = 0; i + 12 <= a.length && plates < PLATES; i += 12, plates++) { var q = plates * 12; for (var k = 0; k < 12; k++) cloth[q + k] = a[i + k]; cloth[q + 3] *= big; for (k = 0; k < 3; k++) { cloth[q + k] = o[k] + X[k] * a[i] + Y[k] * a[i + 1] + Z[k] * a[i + 2]; if (a[i + 8] > 1.5) cloth[q + 9 + k] = X[k] * a[i + 9] + Y[k] * a[i + 10] + Z[k] * a[i + 11]; } ranks[plates] = cloth[q] * cloth[q] + cloth[q + 1] * cloth[q + 1] + cloth[q + 2] * cloth[q + 2]; } });
    soft = []; if (!plates) return; order.length = plates; for (var i = 0; i < plates; i++) order[i] = i; order.sort(function (a, b) { return ranks[b] - ranks[a]; }); for (i = 0; i < plates; i++) PF.set(cloth.subarray(order[i] * 12, order[i] * 12 + 12), i * 12);
    if (!pbuf) { var mix = { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' }, v = function (i) { return { shaderLocation: i, offset: i * 16, format: 'float32x4' }; }; pbuf = dev.createBuffer({ size: PLATES * 48, usage: U.VERTEX | U.COPY_DST }); play = dev.createBindGroupLayout({ entries: [{ binding: 5, visibility: 2, texture: { sampleType: 'unfilterable-float' } }] });
      ppipe = C.pipe(play, 'plate', 'soften', [{ arrayStride: 48, stepMode: 'instance', attributes: [v(0), v(1), v(2)] }], { format: C.format, blend: { color: mix, alpha: mix } }, 'over'); }
    dev.queue.writeBuffer(pbuf, 0, PF, 0, plates * 12);
  }
  // ---- asked by splats.js: the eye of the program for the next plan: place, ahead, up
  W.look = function () { return W.eye && Float64Array.from(W.eye.at.concat(W.eye.ahead, W.eye.up || W.eye.at)); };
  // the places without plants, as the planner wants them: the same array as long as nothing changes
  var clear = new Float64Array(0), held = 0, K = null;
  W.cleared = function () { var n = Math.min(32, W.clear.length), same = clear.length === n * 4; for (var i = 0; i < n; i++) { var c = W.clear[i], q = [c.at[0], c.at[1], c.at[2], c.r]; for (var k = 0; k < 4; k++) if (same && clear[i * 4 + k] !== q[k]) same = false; } if (!same) { clear = new Float64Array(n * 4); for (i = 0; i < n; i++) clear.set([W.clear[i].at[0], W.clear[i].at[1], W.clear[i].at[2], W.clear[i].r], i * 4); } return clear; };
  // the same for the shader, seen from the eye: U[at] the line, then the places. When they change, what was hidden before may not be now
  W.keep = function (eye, U, at) { var now = W.cleared(), s = W.see; if (now !== held || !K !== !s) C.blind(); held = now; for (var i = 0; i < now.length; i += 4) { for (var k = 0; k < 3; k++) U[at + 4 + i + k] = now[i + k] - eye[k]; U[at + 7 + i] = now[i + 3] * now[i + 3]; }
    K = s ? { to: sub(s.at, eye), r: s.r || 1.5 } : null; if (K) { K.l = len(K.to) || 1; U.set([K.to[0], K.to[1], K.to[2], K.r], at); } N = now.length / 4; near = U.slice(at + 4, at + 4 + now.length); };
  var N = 0, near = null; W.count = function () { return N; };
  // is a brick (its middle from the eye, how far it reaches) near one of them: bit 0, or near the line: bit 1
  W.near = function (o, far) { var b = 0, u = W.camera ? W.camera.zenith : null; for (var i = 0; i < N && !b; i++) { var d = [o[0] - near[i * 4], o[1] - near[i * 4 + 1], o[2] - near[i * 4 + 2]], h = u ? dot(d, u) : 0; if (Math.sqrt(Math.max(0, dot(d, d) - h * h)) < far * 1.5 + Math.sqrt(near[i * 4 + 3])) b = 1; } if (K) { var t = Math.min(1, Math.max(0, dot(o, K.to) / (K.l * K.l))); if (len(sub(o, mul(K.to, t))) < far + K.r * 1.2) b |= 2; } return b; };
  // ---- a filter over the finished picture: world.filter = a name of these, or { name, and what shall be different }; null: none. All numbers 0 to 1:
  // strength (0: the picture as it is), stroke (length, as a share of the picture's height), edges (how little colour runs over an edge), warmth (below 0: cold), relief
  // (how thick the paint is), meshes (how much they are painted as well: strokes stand still in the world, so on what moves they would slide)
  W.filters = { painting: { strength: 1, stroke: 0.14, edges: 0.8, warmth: 0.4, relief: 0.7, meshes: 0 }, broad: { strength: 1, stroke: 0.24, edges: 0.55, warmth: 0.6, relief: 1, meshes: 0.5 } };
  var ground = null, FF = new Float32Array(112);
  // for splats.js: the numbers of filter.wgsl for an eye, or null
  W.painted = function (pos, want) {
    var w = want || W.filter; if (!w) return null; var name = typeof w === 'string' ? w : w.name || 'painting', s = W.filters[name]; if (!s) throw new Error('world.filter: there is no ' + name + ', only ' + Object.keys(W.filters).join(', ')); if (typeof w === 'object') s = Object.assign({}, s, w); if (!(s.strength > 0)) return null;
    // the strokes lie in a flat frame, a new one only after 20 km
    if (!ground || len(sub(pos, ground.at)) > 20000) ground = W.frame(Array.from(pos)); var q = ground.take(pos), one = function (v, a) { return Math.min(1, Math.max(a || 0, +v || 0)); };
    FF.set(ground.east, 0); FF.set(ground.up, 4); FF.set(ground.north, 8); FF[3] = one(s.strength); FF[7] = one(s.stroke, 0.02); FF[11] = one(s.edges); FF.set([one(s.warmth, -1), one(s.relief), one(s.meshes), 0.125], 12);
    for (var i = 0; i < 24; i++) { var g = 0.125 * Math.pow(2, i), m = g * 1024; for (var k = 0; k < 3; k++) FF[16 + i * 4 + k] = (q[k] % m + m) % m; FF[19 + i * 4] = g; } return FF;
  };
  W.filter = new URLSearchParams(location.search).get('filter');
  // ---- and before a picture, in its first pass, and when another world comes
  var last = 0;
  function before(cam) { var t = performance.now(), dt = Math.min(0.1, (t - last) / 1000); last = t; W.camera = { at: Array.from(cam.pos), ahead: Array.from(cam.fwd), right: Array.from(cam.rgt), up: Array.from(cam.up), zenith: Array.from(cam.zen), tan: [cam.th, cam.tv] }; list = []; soft = []; if (demo) demo(W.camera, dt); if (W.onframe) W.onframe(W.camera, dt);
    list.forEach(function (o, i) { var h = o.how, a = i * 64, d = sub(h.at, W.camera.at), ax = [h.x || [1, 0, 0], h.y || [0, 1, 0], h.z || [0, 0, 1]]; data.set([d[0], d[1], d[2], h.glow ? 8 : h.kind !== undefined ? h.kind + 1 : o.specks ? 1 : 0], a); ax.forEach(function (v, k) { data.set([v[0], v[1], v[2], h.tint ? h.tint[k] : 1], a + 4 + k * 4); }); }); if (list.length) dev.queue.writeBuffer(things, 0, data, 0, list.length * 64); gather(); }
  function any() { return list.length > 0 || !!W.onthings; }
  function draw(g) { list.forEach(function (o, i) { g.setPipeline(o.pipe); g.setBindGroup(1, group, [i * 256]); g.setVertexBuffer(0, o.buffer); if (o.specks) g.draw(3, o.n); else g.draw(o.n); }); if (W.onthings) W.onthings(g); }
  // in the same pass as the light, when it is done
  function over(depth) { if (!plates) return null; if (pdepth !== depth) { pdepth = depth; pgroup = dev.createBindGroup({ layout: play, entries: [{ binding: 5, resource: depth.createView() }] }); } return function (g) { g.setPipeline(ppipe); g.setBindGroup(0, C.view); g.setBindGroup(1, pgroup); g.setVertexBuffer(0, pbuf); g.draw(4, plates); }; }
  function away() { W.camera = null; W.eye = null; W.fov = null; ground = null; W.see = null; W.clear = []; if (W.onaway) W.onaway(); }
  var name = new URLSearchParams(location.search).get('demo'), demo = name && typeof EXAMPLES === 'function' ? EXAMPLES(W, C.state)[name] : null;
  W.before = before; W.draw = draw; W.away = away; W.any = any; W.plates = over; return W;
}
