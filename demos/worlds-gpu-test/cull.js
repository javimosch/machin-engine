// what of a plan can be seen: groups of splats (web_brick in web.src says what is known of one) outside the picture go, those behind hills, and
// those behind what an earlier picture showed (trees, mostly).
// Hills: the ground has no gaps, so a group of ground hides all that is behind it and lower than its lowest point, seen from the eye. H keeps, for
// 1024 directions around the eye, the highest slope of the ground so far; groups come from near to far. Nothing that can be seen is thrown away. The earlier picture is two or so pictures old: what comes out from
// behind a trunk while one walks may be late by as many, the more so the faster one is
function CULL(PR) {
  var N = 1024, GROUPS = 8, STEP = 24, H = new Float64Array(N), cs = new Float64Array(N + 1), sn = new Float64Array(N + 1), B = 200, near = [], far = []; for (var i = 0; i <= N; i++) { cs[i] = Math.cos(i * 2 * Math.PI / N); sn[i] = Math.sin(i * 2 * Math.PI / N); } for (var i = 0; i < B; i++) { near.push([]); far.push([]); }
  var bucket = function (d) { return d < 1 ? 0 : Math.min(B - 2, Math.floor(Math.log2(d) * 8) + 1); }, X = new Float64Array(4), Z = new Float64Array(4), stat, old = null, trust = true;
  // runs: [{h, plant, lo, hi, o}], o = the brick's middle seen from the eye. cam: ahead, right, up, tan across and up, direction up at the eye, height over
  // the sea. Gives see(run, group) for those that stay, the nearest first
  function cull(runs, cam, hills, see) {
    var f = cam.fwd, r = cam.rgt, v = cam.up, th = cam.th, tv = cam.tv, u = cam.zen, hc = cam.h, k, i; stat = { groups: 0, outside: 0, hidden: 0, covered: 0 }; if (old) old.move = Math.hypot(cam.pos[0] - old.cam.pos[0], cam.pos[1] - old.cam.pos[1], cam.pos[2] - old.cam.pos[2]), old.turned = old.move > 0 || f[0] !== old.cam.fwd[0] || f[1] !== old.cam.fwd[1] || f[2] !== old.cam.fwd[2], old.d = [0, 1, 2].map(function (i) { return cam.pos[i] - old.cam.pos[i]; }); hills = hills && hc < 30000; H.fill(-1e9); for (i = 0; i < B; i++) { near[i].length = 0; far[i].length = 0; }
    var q = Math.abs(u[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0], e = [q[1] * u[2] - q[2] * u[1], q[2] * u[0] - q[0] * u[2], q[0] * u[1] - q[1] * u[0]], l = Math.hypot(e[0], e[1], e[2]); e = [e[0] / l, e[1] / l, e[2] / l]; var n = [u[1] * e[2] - u[2] * e[1], u[2] * e[0] - u[0] * e[2], u[0] * e[1] - u[1] * e[0]];
    // the sides of the picture: a box is outside when its furthest corner is
    var P = [[f[0] * th - r[0], f[1] * th - r[1], f[2] * th - r[2]], [f[0] * th + r[0], f[1] * th + r[1], f[2] * th + r[2]], [f[0] * tv - v[0], f[1] * tv - v[1], f[2] * tv - v[2]], f, [f[0] * tv + v[0], f[1] * tv + v[1], f[2] * tv + v[2]]];
    // two levels of the same ground, a part of the points each: together they hide as well, down to the lower of the two
    var half = new Map(), key = function (c, x, z) { return (c * 4194304 + x) * 4194304 + z; }; if (hills) runs.forEach(function (R) { if (!R.plant && R.lo <= 0 && R.hi < 1) half.set(key(R.h.key[0], R.h.key[1], R.h.key[2]), R); });
    for (k = 0; k < runs.length; k++) { var R = runs[k], G = R.h.g, o = R.o, ox = o[0] * e[0] + o[1] * e[1] + o[2] * e[2], oz = o[0] * n[0] + o[1] * n[1] + o[2] * n[2], whole = !R.plant && R.hi >= 1, low = 1e9; if (whole && R.lo > 0) { var K = R.h.key, over = half.get(key(K[0] - 1, K[1] >> 1, K[2] >> 1)); if (over && Math.abs(over.hi - R.lo) < 1e-5) low = over.h.g[((K[2] & 1) * 2 + (K[1] & 1)) * STEP + 18]; else whole = false; }
      for (var g = R.plant ? 4 : 0, ge = g + 4; g < ge; g++) { var a = g * STEP; if (!G[a + 21]) continue; stat.groups++; var out = 0;
        for (i = 0; i < 5 && !out; i++) { var p = P[i]; if (p[0] * (o[0] + G[a + (p[0] > 0 ? 3 : 0)]) + p[1] * (o[1] + G[a + (p[1] > 0 ? 4 : 1)]) + p[2] * (o[2] + G[a + (p[2] > 0 ? 5 : 2)]) < 0) out = i + 1; }
        // ground below the picture still hides what is further away
        if (out && (out < 5 || !hills)) { stat.outside++; continue; }
        var mx = (G[a] + G[a + 3]) / 2, my = (G[a + 1] + G[a + 4]) / 2, mz = (G[a + 2] + G[a + 5]) / 2, hx = G[a + 3] - mx, hy = G[a + 4] - my, hz = G[a + 5] - mz;
        var x = ox + mx * e[0] + my * e[1] + mz * e[2], z = oz + mx * n[0] + my * n[1] + mz * n[2], D = Math.hypot(x, z), w = Math.min(Math.hypot(hx, hy, hz), Math.abs(e[0]) * hx + Math.abs(e[1]) * hy + Math.abs(e[2]) * hz + Math.abs(n[0]) * hx + Math.abs(n[1]) * hy + Math.abs(n[2]) * hz);
        var it = { run: R, g: g, a: a, D: D, x: x, z: z, w: w, low: Math.min(low, G[a + 18]) }; if (out) stat.outside++; else near[bucket(D - w)].push(it);
        if (hills && whole && it.low > -1e8 && D > w) far[bucket(D + w)].push(it); } }
    for (var b = 0; b < B; b++) { if (b && hills) for (k = 0; k < far[b - 1].length; k++) raise(far[b - 1][k], e, n, hc); for (k = 0; k < near[b].length; k++) { var t = near[b][k]; if (hills && hidden(t, hc)) stat.hidden++; else if (old && trust && covered(t)) stat.covered++; else see(t.run, t.g, t.D); } }
  }
  var slope = function (h, d) { return h / d - d / (2 * PR); };
  // the whole directions between the first and the last corner: there every ray runs over this ground, at least to where it leaves its outline
  function raise(t, e, n, hc) {
    var G = t.run.h.g, o = t.run.o, a0 = 9, a1 = -9, m = Math.atan2(t.z, t.x), i, c; for (c = 0; c < 4; c++) { var q = t.a + 6 + c * 3, px = o[0] + G[q], py = o[1] + G[q + 1], pz = o[2] + G[q + 2]; X[c] = px * e[0] + py * e[1] + pz * e[2]; Z[c] = px * n[0] + py * n[1] + pz * n[2]; var s = Math.atan2(t.x * Z[c] - t.z * X[c], t.x * X[c] + t.z * Z[c]); if (s < a0) a0 = s; if (s > a1) a1 = s; }
    if (a1 - a0 > 2) return; var h = t.low - hc, i0 = Math.ceil((m + a0) * N / (2 * Math.PI)), i1 = Math.floor((m + a1) * N / (2 * Math.PI)), was = 0;
    for (i = i0; i <= i1; i++) { var j = ((i % N) + N) % N, dx = cs[j], dz = sn[j], d = 0; for (c = 0; c < 4; c++) { var c2 = (c + 1) & 3, k0 = dx * Z[c] - dz * X[c], k1 = dx * Z[c2] - dz * X[c2]; if (k0 * k1 > 0 || k0 === k1) continue; var y = k0 / (k0 - k1), l = (X[c] + (X[c2] - X[c]) * y) * dx + (Z[c] + (Z[c2] - Z[c]) * y) * dz; if (l > d) d = l; }
      var s = d > 0 ? slope(h, d) : -1e9; if (i > i0) { var col = (j + N - 1) % N, low = Math.min(was, s); if (low > H[col]) H[col] = low; } was = s; }
  }
  function hidden(t, hc) {
    var d0 = t.D - t.w, d1 = t.D + t.w; if (d0 < 1) return false; var h = t.run.h.g[t.a + 19] - hc, top = Math.max(slope(h, d0), slope(h, d1)); if (h < 0) { var d = Math.sqrt(-2 * PR * h); if (d > d0 && d < d1) top = Math.max(top, slope(h, d)); }
    var m = Math.atan2(t.z, t.x) * N / (2 * Math.PI), w = Math.asin(Math.min(1, t.w / t.D)) * N / (2 * Math.PI) + 0.01; for (var i = Math.floor(m - w), i1 = Math.floor(m + w); i <= i1; i++) if (H[((i % N) + N) % N] <= top + 1e-5) return false; return true;
  }
  // the box in the earlier picture: was everything there nearer than the box begins? old.far: the furthest distance in every 16 x 16 points
  function covered(t) {
    var G = t.run.h.g, a = t.a, o = t.run.o, c = old.cam, f = c.fwd, r = c.rgt, v = c.up, x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, zn = 1e9, ox = o[0] + old.d[0], oy = o[1] + old.d[1], oz = o[2] + old.d[2];
    for (var i = 0; i < 8; i++) { var px = ox + G[a + (i & 1 ? 3 : 0)], py = oy + G[a + (i & 2 ? 4 : 1)], pz = oz + G[a + (i & 4 ? 5 : 2)], z = px * f[0] + py * f[1] + pz * f[2]; if (z < 0.5) return false; var x = (px * r[0] + py * r[1] + pz * r[2]) / z / c.th, y = -(px * v[0] + py * v[1] + pz * v[2]) / z / c.tv; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; if (z < zn) zn = z; }
    x0 = (x0 + 1) * old.w / 32; x1 = (x1 + 1) * old.w / 32; y0 = (y0 + 1) * old.h / 32; y1 = (y1 + 1) * old.h / 32; if (old.turned && (x0 < 0 || y0 < 0 || x1 > old.w / 16 || y1 > old.h / 16)) return false;
    var at = function (x, y) { return old.far[Math.min(old.rows - 1, Math.max(0, y)) * old.row + Math.min(old.cols - 1, Math.max(0, x))]; };
    // a jump: that picture says nothing about this place
    if (old.move > 50) return false;
    // he has moved: what is near has shifted against what is behind it
    if (old.move > 0) { var m = 0.5 + old.move * old.w / 32 / c.th / Math.max(0.5, Math.min(zn, at(Math.floor((x0 + x1) / 2), Math.floor((y0 + y1) / 2))) * 0.5); x0 -= m; x1 += m; y0 -= m; y1 += m; }
    x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0)); x1 = Math.min(old.cols - 1, Math.floor(x1)); y1 = Math.min(old.rows - 1, Math.floor(y1)); if (x0 > x1 || y0 > y1) return false;
    for (var j = y0; j <= y1; j++) for (var k = x0; k <= x1; k++) { var q = old.far[j * old.row + k]; if (!(q > 0 && q < zn)) return false; } return true;
  }
  return { cull: cull, trust: function (v) { trust = v; }, was: function (o) { old = o; }, stat: function () { return stat; } };
}
