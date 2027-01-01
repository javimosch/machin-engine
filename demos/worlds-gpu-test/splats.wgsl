// the planet's splats on a graphics card, for WebGPU's compatibility mode: no storage buffers, no compute shaders. The first pass keeps the nearest
// splat of every pixel, as one number: which splat it is. The second works out its light, the air, the sky and the clouds once per pixel. Then a
// small picture of how far one sees is made, and the next picture's splats behind that are not drawn. The formulas of the light are those of
// games/planet/planet_gl.h (and so of the renderer on the processor).
const PR = 6371000.0;
const HIGH = 300000.0;
const TILE = 8;                                               // points of a side of a tile, as in splats.js and cull.js
// u: ahead, right, up (xyz; w = tan across, tan up, focal length), then width, height, pixels per hole, tiles to widen by. o: the eye and the view
// of the last picture: way from there to here (w: 1 = it counts), ahead, right, up
struct View { u: array<vec4f, 4>, g: array<vec4f, 5>, o: array<vec4f, 4> }
@group(0) @binding(0) var<uniform> V: View;
@group(1) @binding(0) var store: texture_2d<u32>;             // the splats: a brick in a row, and in its last place the brick's middle and half its size
@group(1) @binding(6) var seen: texture_2d<f32>;              // the furthest distance ahead in every tile of the last picture, and around it
const MIDDLE = 1536u;

