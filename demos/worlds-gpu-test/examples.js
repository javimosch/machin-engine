// small programs on the page of the splats, one for each thing scene.js offers: ?demo=mesh | clear | eye | plates | look | shape | hour (docs/WEBGPU-SPLATS.md).
// All of them put a box on the ground 9 m ahead. Each is called before a picture, with the camera and the seconds since the last one
function EXAMPLES(W, state) {
  var spot = null, era = 0, time = 0, box = null, dust = null, specks = null;
  W.onaway = function () { era++; spot = null; };
  // the ground ahead, once, and again when he has gone far
  function here(cam) {
    if (spot && !(spot.L && Math.hypot(spot.L.frame.at[0] - cam.at[0], spot.L.frame.at[1] - cam.at[1], spot.L.frame.at[2] - cam.at[2]) > 300)) return spot.L;
    var f = W.frame(cam.at), a = f.take([0, 1, 2].map(function (i) { return cam.at[i] + cam.ahead[i]; })), l = Math.hypot(a[0], a[2]) || 1, mine = era, s = spot = { L: null };
    W.land(f.put(a[0] / l * 9, 0, a[2] / l * 9), 24, 1).then(function (L) { if (mine !== era) return; s.L = L; state.demo = { height: L.height(0, 0), solids: L.solids.length, ms: L.ms }; }, function (e) { console.error(e); }); return null;
  }
  function low(L) { return Math.min(L.height(0, 0), L.height(1, 0), L.height(-1, 0), L.height(0, 1), L.height(0, -1)); }
  function put(L, how) { box = box || W.box(1.5, 1.5, 1.5, [0.85, 0.35, 0.12]); var c = Math.cos(time), s = Math.sin(time), F = L.frame; W.drawMesh(box, Object.assign({ at: F.put(0, low(L) + 0.75, 0), x: F.turn([c, 0, -s]), y: F.up, z: F.turn([s, 0, c]) }, how)); }
  // a box that turns, and 200 specks of dust: the wind carries them, and what touches the ground goes up again
  function mesh(cam, dt) {
    var L = here(cam), F = L && L.frame, A = []; if (!L) return; time += dt; put(L); dust = dust || W.dust(200);
    specks = specks || Array.from({ length: 200 }, function () { return { x: Math.random() * 16 - 8, z: Math.random() * 16 - 8, y: Math.random() * 3, v: 0.2 + Math.random() * 0.5, r: 0.015 + Math.random() * 0.04 }; });
    specks.forEach(function (p) { p.x += dt * 1.2; if (p.x > 8) p.x -= 16; p.y -= p.v * dt; if (p.y < 0.05) p.y = 3; A.push(p.x, L.height(p.x, p.z) + p.y, p.z, p.r, 0.80, 0.72, 0.58, 0.8); }); W.drawDust(dust, A, { at: F.at, x: F.east, y: F.up, z: F.north });
  }
  // no plants within 6 m of the box, and none between the eye and it. The ground is asked for again: its trunks are gone there too
  function clear(cam, dt) {
    var L = here(cam), F = L && L.frame; if (!L) return; put(L); W.see = { at: F.put(0, low(L) + 0.75, 0), r: 1.5 }; if (W.clear.length && L.kept) return;
    W.clear = [{ at: F.at, r: 6 }]; L.kept = true; var mine = era, s = spot; W.land(F.at, 24, 1).then(function (l) { if (mine === era) { l.kept = true; s.L = l; state.demo = { solids: l.solids.length }; } });
  }
  // an eye of the program's own goes around the box, 4 m up, and no plant gets between them
  function eye(cam, dt) {
    var L = here(cam), F = L && L.frame, k = 11; if (!L) return; time += dt; put(L); var a = time * 0.25, x = Math.sin(a) * k, z = Math.cos(a) * k, y = Math.max(low(L), L.height(x, z)) + 4, to = low(L) + 0.75;
    W.eye = { at: F.put(x, y, z), ahead: F.turn([-x, to - y, -z]), up: F.up }; W.see = { at: F.put(0, to, 0), r: 1.5 };
  }
  // smoke and a glow over the box, a beam, rain around the eye
  function plates(cam, dt) {
    var L = here(cam), F = L && L.frame, A = [], i, h; if (!L) return; time += dt; put(L); h = low(L) + 1.5; var c = F.take(cam.at), part = function (v) { return v - Math.floor(v); };
    for (i = 0; i < 40; i++) { var t = part(time * 0.12 + i / 40), k = 0.5 * Math.sin(t * 3.14); A.push(t * 2.5 + Math.sin(i * 7) * 0.3 * t, h + t * 7, Math.cos(i * 5) * 0.4 * t, 0.4 + t * 1.6, 0.30 * k, 0.30 * k, 0.32 * k, 0.9 * k, 0, i + time * 0.2, i * 3.7, 0); }
    A.push(0, h, 0, 1.6, 0.9, 0.45, 0.12, 0, 1, 0, 0, 0,   3, low(L) + 4, 0, 0.5, 0.10, 0.45, 0.40, 0, 3, 0, 4, 0);
    for (i = 0; i < 400; i++) { var x = c[0] + (part(i * 0.754877) - 0.5) * 16, z = c[2] + (part(i * 0.569840) - 0.5) * 16; A.push(x, c[1] + 4 - part(time * 1.1 + i * 0.317) * 8, z, 0.005, 0.50, 0.55, 0.62, 0.55, 2, 0.02, 0.22, 0); }
    W.drawPlates(A, { at: F.at, x: F.east, y: F.up, z: F.north });
  }
  // example.wgsl, the program's own code in the shader: snow on what is flat, a metal box, a ring that runs over the land, ground fog, leaves with edges
  function look(cam, dt) {
    var L = here(cam), F = L && L.frame; if (!L) return; time += dt; put(L, { kind: 8 }); var at = F.put(0, low(L), 0);
    W.own.set([at[0] - cam.at[0], at[1] - cam.at[1], at[2] - cam.at[2], time % 6 * 5], 0); W.own.set(F.up, 4); W.own[7] = 1;
  }
  // the land itself: a dirt road with wheel tracks past a paved pad, with the box's shade on it
  function shape(cam, dt) {
    var L = here(cam), F = L && L.frame, h; if (!L) return; put(L); if (L.shaped) return; h = L.height(0, 0); var at = function (x, z) { return [x, L.height(x, z), z]; }, mine = era, s = spot;
    L.shaped = true; W.shape(F, [{ line: at(-20, 6).concat(at(0, 6)), half: 2, soft: 3, look: 1 }, { line: at(0, 6).concat(at(20, 6)), half: 2, soft: 3, look: 1 }, { box: [0, h, 0], hx: 4, hz: 3, yaw: 0.3, soft: 2, look: 2 }, { shade: [0, h, 0], hx: 0.75, hz: 0.75, tall: 1.5 }],
      [{ colour: [0.16, 0.10, 0.055], second: [0.27, 0.18, 0.10], tracks: 0.8, wide: 0.3, green: 0.9 }, { colour: [0.30, 0.28, 0.25], stones: 0.5 }]).then(function () { return W.land(F.at, 24, 1); }).then(function (l) { if (mine === era) { l.shaped = true; s.L = l; state.demo = { flat: Math.abs(l.height(2, 0) - l.height(-2, 0)), shaped: true }; } });
  }
  // a day in a minute and a half
  function hour(cam, dt) { var L = here(cam); if (!L) return; put(L); time += dt; if (time < 1 || state.busy) return; var by = time * 0.27; time = 0; state.busy = true; W.hour().then(function (h) { return W.hour(h + by); }).then(function (h) { state.busy = false; state.demo = { hour: h }; }); }
  return { hour: hour, shape: shape, mesh: mesh, clear: clear, eye: eye, plates: plates, look: look };
}