fn unit(s: vec4u) -> vec3f { return (vec3f(vec3u(s.x & 65535u, s.x >> 16u, s.y & 65535u)) - 32768.0) / 32767.0; }
struct Spot { at: vec4f, disc: vec3f }
// one corner of splat s. org: middle of its brick seen from the eye, half its size; most: the brick's largest disc; o: the corner, in radii
fn spot(s: vec4u, org: vec4f, most: f32, o: vec2f) -> Spot {
  var r: Spot;
  r.at = vec4f(2.0, 2.0, 2.0, 1.0);
  let p = org.xyz + unit(s) * org.w;
  let z = dot(p, V.u[0].xyz);
  if (z <= 0.05) { return r; }
  let res = V.u[3].xy;
  var c = vec2f(1.0 + dot(p, V.u[1].xyz) / V.u[0].w / z, 1.0 - dot(p, V.u[2].xyz) / V.u[1].w / z) * 0.5 * res;
  var rp = f32((s.y >> 16u) & 8191u) / 8191.0 * most * V.u[2].w / z;
  // behind everything the last picture showed there; a splat larger than the tiles looked at stays
  if (V.o[0].w > 0.5 && rp < f32(TILE)) {
    let q = p + V.o[0].xyz;
    let b = dot(q, V.o[1].xyz);
    if (b > 0.05) {
      let e = vec2f(1.0 + dot(q, V.o[2].xyz) / V.u[0].w / b, 1.0 - dot(q, V.o[3].xyz) / V.u[1].w / b) * 0.5;
      if (all(e > vec2f(0.0)) && all(e < vec2f(1.0)) && b > textureLoad(seen, vec2i(e * res) / TILE, 0).x * 1.002 + 0.02) { return r; }
    }
  }
  if (rp < 0.7) { c = floor(c) + 0.5; rp = 0.5; }
  let n = (c + o * rp) / res * 2.0 - 1.0;
  r.at = vec4f(n.x * z, -n.y * z, 0.05, z);
  r.disc = vec3f(c, rp);
  return r;
}
// up to 64 splats of a brick: where it is, its largest disc, the part of the dither pattern it has, its row << 11 | the first splat, how many
struct Bunch { @location(0) org: vec4f, @location(1) most: f32, @location(2) win: vec2f, @location(3) at: vec2u }
struct Splat { @builtin(position) at: vec4f, @location(0) @interpolate(flat, either) id: u32, @location(1) @interpolate(flat, either) disc: vec3f, @location(2) @interpolate(flat, either) win: vec2f }
struct Plain { @builtin(position) at: vec4f, @location(0) @interpolate(flat, either) id: u32 }
fn corner(k: u32) -> vec2f { return array(vec2f(0.0, 2.0), vec2f(-1.7321, -1.0), vec2f(1.7321, -1.0))[k]; }
fn row(id: u32) -> vec4u { return textureLoad(store, vec2u(id & 2047u, id >> 11u), 0); }
fn round_(b: Bunch, i: u32, k: u32) -> Splat {
  var r: Splat;
  r.at = vec4f(2.0, 2.0, 2.0, 1.0);
  if (i >= b.at.y) { return r; }
  r.id = b.at.x + i;
  let s = spot(row(r.id), b.org, b.most, corner(k));
  r.at = s.at;
  r.disc = s.disc;
  r.win = b.win;
  return r;
}
// one triangle around the disc; the pixels outside are thrown away
@vertex fn disc(@builtin(vertex_index) k: u32, b: Bunch) -> Splat { return round_(b, k / 3u, k % 3u); }
// eight corners (as much area as the disc) and nothing thrown away: the card may skip hidden points before it works them out. For large splats
@vertex fn eight(@builtin(vertex_index) k: u32, b: Bunch) -> Plain {
  var r: Plain;
  r.at = vec4f(2.0, 2.0, 2.0, 1.0);
  let i = k / 8u;
  if (i >= b.at.y) { return r; }
  r.id = b.at.x + i;
  r.at = spot(row(r.id), b.org, b.most, array(vec2f(0.974, 0.403), vec2f(0.403, 0.974), vec2f(-0.403, 0.974), vec2f(-0.974, 0.403), vec2f(-0.974, -0.403), vec2f(-0.403, -0.974), vec2f(0.403, -0.974), vec2f(0.974, -0.403))[k % 8u]).at;
  return r;
}
// for the comparison in the bench: every splat an instance of its own, the bunches from a texture
@group(1) @binding(8) var bunches: texture_2d<u32>;
@vertex fn tiny(@builtin(vertex_index) k: u32, @builtin(instance_index) n: u32) -> Splat {
  let c = n >> 6u;
  let a = textureLoad(bunches, vec2u((c & 511u) * 2u, c >> 9u), 0);
  let d = textureLoad(bunches, vec2u((c & 511u) * 2u + 1u, c >> 9u), 0);
  return round_(Bunch(bitcast<vec4f>(a), bitcast<f32>(d.x), unpack2x16unorm(d.y), d.zw), n & 63u, k);
}
fn mask(at: vec2f) -> f32 {
  let b = array(0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
  return (b[(u32(at.y) & 3u) * 4u + (u32(at.x) & 3u)] + 0.5) / 16.0;
}
@fragment fn keep(f: Plain) -> @location(0) u32 { return f.id + 1u; }
// for the count of layers: one of 255 a point
@fragment fn one_(f: Plain) -> @location(0) vec4f { return vec4f(1.0 / 255.0); }
@fragment fn one_disc(f: Splat) -> @location(0) vec4f {
  let q = f.at.xy - f.disc.xy;
  let m = mask(f.at.xy);
  if (dot(q, q) > f.disc.z * f.disc.z || m < f.win.x || m >= f.win.y) { discard; }
  return vec4f(1.0 / 255.0);
}
@fragment fn whole(f: Splat) -> @location(0) u32 {
  let q = f.at.xy - f.disc.xy;
  if (dot(q, q) > f.disc.z * f.disc.z) { discard; }
  return f.id + 1u;
}
@fragment fn faded(f: Splat) -> @location(0) u32 {
  let q = f.at.xy - f.disc.xy;
  let m = mask(f.at.xy);
  if (dot(q, q) > f.disc.z * f.disc.z || m < f.win.x || m >= f.win.y) { discard; }
  return f.id + 1u;
}

// ---- what a game adds (scene.js): triangles and round billboards. They leave one number too, with its highest bit set:
// colour (6 bits each), which way the side faces (2 x 6), whether it shines by itself. With the same depth as the splats: so the second pass gives
// them the light and the air of the place, and they hide and are hidden point by point
struct Thing { at: vec4f, x: vec4f, y: vec4f, z: vec4f }      // its middle seen from the eye, w: 1 = it shines by itself; its three axes, in metres
@group(1) @binding(4) var<uniform> T: Thing;
struct Skin { @builtin(position) at: vec4f, @location(0) p: vec3f, @location(1) n: vec3f, @location(2) c: vec4f, @location(3) @interpolate(flat, either) disc: vec3f }
fn place(p: vec3f) -> vec4f { let z = dot(p, V.u[0].xyz); return vec4f(dot(p, V.u[1].xyz) / V.u[0].w, dot(p, V.u[2].xyz) / V.u[1].w, 0.05, z); }
@vertex fn mesh(@location(0) p: vec3f, @location(1) n: vec3f, @location(2) c: vec4f) -> Skin {
  var r: Skin;
  r.p = T.at.xyz + T.x.xyz * p.x + T.y.xyz * p.y + T.z.xyz * p.z;
  r.n = T.x.xyz * n.x + T.y.xyz * n.y + T.z.xyz * n.z;
  r.c = c;
  r.at = place(r.p);
  return r;
}
@vertex fn dust(@builtin(vertex_index) k: u32, @location(0) s: vec4f, @location(1) c: vec4f) -> Skin {
  var r: Skin;
  r.p = T.at.xyz + T.x.xyz * s.x + T.y.xyz * s.y + T.z.xyz * s.z;
  let m = place(r.p);
  r.at = vec4f(2.0, 2.0, 2.0, 1.0);
  if (m.w <= 0.05) { return r; }
  let res = V.u[3].xy;
  let mid = vec2f(1.0 + m.x / m.w, 1.0 - m.y / m.w) * 0.5 * res;
  let rp = max(s.w * V.u[2].w / m.w, 0.71);
  let q = (mid + array(vec2f(0.0, 2.0), vec2f(-1.7321, -1.0), vec2f(1.7321, -1.0))[k] * rp) / res * 2.0 - 1.0;
  r.at = vec4f(q.x * m.w, -q.y * m.w, 0.05, m.w);
  r.n = up0() - V.u[0].xyz * 0.7;
  r.c = c;
  r.disc = vec3f(mid, rp);
  return r;
}
// few bits, so the rounding goes by the dither pattern: no bands on round things
fn skin(f: Skin) -> u32 {
  let m = mask(f.at.xy);
  let c = vec3u(sqrt(pow(f.c.rgb, vec3f(2.2)) * 0.5) * 63.0 + m);
  let n = normalize(f.n);
  var o = n.xy / (abs(n.x) + abs(n.y) + abs(n.z));
  if (n.z < 0.0) { o = (1.0 - abs(o.yx)) * select(vec2f(-1.0), vec2f(1.0), o >= vec2f(0.0)); }
  let q = vec2u(clamp((o * 0.5 + 0.5) * 62.0 + m, vec2f(0.0), vec2f(63.0)));
  return 0x80000000u | select(0u, 0x40000000u, T.at.w > 0.5) | (q.y << 24u) | (q.x << 18u) | (c.z << 12u) | (c.y << 6u) | c.x;
}
@fragment fn solid(f: Skin) -> @location(0) u32 { return skin(f); }
// the colour's fourth number: how much of it there is, as a share of the points
@fragment fn puff(f: Skin) -> @location(0) u32 {
  let q = (f.at.xy - f.disc.xy) / f.disc.z;
  let r = dot(q, q);
  if (r > 1.0 || mask(f.at.xy) >= f.c.a * (1.25 - r)) { discard; }
  return skin(f);
}

// ---- a point of the first pass. A gap between splats is filled when there is something near on three sides, with the nearest of them
@group(1) @binding(1) var ids: texture_2d<u32>;
@group(1) @binding(2) var back: texture_2d<f32>;
@group(1) @binding(3) var soft: sampler;
@group(1) @binding(5) var deep: texture_2d<f32>;              // the depth of the first pass: 0.05 / distance ahead
fn closed(q: vec2i, res: vec2i) -> vec3i {
  if (textureLoad(ids, q, 0).x != 0u) { return vec3i(q, 1); }
  var found = 0;
  var near = 0.0;
  var t = q;
  for (var i = 0; i < 4; i++) {
    let way = array(vec2i(1, 0), vec2i(-1, 0), vec2i(0, 1), vec2i(0, -1))[i];
    for (var j = 1; j <= i32(V.u[3].z); j++) {
      let a = q + way * j;
      if (any(a < vec2i(0)) || any(a >= res)) { break; }
      if (textureLoad(ids, a, 0).x != 0u) { found++; let e = textureLoad(deep, a, 0).x; if (e > near) { near = e; t = a; } break; }
    }
  }
  return vec3i(t, select(0, 1, found >= 3));
}

// ---- how far one sees in every tile: cull.js reads it, and, widened by the tiles around, `spot`
@fragment fn furthest(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let o = vec2i(at.xy) * TILE;
  let res = vec2i(V.u[3].xy);
  var far = 1.0;
  for (var y = 0; y < TILE; y++) { for (var x = 0; x < TILE; x++) {
    let c = closed(min(o + vec2i(x, y), res - 1), res);
    // sky, or a game's mesh: it may be gone in the next picture, so it hides nothing
    if (c.z == 0 || textureLoad(ids, c.xy, 0).x >= 0x80000000u) { return vec4f(1.0e30, 0.0, 0.0, 1.0); }
    far = min(far, textureLoad(deep, c.xy, 0).x);
  } }
  return vec4f(0.05 / far, 0.0, 0.0, 1.0);
}
@group(1) @binding(7) var tiles: texture_2d<f32>;
@fragment fn wider(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let n = i32(V.u[3].w);
  let most = vec2i(textureDimensions(tiles)) - 1;
  var far = 0.0;
  for (var y = -n; y <= n; y++) { for (var x = -n; x <= n; x++) { far = max(far, textureLoad(tiles, clamp(vec2i(at.xy) + vec2i(x, y), vec2i(0), most), 0).x); } }
  return vec4f(far, 0.0, 0.0, 1.0);
}

// ---- the second pass
@vertex fn full(@builtin(vertex_index) k: u32) -> @builtin(position) vec4f { return vec4f(select(-1.0, 3.0, k == 1u), select(-1.0, 3.0, k == 2u), 0.5, 1.0); }
fn g(i: u32) -> f32 { return V.g[i >> 2u][i & 3u]; }
fn sst(a: f32, b: f32, v: f32) -> f32 { let t = saturate((v - a) / (b - a)); return t * t * (3.0 - 2.0 * t); }
fn hmix(s: u32) -> f32 {
  var v = (s + 1013904223u) & 2147483647u;
  v = ((v ^ (v >> 15u)) * 1597334677u) & 2147483647u;
  v = ((v ^ (v >> 13u)) * 1274126177u) & 2147483647u;
  v = v ^ (v >> 16u);
  return f32(v % 16777216u) / 8388608.0 - 1.0;
}
fn cell(f: vec3f) -> vec3u { return bitcast<vec3u>(vec3i(f)) * vec3u(374761393u, 668265263u, 1274126177u); }
fn vn(p: vec3f) -> f32 {
  let f = floor(p);
  var t = p - f;
  t = t * t * (3.0 - 2.0 * t);
  let a = cell(f);
  let b = a + vec3u(374761393u, 668265263u, 1274126177u);
  return mix(mix(mix(hmix(a.x + a.y + a.z), hmix(b.x + a.y + a.z), t.x), mix(hmix(a.x + b.y + a.z), hmix(b.x + b.y + a.z), t.x), t.y),
             mix(mix(hmix(a.x + a.y + b.z), hmix(b.x + a.y + b.z), t.x), mix(hmix(a.x + b.y + b.z), hmix(b.x + b.y + b.z), t.x), t.y), t.z);
}
fn up0() -> vec3f { return vec3f(g(2u), g(3u), g(4u)); }
fn sun() -> vec3f { return vec3f(g(5u), g(6u), g(7u)); }
fn upat(d: vec3f, t: f32) -> vec3f { return normalize(up0() * g(1u) + d * t); }
fn sph(d: vec3f, h: f32) -> vec2f {
  let b = g(1u) * dot(up0(), d);
  let s = b * b - (g(0u) - h) * (g(1u) + PR + h);
  if (s < 0.0) { return vec2f(-1.0); }
  let q = -(b + select(-sqrt(s), sqrt(s), b >= 0.0));
  let r = select((g(0u) - h) * (g(1u) + PR + h) / q, 0.0, q == 0.0);
  return vec2f(min(q, r), max(q, r));
}
fn hgt(b: f32, t: f32) -> f32 { let x = 2.0 * b * t + t * t; return (g(0u) * (g(1u) + PR) + x) / (sqrt(g(1u) * g(1u) + x) + PR); }
fn tau(d: vec3f, ta: f32, tb: f32) -> f32 {
  if (tb <= ta) { return 0.0; }
  let b = g(1u) * dot(up0(), d);
  // near by the air hardly changes on the way
  let n = select(10, 3, tb - ta < 30000.0);
  let dt = (tb - ta) / f32(n);
  var k = 0.0;
  for (var j = 0; j < n; j++) { k += exp(-max(hgt(b, ta + dt * (f32(j) + 0.5)), 0.0) / 8500.0) * dt; }
  return k;
}
fn space(d: vec3f) -> vec3f {
  let i = cell(floor(d * 260.0));
  let s = hmix(i.x + i.y + i.z);
  var c = vec3f(0.0);
  if (s > 0.9965) { c = (s - 0.9965) * 220.0 * vec3f(1.0, 0.95, 0.9); }
  if (dot(d, sun()) > 0.99985) { c = vec3f(3.0, 2.8, 2.4); }
  return c;
}
// the air along the ray up to most, and what is behind it when that is far; w = what gets through
fn air(d: vec3f, most: f32) -> vec4f {
  let sd = sun();
  let ah = sph(d, 100000.0);
  if (ah.y <= 0.0) { return vec4f(select(vec3f(0.0), space(d), most > 1.0e12), 1.0); }
  let ta = max(ah.x, 0.0);
  var tb = min(ah.y, most);
  let ts = tau(d, ta, tb);
  let gh = sph(d, 0.0);
  var k = ts;
  if (gh.x > 0.0 && gh.x < tb) { tb = gh.x; k = tau(d, ta, tb); }
  let e = 1.0 - exp(-k / g(9u));
  let su = dot(upat(d, (ta + tb) * 0.5), sd);
  let lit = sst(-0.18, 0.30, su);
  let glow = (1.0 - saturate(su * 3.0)) * sst(-0.3, 0.1, su);
  let sc = mix(vec3f(g(10u), g(11u), g(12u)), vec3f(1.0, 0.45, 0.18), glow * (1.0 - lit * 0.5));
  var c = sc * e * (0.03 + 0.97 * lit) * 1.15 + vec3f(1.0, 0.8, 0.5) * e * pow(saturate(dot(d, sd)), 12.0) * 0.35 * lit;
  if (most > 1.0e12) {
    var bg = space(d);
    if (dot(d, sd) < 0.99) { bg *= saturate(1.0 - 6.0 * e * lit); }
    c += bg * exp(-k / g(9u));
  }
  return vec4f(c, exp(-ts / g(9u)));
}
fn clouds(d: vec3f, tlim: f32) -> vec2f {
  let ch = sph(d, 8000.0);
  if (ch.y < 0.0) { return vec2f(0.0); }
  let tc = select(ch.x, ch.y, g(0u) < 8000.0);
  if (tc <= 0.0 || tc >= tlim) { return vec2f(0.0); }
  let v = upat(d, tc);
  let w = v + vec3f(g(14u), g(15u), g(16u));
  let fo = tc * 0.003;
  var nz = vn(w * 9.0) * 0.55;
  if (fo < 150000.0) { nz += vn(w * 38.0 + vec3f(3.0, 0.0, -5.0)) * 0.28; }
  if (fo < 30000.0) { nz += vn(w * 160.0 + vec3f(0.0, 9.0, 0.0)) * 0.14; }
  if (fo < 6000.0) { nz += vn(w * 700.0 + vec3f(-4.0, 0.0, 2.0)) * 0.07; }
  nz += g(13u);
  let su = dot(v, sun());
  let s = 0.75 + 0.25 * saturate(su * 2.0) - nz * 0.25;
  return vec2f(sst(0.05, 0.50, nz) * 0.92, clamp(s, 0.25, 1.1) * (0.05 + 0.95 * sst(-0.10, 0.25, su)));
}
fn over(c: vec3f, l: vec2f) -> vec3f { return c * (1.0 - l.x) + vec3f(l.y, l.y, l.y * 1.02) * l.x; }
fn light(al: vec3f, kind: u32, n: vec3f, arrives: f32, ao: f32, d: vec3f, up: vec3f) -> vec3f {
  if (kind == 7u) { return al; }
  let sd = sun();
  let su = dot(up, sd);
  let term = sst(-0.12, 0.12, su);
  let w = 1.0 - sst(0.02, 0.34, su);
  let ti = vec3f(1.0, 1.0 - 0.42 * w, 1.0 - 0.72 * w);
  let ns = dot(n, sd);
  var l = saturate(ns) * term * 1.30 * arrives;
  var am = vec3f(0.11, 0.15, 0.23) * (0.24 + 0.60 * term) * ao;
  if (kind == 2u) { l = saturate(ns * 0.8 + 0.2) * term * 1.30 * arrives; am = vec3f(0.8, 1.0, 1.35) * (0.05 + 0.17 * term) * ao; }
  if (kind == 3u) { l = 0.34 * saturate(ns + 0.25) * term * arrives; am = vec3f(ao * (0.25 + 0.75 * term) * (0.45 + 0.55 * arrives)); }
  if (kind == 4u) { l = saturate(su) * 1.15 * arrives; am = vec3f(1.0, 1.0, 1.2) * (0.03 + 0.09 * term); }
  var r = al * (l * vec3f(1.0, 0.95, 0.84) * ti + am);
  if (kind == 1u) {
    let f = 1.0 - saturate(-dot(d, up));
    let fr = f * f * f * f * f * 0.9 + 0.04;
    let rs = saturate(dot(d - up * 2.0 * dot(d, up), sd));
    let gl = pow(rs, 220.0) * 6.0 * term * min(arrives * 1.5, 1.0);
    let m = (1.0 - sst(0.05, 0.30, su)) * (0.35 + 0.65 * rs);
    r = mix(r, mix(vec3f(0.35, 0.55, 0.9), vec3f(0.95, 0.50, 0.26), m) * (0.04 + 0.96 * term), fr) + gl * vec3f(1.0, 0.95, 0.8) * ti;
  }
  return r;
}
fn tone(c: vec3f) -> vec4f { return vec4f(pow(1.0 - exp(-clamp(c, vec3f(0.002), vec3f(7.99)) * 1.1), vec3f(0.4545)), 1.0); }
@fragment fn show(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let res = vec2i(V.u[3].xy);
  let px = closed(vec2i(at.xy), res);
  let e = at.xy / vec2f(res);
  let d = normalize(V.u[0].xyz + V.u[1].xyz * (e.x * 2.0 - 1.0) * V.u[0].w + V.u[2].xyz * (1.0 - e.y * 2.0) * V.u[1].w);
  if (px.z == 0) {
    let b = textureSampleLevel(back, soft, e, 0.0);
    if (b.a > 0.0 && dot(up0(), d) < 0.0 && sph(d, min(g(17u), g(0u) - 1.0)).x > 0.0) { return tone(b.rgb / b.a); }
    return tone(over(air(d, 1.0e13).rgb, clouds(d, 1.0e13)));
  }
  let id = textureLoad(ids, px.xy, 0).x;
  var dist = 0.05 / textureLoad(deep, px.xy, 0).x / dot(d, V.u[0].xyz);
  var root: vec3f;
  var n: vec2f;
  var kind = 0u;
  var arrives = 1.0;
  var ao = 1.0;
  if (id >= 0x80000000u) {
    root = vec3f(vec3u(id, id >> 6u, id >> 12u) & vec3u(63u)) / 63.0;
    n = vec2f(vec2u(id >> 18u, id >> 24u) & vec2u(63u)) / 31.0 - 1.0;
    kind = select(0u, 7u, (id & 0x40000000u) != 0u);
  } else {
    let s = row(id - 1u);
    root = vec3f(vec3u(s.z, s.z >> 10u, s.z >> 20u) & vec3u(1023u)) / 1023.0;
    n = vec2f(f32(s.w & 255u), f32((s.w >> 8u) & 255u)) / 127.5 - 1.0;
    arrives = f32((s.w >> 16u) & 255u) / 255.0;
    ao = f32(s.w >> 24u) * 4.0 / 511.0;
    kind = s.y >> 29u;
    // from high up one splat is kilometres of bent ground: every pixel finds its own distance, at the splat's height over the sea
    if (g(0u) > HIGH) {
      let m = bitcast<vec4f>(textureLoad(store, vec2u(MIDDLE, (id - 1u) >> 11u), 0));
      let t = sph(d, length(m.xyz + unit(s) * m.w) - PR).x;
      dist = select(t, -g(1u) * dot(up0(), d), t <= 0.0);
    }
  }
  let z = 1.0 - abs(n.x) - abs(n.y);
  if (z < 0.0) { n = (1.0 - abs(n.yx)) * select(vec2f(-1.0), vec2f(1.0), n >= vec2f(0.0)); }
  let a = air(d, dist);
  return tone(over(light(root * root * 2.0, kind, normalize(vec3f(n, z)), arrives, ao, d, upat(d, dist)) * a.w + a.rgb, clouds(d, dist)));
}
// ?flat=1: the colour and nothing else, to see what the light costs
@fragment fn flat_(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let id = textureLoad(ids, vec2i(at.xy), 0).x;
  if (id == 0u || id >= 0x80000000u) { return vec4f(0.5, 0.6, 0.7, 1.0); }
  let s = row(id - 1u);
  return vec4f(vec3f(vec3u(s.z, s.z >> 10u, s.z >> 20u) & vec3u(1023u)) / 1023.0, 1.0);
}
